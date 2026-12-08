#!/usr/bin/env bash
# 决策层接口实验：diesel_decision dev_head@63f3560 的 decision_node.cpp（mock 后端）。
#
# 源码事实（见 contract_findings.md F-09）：
#   - 该包的消息是自带 msg/PrototypeWorld.msg、msg/PrototypeDecision.msg，不是
#     diesel_interfaces 生成的 WorldSnapshot/Observation 家族；
#   - ROS 运行时与本地消息都挂在 OFF 的 CMake 选项后面：
#       option(DIESEL_BUILD_ROS "Build prototype ROS runtime and local messages" OFF)
#   - ws_sentry（构建工作流）没有把 diesel_decision 列入构建清单。
# 因此默认构建产物里没有 decision_node。本脚本尝试打开这些选项单独构建，判定
# 「决策→导航」两端在当前 SHA 组合下能否真正跑起来。
#
# 用法: ./run_decision_experiments.sh
set +u
HERE=$(cd "$(dirname "$0")" && pwd)
LOGS=$HERE/../logs; mkdir -p "$LOGS"
ROOT=/home/ryanz/Projects/audit-20261208
DEC=$ROOT/work/dev_head/diesel_decision
NAV_SRC=$ROOT/work/baseline_dev/diesel_navigation
WS=$ROOT/work/iface_decision_ws
source /opt/ros/humble/setup.bash

echo "== 1) 依赖清单（package.xml） =="
grep -E "<(build|exec|)depend|<build_type" "$DEC/package.xml" | sed 's/^\s*//'

echo "== 2) 消息类型来源（decision_node.cpp 的 include） =="
grep -n "#include" "$DEC/src/ros/decision_node.cpp" | grep -E "msg|prototype|interfaces"

echo "== 3) 消息定义 =="
ls "$DEC/msg" 2>/dev/null

echo "== 4) CMake 选项（决定节点是否存在） =="
grep -nE "^option\(|DIESEL_BUILD_ROS|DIESEL_NAV_SOURCE_DIR" "$DEC/CMakeLists.txt" | head -12

echo "== 5) 打开 DIESEL_BUILD_ROS 后的构建尝试（独立工作区，不碰其他工作区） =="
mkdir -p "$WS/src"
[[ -e "$WS/src/diesel_decision" ]] || ln -s "$DEC" "$WS/src/diesel_decision"
(
  cd "$WS" && timeout 600 colcon build --packages-select diesel_decision \
    --cmake-args -DDIESEL_BUILD_ROS=ON -DDIESEL_NAV_SOURCE_DIR="$NAV_SRC"
) 2>&1 | tail -30 | tee "$LOGS/exp_decision_build.log"

echo "== 6) 产物清单 =="
ls -1 "$WS/install/diesel_decision/lib/diesel_decision" 2>/dev/null | tee -a "$LOGS/exp_decision_build.log" \
  || echo "（无 lib/diesel_decision 目录：节点未生成）" | tee -a "$LOGS/exp_decision_build.log"
echo "== 结论写入 $LOGS/exp_decision_build.log =="