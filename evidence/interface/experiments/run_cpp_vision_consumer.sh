#!/usr/bin/env bash
# 复跑：视觉契约消费者实验（真实 rosidl 类型，无 ROS 运行时）
set -eo pipefail
WS=/home/ryanz/Projects/audit-20261208/work/iface_msgs
cd "$(dirname "$0")"
source /opt/ros/humble/setup.bash
source "$WS/install/setup.bash"
g++ -std=c++17 -O1 -Wall \
  -I"$WS/install/diesel_interfaces/include/diesel_interfaces" \
  -I/opt/ros/humble/include \
  -I/opt/ros/humble/include/builtin_interfaces \
  -I/opt/ros/humble/include/rosidl_runtime_cpp \
  -I/opt/ros/humble/include/rosidl_runtime_c \
  -I/opt/ros/humble/include/rosidl_typesupport_interface \
  -I/opt/ros/humble/include/rcutils \
  -I/opt/ros/humble/include/std_msgs \
  vision_contract_consumer.cpp -o /tmp/vision_contract_consumer
/tmp/vision_contract_consumer
