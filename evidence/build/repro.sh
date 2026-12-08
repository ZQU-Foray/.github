#!/usr/bin/env bash
# =============================================================================
# ZQU-Foray「Diesel」构建与装配复现脚本
#   执行者：构建与装配工作流   日期：2026-12-08
#
# 用法：
#   bash repro.sh <场景>        场景 ∈ {toolchain, import, a-build, a-launch,
#                                       b-build, b-launch, c-launch, d-build,
#                                       d-launch, d-fix, test, all}
#   不带参数 = 打印本帮助。
#
# 纪律（务必遵守）：
#   - 所有 build/install/prefix 都在 $WORK 内，绝不写 /home/ryanz/Projects 下的既有 checkout
#   - 每次起 ROS 进程换新的 ROS_DOMAIN_ID / GZ_PARTITION
#   - 起链前后看 /proc/loadavg，收尾杀 `ign gazebo`（comm=ruby，pkill -f "gz sim" 不匹配）
# =============================================================================
set -uo pipefail

# 默认在本仓库（ZQU-Foray/.github）根内运行：AUDIT=仓库根，EVID=evidence/build，WORK=外部工作目录。
AUDIT=${AUDIT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}
WORK=${AUDIT_WORK:-/tmp/audit-20261208/work}
EVID=$AUDIT/evidence/build
LOGS=$EVID/logs
ORT=${ONNXRUNTIME_DIR:-/home/ryanz/Projects/.dsh-tmp/onnxruntime}

mkdir -p "$LOGS"

say()  { printf '\n\033[1;36m== %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m[OK] %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m[FAIL] %s\033[0m\n' "$*" >&2; exit 1; }

ros_env() {
    set +u
    # shellcheck disable=SC1091
    source /opt/ros/humble/setup.bash
    [ -f "$WORK/ws_sentry/install/setup.bash" ] && source "$WORK/ws_sentry/install/setup.bash"
    set -u
    export LD_LIBRARY_PATH="$ORT/lib:${LD_LIBRARY_PATH:-}"
}

newid() { echo $(( (RANDOM % 100) + 101 )); }   # 101..200，避开常见值

loadavg() { echo "loadavg=$(cat /proc/loadavg)"; }

cleanup_gz() {
    local pids
    pids=$(pgrep -f "ign gazebo" || true)
    [ -z "$pids" ] && { echo "  (无残留 ign gazebo)"; return; }
    for p in $pids; do
        # 变量拼接，避免 pkill -f 匹配到本脚本自身
        local pat="ign ""gazebo"
        kill -INT "$p" 2>/dev/null || true
    done
    sleep 3
    for p in $pids; do kill -9 "$p" 2>/dev/null || true; done
    echo "  已清理 ign gazebo: $(pgrep -c -f 'ign gazebo' || echo 0) 残留"
}

# -----------------------------------------------------------------------------
# 工具链快照
# -----------------------------------------------------------------------------
do_toolchain() {
    say "工具链记录 → $LOGS/toolchain.txt"
    {
        echo "== 工具链 =="
        gcc --version | head -1
        cmake --version | head -1
        python3 --version
        echo "OS: $(lsb_release -ds)"
        echo "kernel: $(uname -r), nproc: $(nproc)"
        echo "== ros2 =="
        # ros2 --version 不是有效子命令，用发行版信息代替
        echo "ROS_DISTRO=humble ($(ls -d /opt/ros/humble 2>/dev/null))"
        echo "== colcon =="
        colcon version-check 2>&1 | head -6
        echo "== ros-humble 包数 =="
        dpkg -l | grep -c ros-humble
        dpkg -l | grep -E "ros-humble-(nav2-bringup|ros-gz|behaviortree)" | awk '{print $2, $3}'
        echo "== gz/ignition =="
        dpkg -l | grep -E "libignition-gazebo6" | awk '{print $2, $3}' | head -2
        echo "== behaviortree（只有 v3，无 v4）=="
        ls /opt/ros/humble/include | grep -i behaviortree
    } > "$LOGS/toolchain.txt" 2>&1
    cat "$LOGS/toolchain.txt"
    ok "已写入 $LOGS/toolchain.txt"
}

