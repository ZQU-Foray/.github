#!/usr/bin/env bash
# 导航接口实验：真实 diesel_navigation@66c2e5a 的 ROS 适配层 (ros/nav_node.cpp) + 自写 mock 输入。
#
# 注意：
#  1) diesel_navigation 是纯 CMake 包（build_type=cmake，无 ament_package()），install 前缀里
#     没有 ament resource index，`ros2 run diesel_navigation nav_node` 会报
#     "Package 'diesel_navigation' not found"。这里直接执行 install 里的二进制。
#  2) 所有 python mock 都写日志文件；输出不经过管道，避免 tee/管道与 SIGTERM 互相拖死。
#
# 用法: ./run_nav_experiments.sh [nav_ws_root]
set +u
NAV_WS=${1:-/home/ryanz/Projects/audit-20261208/work/iface_nav_build_ws}
NAV_NODE="$NAV_WS/install/diesel_navigation/lib/diesel_navigation/nav_node"
if [[ ! -x "$NAV_NODE" ]]; then
  echo "找不到 nav_node: $NAV_NODE" >&2
  echo "先构建：source /opt/ros/humble/setup.bash && colcon build --packages-select diesel_navigation" >&2
  exit 2
fi
HERE=$(cd "$(dirname "$0")" && pwd)
LOGS=$HERE/../logs
mkdir -p "$LOGS"
source /opt/ros/humble/setup.bash
export RCUTILS_LOGGING_BUFFERED_STREAM=1

run_case() {  # $1 = case 名, $2... = emitter 额外参数
  local case_name=$1; shift
  local node_log=$LOGS/nav_node_$case_name.log
  echo "===== case: $case_name ($*) ====="
  timeout -s INT 60 "$NAV_NODE" >"$node_log" 2>&1 &
  local node_pid=$!
  sleep 1.5
  timeout -s INT 56 python3 "$HERE/nav_pose_emitter.py" "$@" >"$LOGS/emitter_$case_name.log" 2>&1 &
  local emit_pid=$!
  sleep 0.8
  timeout -s INT 50 python3 "$HERE/nav_goal_producer.py" >"$LOGS/nav_probe_$case_name.log" 2>&1
  sleep 0.5
  kill -INT $node_pid 2>/dev/null; kill -INT $emit_pid 2>/dev/null
  wait $node_pid 2>/dev/null; wait $emit_pid 2>/dev/null
  sed "s/^/[$case_name] /" "$LOGS/nav_probe_$case_name.log"
  echo "[$case_name] --- nav_node 关键日志（抽样）---"
  grep -E "新目标|规划成功|规划失败|导航失败|到达目标|还缺" "$node_log" \
    | awk 'NR%12==1' | sed "s/^/[$case_name]   /"
  sleep 0.4
}

# 定位中途失效：前 12 s 正常，之后彻底停发 odom。
# 目的：暴露 nav_node 的 has_pose_ 一旦为真就永不复位（见 interface_matrix.md §四）。
run_case odom_stops --stop-after 12.0

run_case healthy
run_case no_odom --no-odom
run_case odom_wrong_frame --odom-frame odom
run_case odom_stamp_ahead --odom-stamp-offset 5.0
run_case nan_yaw --nan-yaw-after 25.0
echo "===== 全部结束 ====="