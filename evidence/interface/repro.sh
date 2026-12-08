#!/usr/bin/env bash
# 接口与运行工作流 · 一键复跑
#
# 覆盖：
#   0) 契约一致性静态校验（vision.yaml → generated/*、lower_link generator、固件对账）
#   1) 最小 rosidl 包构建（把 generated/msg/*.msg 变成真正的 ROS 消息）
#   2) 视觉契约消费者实验（16 例）
#   3) 视觉后端管道实验（真实源码直编）
#   4) 导航适配层实验（真实 nav_node 二进制 + mock 输入）
#   5) 决策节点可构建性判定
#
# 只读源码，产物写 ${AUDIT_WORK:-/tmp/audit-20261208/work}/iface_* 与 evidence/interface/logs。
# 需要先按 evidence/reports/repro_record.md §1 ② 用 .repos 导入源码到 ${AUDIT_WORK}/baseline_dev 与 ${AUDIT_WORK}/dev_head。
# 用法: ./repro.sh [--skip-nav] [--skip-build]
set +u
set -o pipefail
# 默认在仓库根（ZQU-Foray/.github）内运行：ROOT=仓库根，证据目录=evidence。
ROOT=${AUDIT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}
BASE=${AUDIT_WORK:-/tmp/audit-20261208/work}/baseline_dev
HEAD=${AUDIT_WORK:-/tmp/audit-20261208/work}/dev_head
EV=$ROOT/evidence/interface
EXP=$EV/experiments
LOGS=$EV/logs
mkdir -p "$LOGS"
SKIP_NAV=0; SKIP_BUILD=0
for a in "$@"; do
  [[ "$a" == "--skip-nav" ]] && SKIP_NAV=1
  [[ "$a" == "--skip-build" ]] && SKIP_BUILD=1
done
source /opt/ros/humble/setup.bash

hr() { printf '\n===== %s =====\n' "$*"; }

########################################################################
hr "0a) vision.yaml → generated/* 重生成一致性（diesel_interfaces@9235f49）"
IFACE=$BASE/diesel_interfaces
CHK=$ROOT/work/iface_gencheck/diesel_interfaces
mkdir -p "$(dirname "$CHK")"
if [[ ! -d "$CHK" ]]; then
  rsync -a --exclude .git "$IFACE/" "$CHK/"
fi
( cd "$CHK" && python3 scripts/gen_vision.py ) 2>&1 | tee "$LOGS/gen_vision_regen.log"
if git diff --no-index --stat "$IFACE/generated" "$CHK/generated" >"$LOGS/gen_vision_diff.log" 2>&1; then
  echo "[PASS] generated/ 与 vision.yaml 同步（重生成无差异）"
else
  echo "[FAIL] generated/ 与 vision.yaml 不一致，见 $LOGS/gen_vision_diff.log"
fi

hr "0b) lower_link 生成器（generated/lower_link.hpp 是否与规范一致）"
mkdir -p "$ROOT/work/iface_lowerlink"
rsync -a --exclude .git "$IFACE/" "$ROOT/work/iface_lowerlink/"
( cd "$ROOT/work/iface_lowerlink" && python3 scripts/gen_lower_link.py ) 2>&1 | tee "$LOGS/gen_lower_link_regen.log"
if git diff --no-index --stat "$IFACE/generated/lower_link.hpp" \
     "$ROOT/work/iface_lowerlink/generated/lower_link.hpp" >>"$LOGS/gen_lower_link_regen.log" 2>&1; then
  echo "[PASS] lower_link.hpp 与 protocol/lower_link.yaml 同步"
else
  echo "[FAIL] lower_link.hpp 不一致"
fi
echo "--- lower_link.yaml 的消息表（注意 messages 是否为空）---"
sed -n '/^messages:/,/^[a-z_]*:/p' "$IFACE/protocol/lower_link.yaml" | head -20