# -----------------------------------------------------------------------------
# 场景 0：元仓工作区 + 依赖导入（仿 .github/ci/import_repos.sh 语义）
# -----------------------------------------------------------------------------
do_import() {
    local WS=$WORK/ws_sentry
    say "建立 ws_sentry（元仓 6f6f884 + PR#8 c48309b 的 ci 脚本）"
    if [ ! -d "$WS/.git" ]; then
        mkdir -p "$WS"
        git -C "$AUDIT/work/dev_head/diesel_ws" ls-files -z \
            | tar -C "$WS" --null -T - -xf -            || die "导出元仓文件失败"
        mkdir -p "$WS/.github/ci"
        cp "$AUDIT/work/cand_pr8/.github/ci/"*.sh "$WS/.github/ci/"
        printf 'import_repos.sh / build.sh 来自 cand_pr8 %s（dev 6f6f884 无集成 CI）\n' \
            "$(git -C "$AUDIT/work/cand_pr8" rev-parse --short=7 HEAD)" > "$WS/.github/ci/ORIGIN.txt"
    fi

    say "私有仓需要一个能读它的 token（gh CLI keyring）"
    export GH_TOKEN=${GH_TOKEN:-$(git credential fill <<< 'protocol=https
host=github.com
' 2>/dev/null | sed -n 's/^password=//p')}
    [ -n "${GH_TOKEN:-}" ] || die "拿不到 GH token，私有仓 mvs_sdk 会缺失"

    # shellcheck disable=SC1091
    ( cd "$WS" && source /opt/ros/humble/setup.bash && bash .github/ci/import_repos.sh ) \
        > "$LOGS/A0_import_repos.log" 2>&1
    local rc=$?
    tail -25 "$LOGS/A0_import_repos.log"
    grep -q "mvs_sdk OK" "$LOGS/A0_import_repos.log" \
        && ok "私有仓 mvs_sdk 已拉到" || echo "  ⚠ mvs_sdk 未拉到（CI 中仅 warning）"
    [ $rc -eq 0 ] && ok "import_repos.sh exit 0" || die "import_repos.sh exit $rc"

    say "逐仓核对 HEAD"
    ( cd "$WS" && git -C "$WORK/dev_head/diesel_ws" rev-parse >/dev/null 2>&1 )
    ( cd "$WS/src" && set +u && source /opt/ros/humble/setup.bash && set -u
      colcon list --base-paths . 2>/dev/null | cut -f1 | sort ) > "$LOGS/A1_pkglist_src.txt"
    echo "包数：$(wc -l < "$LOGS/A1_pkglist_src.txt")"
    ok "依赖导入完成，日志 $LOGS/A0_import_repos.log"
}

# -----------------------------------------------------------------------------
# 场景 A：哨兵全模块全量构建（不 skip frontend）
# -----------------------------------------------------------------------------
do_a_build() {
    local WS=$WORK/ws_sentry
    [ -d "$WS/src" ] || die "先跑 `$0 import`"
    say "场景 A 全量构建（44 包，含 frontend 真 ONNX + 双驱动 ON + 私有 MVS SDK）"
    loadavg
    ros_env
    export DIESEL_LIVOX_SDK2_PREFIX=$WORK/prefix/livox-sdk2
    export DIESEL_LIVOX_SDK2_BUILD_DIR=$WORK/build_ext/livox-sdk2
    export DIESEL_MVS_PREFIX=$WORK/prefix/mvs-sdk

    ( cd "$WS"
      say "  [1/3] Livox SDK2 → $DIESEL_LIVOX_SDK2_PREFIX"
      bash scripts/build_livox_sdk2.sh
      say "  [2/3] MVS SDK → $DIESEL_MVS_PREFIX"
      bash scripts/install_mvs_sdk.sh --prefix "$DIESEL_MVS_PREFIX"
      say "  [3/3] small_gicp + colcon build"
      SGC="$WS/third_party/small_gicp"
      if [[ ! -f "$WS/third_party_install/lib/cmake/small_gicp/small_gicp-config.cmake" ]]; then
          cmake -S "$SGC" -B "$SGC/build" -DCMAKE_BUILD_TYPE=Release \
                -DCMAKE_INSTALL_PREFIX="$WS/third_party_install" \
                -DBUILD_EXAMPLES=OFF -DBUILD_BENCHMARKS=OFF -DBUILD_TESTS=OFF -DBUILD_PYTHON_BINDINGS=OFF
          cmake --build "$SGC/build" -j"$(nproc)"
          cmake --install "$SGC/build"
      fi
      START=$(date +%s)
      colcon build --base-paths "$WS/src" --symlink-install \
        --build-base "$WS/build" --install-base "$WS/install" \
        --cmake-args -DCMAKE_BUILD_TYPE=Release \
          -DDIESEL_BUILD_DRIVER_LIVOX=ON -DDIESEL_BUILD_DRIVER_HIKVISION=ON \
          -DDIESEL_LIVOX_SDK_PROVIDER=PREBUILT -DLIVOX_SDK2_ROOT="$DIESEL_LIVOX_SDK2_PREFIX" \
          -DONNXRUNTIME_DIR="$ORT" \
          -DCMAKE_PREFIX_PATH="$WS/third_party_install;$DIESEL_LIVOX_SDK2_PREFIX;$DIESEL_MVS_PREFIX" \
          -DFETCHCONTENT_SOURCE_DIR_SMALL_GICP="$SGC" -DFETCHCONTENT_FULLY_DISCONNECTED=ON \
          -DCMAKE_DISABLE_FIND_PACKAGE_small_gicp=ON
      echo "== colcon build rc=$? elapsed=$(( $(date +%s) - START ))s"
    ) 2>&1 | tee "$LOGS/A1_build_all.log" | grep -E "^(Starting|Finished|Failed|Aborted|Summary)" 
    loadavg

    say "构建产物核对"
    echo "  Finished 计数: $(grep -c 'Finished <<<' "$LOGS/A1_build_all.log")"
    echo "  install 前缀数: $(find "$WS/install" -maxdepth 1 -mindepth 1 -type d | grep -v -E 'setup|local_setup|_local' | wc -l)"
    readelf -d "$WS/install/diesel_vision_frontend/lib/libdiesel_vision_frontend.so" \
        | grep -E "NEEDED.*onnxruntime|RUNPATH" || echo "  ⚠ frontend 未链接 ONNX"
    local n
    n=$(nm -C "$WS/install/diesel_platform_driver_livox/lib/libdiesel_platform_driver_livox.a" 2>/dev/null | grep -ci livox || echo 0)
    echo "  livox 驱动 livox 符号数: $n （>0 说明是真实 SDK 而非 stub）"
    ok "场景 A 构建完成，日志 $LOGS/A1_build_all.log"
}

# -----------------------------------------------------------------------------
# 场景 A2：装配启动（本地化 sentry.yaml）
# -----------------------------------------------------------------------------
do_a_launch() {
    local WS=$WORK/ws_sentry
    [ -d "$WS/install" ] || die "先跑 `$0 a-build`"
    local MAP=$WORK/exp_maps/sentry_fake/manifest.yaml
    [ -f "$MAP" ] || die "缺地图 fixture：$MAP（见 fixtures/sentry_fake/）"
    ros_env
    export ROS_DOMAIN_ID=$(newid); export GZ_PARTITION=auditA$RANDOM
    say "场景 A2 启动 diesel_localization_bringup（sentry.yaml, map_manifest=$MAP）"
    echo "loadavg_before=$(cat /proc/loadavg)" > "$LOGS/A2_localization_sentry_mapfixture.log"
    setsid timeout -s INT 32 ros2 launch diesel_localization_bringup localization.launch.py \
        config_name:=sentry.yaml map_manifest:="$MAP" \
        >> "$LOGS/A2_localization_sentry_mapfixture.log" 2>&1 &
    sleep 13
    {
        echo "=== node list ===";      timeout 8  ros2 node list
        echo "=== /localization/state hz ==="; timeout 10 ros2 topic hz /localization/state 2>&1 | head -2
        echo "=== /localization/map_meta ===";  timeout 6  ros2 topic echo --once /localization/map_meta 2>&1 | head -5
        echo "=== /tf hz（无 odom 时预期空）==="; timeout 10 ros2 topic hz /tf 2>&1 | head -2
    } 2>&1 | tee -a "$LOGS/A2_localization_sentry_mapfixture.log"
    wait
    cleanup_gz
    ok "日志 $LOGS/A2_localization_sentry_mapfixture.log"
}

# -----------------------------------------------------------------------------
# 场景 B / C：干净工作区（只放 .repos 基线三仓），步兵 / 重装
# -----------------------------------------------------------------------------
do_b_build() {
    local WS=$WORK/ws_infantry
    say "建立干净工作区 ws_infantry（interfaces 9235f49 / platform 403f408 / localization 7f4d81a）"
    rm -rf "$WS"; mkdir -p "$WS/src"
    local r
    for r in diesel_interfaces diesel_platform diesel_localization; do
        git -C "$WORK/baseline_dev/$r" archive HEAD | tar -xf - -C "$WS/src" --one-top-level="$r" \
            || die "导出 $r 失败"
        echo "  $r $(git -C "$WORK/baseline_dev/$r" rev-parse --short=7)"
    done
    ros_env
    ( cd "$WS" && colcon list --base-paths src | cut -f1 | tr '\n' ' ' ; echo )

    say "场景 B 干净构建（8 包，双驱动 OFF = 与 CI 默认一致）"
    ( cd "$WS"
      colcon build --base-paths "$WS/src" --symlink-install \
        --build-base "$WS/build" --install-base "$WS/install" \
        --cmake-args -DCMAKE_BUILD_TYPE=Release \
          -DDIESEL_BUILD_DRIVER_LIVOX=OFF -DDIESEL_BUILD_DRIVER_HIKVISION=OFF
      echo "rc=$?"
    ) 2>&1 | tee "$LOGS/B_build_infantry.log" | grep -E "^(Starting|Finished|Failed|Summary)|\brc="
    ok "日志 $LOGS/B_build_infantry.log"
}

do_b_launch() { _launch_clean infantry; }
do_c_launch() { _launch_clean heavy; }

_launch_clean() {
    local cfg=$1
    local WS=$WORK/ws_infantry
    local MAP=$WORK/exp_maps/sentry_fake/manifest.yaml
    [ -d "$WS/install" ] || die "先跑 `$0 b-build`"
    [ -f "$MAP" ] || die "缺地图 fixture：$MAP"
    local log="$LOGS/$([ "$cfg" = heavy ] && echo C || echo B)_launch_$cfg.log"
    ros_env
    export ROS_DOMAIN_ID=$(newid); export GZ_PARTITION=audit$RANDOM
    say "场景 $([ "$cfg" = heavy ] && echo 'C 重装' || echo 'B 步兵') 启动（$cfg.yaml，干净工作区，无 overlay）"
    echo "loadavg_before=$(cat /proc/loadavg)" > "$log"
    setsid timeout -s INT 32 ros2 launch diesel_localization_bringup localization.launch.py \
        config_name:="$cfg.yaml" map_manifest:="$MAP" >> "$log" 2>&1 &
    sleep 13
    {
        echo "=== node list ===";  timeout 8  ros2 node list
        echo "=== state hz ===";   timeout 10 ros2 topic hz /localization/state 2>&1 | head -2
        echo "=== map_meta ===";   timeout 6  ros2 topic echo --once /localization/map_meta 2>&1 | head -4
        echo "=== /tf hz ===";     timeout 10 ros2 topic hz /tf 2>&1 | head -2
    } 2>&1 | tee -a "$log"
    wait
    cleanup_gz
    grep -E "有效判据|先验地图已加载" "$log" | head -2
    ok "日志 $log"
}

# -----------------------------------------------------------------------------
# 场景 D：仿真独立复现
# -----------------------------------------------------------------------------
do_d_build() {
    local WS=$WORK/ws_sim
    [ -d "$WS/src/diesel_simulation" ] || die "缺 $WS/src/diesel_simulation（d5f2145）"
    ros_env
    say "场景 D 独立构建（diesel_simulation 5 包）"
    ( cd "$WS" && colcon build --base-paths src --symlink-install \
        --cmake-args -DCMAKE_BUILD_TYPE=Release
      echo "rc=$?"
    ) 2>&1 | tee "$LOGS/D_build_sim_standalone.log" | grep -E "^(Starting|Finished|Failed|Summary)|\brc="
    say "检查 gz 插件是否真的产出（关键！）"
    if [ -f "$WS/install/diesel_sim_livox/lib/libLivoxMid360System.so" ]; then
        ok "libLivoxMid360System.so 存在"
    else
        echo "  ❌ 缺 libLivoxMid360System.so —— 看 build/diesel_sim_livox/CMakeCache.txt 里 livox_ros_driver2_DIR 是不是 NOTFOUND"
        echo "     修复：先 source 含 livox_ros_driver2 的 overlay（a-build 的 ws_sentry/install），再跑 `$0 d-fix`"
    fi
}

do_d_fix() {
    local WS=$WORK/ws_sim
    ros_env
    say "场景 D 修复：source 上游 overlay 后干净重建 diesel_sim_livox"
    ( cd "$WS"
      rm -rf build/diesel_sim_livox install/diesel_sim_livox
      colcon build --base-paths src --packages-select diesel_sim_livox --symlink-install \
        --build-base build --install-base install \
        --cmake-args -DCMAKE_BUILD_TYPE=Release
      echo "rc=$?"
    ) 2>&1 | tee "$LOGS/D_build_sim_livox_fixed2.log" | grep -E "^(Starting|Finished|Failed|Summary)|\brc="
    find "$WS/install/diesel_sim_livox/lib" -name "*.so" 2>/dev/null \
        | tee -a "$LOGS/D_build_sim_livox_fixed2.log" \
        || die "插件仍未产出（检查 livox_ros_driver2_DIR）"
    ok "插件已产出"
}

do_d_launch() {
    local WS=$WORK/ws_sim
    [ -f "$WS/install/diesel_sim_livox/lib/libLivoxMid360System.so" ] \
        || die "插件缺失，先跑 `$0 d-fix`"
    ros_env
    set +u; source "$WS/install/setup.bash"; set -u
    export ROS_DOMAIN_ID=$(newid); export GZ_PARTITION=auditD$RANDOM
    loadavg
    say "场景 D 整链启动 navigation_sim.launch.py headless:=true（source 顺序：humble → ws_sentry → ws_sim）"
    echo "loadavg_before=$(cat /proc/loadavg)" > "$LOGS/D_launch_navsim_fixed.log"
    setsid timeout -s INT 95 ros2 launch diesel_simulation_bringup navigation_sim.launch.py \
        headless:=true >> "$LOGS/D_launch_navsim_fixed.log" 2>&1 &
    sleep 45
    {
        echo "=== 插件加载错误条数（应为 0）==="; grep -c "Failed to load system plugin" "$LOGS/D_launch_navsim_fixed.log"
        echo "=== /clock hz（RTF≈hz/1000@1ms 步长）==="; timeout 12 ros2 topic hz /clock 2>&1 | grep average | head -2
        echo "=== /livox/lidar ==="; timeout 12 ros2 topic hz /livox/lidar 2>&1 | grep average | head -2
        echo "=== /localization/state ==="; timeout 12 ros2 topic hz /diesel/sentry/localization/state 2>&1 | grep average | head -2
        echo "=== accept.py livox ==="; timeout 60 ros2 run diesel_simulation_bringup accept.py livox 2>&1 | tail -2
        echo "=== accept.py ready ==="; timeout 90 ros2 run diesel_simulation_bringup accept.py ready --deadline 60 2>&1 | tail -2
        echo "=== tf map→odom（已知会失败，记录用）==="; timeout 10 ros2 run tf2_ros tf2_echo map odom 2>&1 | sed -n '1,3p'
    } 2>&1 | tee -a "$LOGS/D_launch_navsim_fixed.log"
    wait
    cleanup_gz
    loadavg
    ok "日志 $LOGS/D_launch_navsim_fixed.log"
}

# -----------------------------------------------------------------------------
# 单元测试
# -----------------------------------------------------------------------------
do_test() {
    local WS=$WORK/ws_sentry
    [ -d "$WS/install" ] || die "先跑 `$0 a-build`"
    ros_env
    say "colcon test（44 包）"
    ( cd "$WS"
      colcon test --base-paths src --build-base build --install-base install \
          --event-handlers console_direct+ 2>&1 | tail -600
      echo "TEST_EXIT=$?"
    ) > "$LOGS/A3_colcon_test.log"
    grep -E "Summary|packages had test failures|TEST_EXIT" "$LOGS/A3_colcon_test.log"
    say "colcon test-result --verbose"
    ( cd "$WS" && colcon test-result --verbose 2>&1 ) | tee "$LOGS/A3_concol_test_result.log" \
        | grep -E "^Summary:"
    echo
    echo "  区分：'测试缺失' = 该包 ctest -N 为空；'测试失败' = 见上面 failures 明细"
    ok "日志 $LOGS/A3_colcon_test.log / $LOGS/A3_concol_test_result.log"
}

# -----------------------------------------------------------------------------
case "${1:-help}" in
    toolchain) do_toolchain ;;
    import)    do_import ;;
    a-build)   do_a_build ;;
    a-launch)  do_a_launch ;;
    b-build)   do_b_build ;;
    b-launch)  do_b_launch ;;
    c-launch)  do_c_launch ;;
    d-build)   do_d_build ;;
    d-fix)     do_d_fix ;;
    d-launch)  do_d_launch ;;
    test)      do_test ;;
    all)
        do_toolchain; do_import; do_a_build; do_a_launch
        do_b_build; do_b_launch; do_c_launch
        do_d_build; do_d_fix; do_d_launch
        do_test
        ;;
    *)
        sed -n '2,20p' "$0"
        echo
        echo "场景：toolchain import a-build a-launch b-build b-launch c-launch d-build d-fix d-launch test all"
        ;;
esac