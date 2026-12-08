#!/usr/bin/env bash
# 复跑：后端契约实验（diesel_vision_backend@b97bed6 真实头文件 + 源码，无 ROS）
set -eo pipefail
SRC=/home/ryanz/Projects/audit-20261208/work/baseline_dev/diesel_vision_backend
EIG=$(find /usr/include /usr/local/include /opt/ros/humble/include -maxdepth 2 -name Eigen -type d 2>/dev/null | head -1)
EIG=$(dirname "$EIG")
cd "$(dirname "$0")"
g++ -std=c++17 -O1 -I"$SRC/include" -I"$EIG" \
  run_backend_pipeline.cpp "$SRC/src/aim_pipeline.cpp" "$SRC/src/tracker.cpp" \
  "$SRC/src/aimer.cpp" "$SRC/src/world_snapshot.cpp" "$SRC/src/fusion.cpp" \
  "$SRC/src/sp_association.cpp" "$SRC/src/target.cpp" "$SRC/src/tracked_aim.cpp" \
  "$SRC/src/world_aim_solver.cpp"  -o /tmp/backend_pipeline
/tmp/backend_pipeline