hr "0c) RoboLink CONTROL_SNAPSHOT 双端对账（platform ↔ foray_mcu）"
FW=$ROOT/work/iface_firmware/foray_mcu
PLAT=$BASE/diesel_platform/src/diesel_platform_core/src/link/robolink_codec.cpp
if [[ -f $FW/src/middleware/robolink/messages.cpp ]]; then
  echo "--- platform robolink_codec.cpp 的 CONTROL_SNAPSHOT 偏移 ---"
  grep -n "kControlPayloadSize\|append_f32\|append_u16\|put_f32" "$PLAT" \
    | sed -n '/333/,/400/p' | head -5
  grep -n "kControlPayloadSize" "$PLAT"
  echo "--- 固件 messages.cpp 的 CONTROL_SNAPSHOT 偏移/长度 ---"
  grep -n "CONTROL_SNAPSHOT_SIZE\|encode_control_snapshot" -A 3 "$FW/src/middleware/robolink/messages.hpp" | head -20
  state_off=$(grep -n "get_u16(payload + 46)" "$FW/src/middleware/robolink/messages.cpp" | head -1)
  echo "固件拒收条件（flags 保留位 / offset46 非零）: ${state_off:-（未找到，需人工核对）}"
else
  echo "[SKIP] 固件未克隆；克隆命令："
  echo "  git clone --depth 1 -b dev https://github.com/ZQU-Foray/foray_mcu $FW"
fi

if [[ $SKIP_BUILD -eq 0 ]]; then
  hr "1) 构建最小 rosidl 包 diesel_interfaces（消息体逐字复制自 generated/msg）"
  ( cd "$ROOT/work/iface_msgs" && \
    colcon build --packages-select diesel_interfaces \
      --cmake-args -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS="-I/opt/ros/humble/include" ) \
    2>&1 | tail -5 | tee "$LOGS/build_iface_msgs.log"
  echo "注意：消息定义里 TargetClass/ObservationSource/TrackState 三个枚举字段改成了 uint8，"
  echo "      原因见 contract_findings.md F-07（rosidl 不支持 .msg 里出现未定义的枚举类型名）。"
fi

hr "2) 视觉契约消费者实验"
"$EXP/run_cpp_vision_consumer.sh" 2>&1 | tee "$LOGS/exp_vision_contract_consumer.log" | tail -20

hr "3) 视觉后端管道实验"
"$EXP/run_backend_pipeline.sh" 2>&1 | tee "$LOGS/exp_backend_pipeline.log" | tail -20

if [[ $SKIP_NAV -eq 0 ]]; then
  hr "4) 导航适配层实验（真实 nav_node 二进制）"
  NAVWS=$ROOT/work/iface_nav_build_ws
  if [[ ! -x "$NAVWS/install/diesel_navigation/lib/diesel_navigation/nav_node" ]]; then
    echo "--- 构建 diesel_navigation@$(git -C "$BASE/diesel_navigation" rev-parse --short HEAD) ---"
    mkdir -p "$NAVWS/src"
    [[ -e "$NAVWS/src/diesel_navigation" ]] || ln -s "$BASE/diesel_navigation" "$NAVWS/src/diesel_navigation"
    ( cd "$NAVWS" && colcon build --packages-select diesel_navigation ) 2>&1 | tail -5
  fi
  "$EXP/run_nav_experiments.sh" >"$LOGS/nav_experiments_all.log" 2>&1 || true
  grep -E "=====|cmd_vel=" "$LOGS/nav_experiments_all.log"
fi

hr "5) 决策节点可构建性（diesel_decision dev 头）"
"$EXP/run_decision_experiments.sh" 2>&1 | tail -25
echo
echo "注意：Humble 默认只带 BehaviorTree.CPP v3（ros-humble-behaviortree_cpp_v3 3.8.7），"
echo "      决策 CMake 只认包名 behaviortree_cpp 且要求 >=4。构建流产出的证据"
echo "      （装 ros-humble-behaviortree-cpp 4.11.1 到自建前缀后 2 packages finished、"
echo "       diesel_decision_node + diesel_mock_world 可用）见 evidence/decision_humble_evidence.md。"

hr "完成"
cat <<'EOF'
读法：
  logs/exp_vision_contract_consumer.log   视觉契约 16 例逐条判定
  logs/exp_backend_pipeline.log           后端新鲜度/时钟/未标定断言
  logs/nav_experiments_all.log            导航 5 场景 × 7 目标阶段
  logs/nav_node_*.log                     导航节点自身日志（新目标/规划/失败/到达）
  logs/exp_decision_build.log             decision_node 是否可构建
结论请对照 evidence/interface/interface_matrix.md 与 contract_findings.md。
EOF