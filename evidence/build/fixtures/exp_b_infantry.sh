#!/usr/bin/env bash
# 实验（非仓库产物）：场景 B 干净工作区构建 —— 只用 .repos 锁定基线的 interfaces/platform/localization
set -euo pipefail
set +u; source /opt/ros/humble/setup.bash; set -u
WS=/home/ryanz/Projects/audit-20261208/work/ws_infantry
cd "$WS"
colcon build --base-paths "$WS/src" --symlink-install --build-base "$WS/build" --install-base "$WS/install" \
  --cmake-args -DCMAKE_BUILD_TYPE=Release -DDIESEL_BUILD_DRIVER_LIVOX=OFF -DDIESEL_BUILD_DRIVER_HIKVISION=OFF 2>&1
echo "rc=$?"
