#!/usr/bin/env bash
# 实验脚本（非仓库产物）：场景 A 全量构建，含 frontend 真 ONNX、双驱动 ON、私有 MVS SDK
set -euo pipefail
set +u; source /opt/ros/humble/setup.bash; set -u
WS=/home/ryanz/Projects/audit-20261208/work/ws_sentry
cd "$WS"
export DIESEL_LIVOX_SDK2_PREFIX=/home/ryanz/Projects/audit-20261208/work/prefix/livox-sdk2
export DIESEL_LIVOX_SDK2_BUILD_DIR=/home/ryanz/Projects/audit-20261208/work/build_ext/livox-sdk2
export DIESEL_MVS_PREFIX=/home/ryanz/Projects/audit-20261208/work/prefix/mvs-sdk
echo "== [1/4] Livox SDK2 -> $DIESEL_LIVOX_SDK2_PREFIX"
bash scripts/build_livox_sdk2.sh
echo "== [2/4] MVS SDK -> $DIESEL_MVS_PREFIX"
bash scripts/install_mvs_sdk.sh --prefix "$DIESEL_MVS_PREFIX"
echo "== [3/4] small_gicp -> third_party_install"
SGC="$WS/third_party/small_gicp"
if [[ ! -f "$WS/third_party_install/lib/cmake/small_gicp/small_gicp-config.cmake" ]]; then
  cmake -S "$SGC" -B "$SGC/build" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$WS/third_party_install" \
    -DBUILD_EXAMPLES=OFF -DBUILD_BENCHMARKS=OFF -DBUILD_TESTS=OFF -DBUILD_PYTHON_BINDINGS=OFF
  cmake --build "$SGC/build" -j"$(nproc)"
  cmake --install "$SGC/build"
fi
echo "== [4/4] colcon build（44 包，不 skip）"
START=$(date +%s)
colcon build --base-paths "$WS/src" --symlink-install \
  --build-base "$WS/build" --install-base "$WS/install" \
  --cmake-args -DCMAKE_BUILD_TYPE=Release \
    -DDIESEL_BUILD_DRIVER_LIVOX=ON -DDIESEL_BUILD_DRIVER_HIKVISION=ON \
    -DDIESEL_LIVOX_SDK_PROVIDER=PREBUILT -DLIVOX_SDK2_ROOT="$DIESEL_LIVOX_SDK2_PREFIX" \
    -DONNXRUNTIME_DIR=/home/ryanz/Projects/.dsh-tmp/onnxruntime \
    -DCMAKE_PREFIX_PATH="$WS/third_party_install;$DIESEL_LIVOX_SDK2_PREFIX;$DIESEL_MVS_PREFIX" \
    -DFETCHCONTENT_SOURCE_DIR_SMALL_GICP="$SGC" -DFETCHCONTENT_FULLY_DISCONNECTED=ON \
    -DCMAKE_DISABLE_FIND_PACKAGE_small_gicp=ON 2>&1
RC=$?
echo "== colcon build rc=$RC elapsed=$(( $(date +%s) - START ))s"
exit $RC
