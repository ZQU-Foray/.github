# ZQU-Foray「Diesel」上位机系统审计 —— 构建与装配验证矩阵

- 执行者：构建与装配工作流（非主审）
- 执行时间：2026-12-08 12:09 → 12:37 (+08:00)
- 宿主：Ubuntu 22.04.5 LTS / kernel 6.8.0-149 / 24 核 / ROS 2 Humble = `/opt/ros/humble` / `ignition-gazebo6 6.18.0`（Fortress）/ gcc 11.4.0 / cmake 3.22.1 / Python 3.10.12
- 隔离工作目录：`/home/ryanz/Projects/audit-20261208/work/`（所有 build/install/前缀均在此目录内，未触碰 `/home/ryanz/Projects` 下任何既有 checkout 或构建产物）
- 本文件所有结论**均标注基线 SHA**；不同基线的结果**不合并为「通过」**。

---

## 0. 状态图例

| 标记 | 含义 |
|---|---|
| ✅ 通过 | 实测成功，有日志与可复现命令 |
| ❌ 失败 | 实测失败，附首个报错原始行 |
| 🟡 受阻待验证 | 前置条件缺失（硬件/配方/入口不存在），已定位原因但无法在本机闭环 |
| ⬜ 未执行 | 本次未覆盖 |
| 🚫 非目标 | 仓库不提供该交付物（结构性缺失，已被实测证实） |

硬件类（真实雷达/相机/下位机/实车）一律 🟡 受影响未验证：本机无硬件。

---

## 1. 基线 SHA 总表

### 1.1 `.repos` 锁定基线（场景 A / B / C / D 的共同底座）

来源：`/home/ryanz/Projects/audit-20261208/work/ws_sentry/.repos`（与 `cand_pr8/.repos` 逐字节一致；由 `diesel_ws` 6f6f884 提供）

| 路径 | 仓 | SHA（短/长） | 包数 |
|---|---|---|---|
| `src/diesel_interfaces` | 自研 | `9235f49` / `9235f493cc8e57fc42c2fc5ae8ba37a83b28bdb2` | 0（Python/AST 协议仓） |
| `src/diesel_platform` | 自研 | `403f408` / `403f4081ec5a3a60b29d584df850cd68824ca98e` | 3 |
| `src/diesel_localization` | 自研 | `7f4d81a` / `7f4d81ac268ef4f6a11e1681a426fe09b32f8a9d` | 5 |
| `src/diesel_vision_frontend` | 自研 | `ac11181` / `ac11181eaa732750654ad5d7389ae5e374723436` | 1 |
| `src/diesel_vision_backend` | 自研 | `b97bed6` / `b97bed6c90e830ed6f4f988389621de976476255` | 1 |
| `src/diesel_navigation` | 自研 | `66c2e5a` / `66c2e5a25b8998a2f961fa9389a8605ee6a146fa` | 1 |
| **`src/diesel_decision`** | 自研 | **`490fde0` / `490fde0604bad367d23d590cc27e897907a9b250`** | **0 —— 纯文档，无 package.xml** |
| `src/diesel_robots` | 自研 | `3311fe5` / `3311fe5d11bad7489dc646c24426430300c75d3b` | 0 |
| `src/pb2025_sentry_nav` | 上游 fork | `5f645d6` | 含 point_lio / livox_ros_driver2 等 7 submodule |
| `third_party/livox_sdk2` | 第三方 | `f5d9375`（v1.3.1） | — |
| `third_party/mvs_sdk` | **私有** | `b55df46`（SDK V4.8.0.3） | — |
| `third_party/small_gicp` | 第三方 | `fa0cfc9` | — |
| 其余 6 个 | 第三方 | `a0541dd` `8209ec5` `7443ff0` `b5c759f` `424f50c` `47c2d1a` `2877505` | — |

### 1.2 隔离 dev 头工作区（仅用于补测 CI 外的包）

| 仓 | SHA | 用途 |
|---|---|---|
| `diesel_decision` | `63f3560`（dev 头，含 package.xml） | 唯一试图构建决策节点的基线 |
| `diesel_robots` | `3311fe5` | 查装配入口（结果：无） |
| `diesel_simulation` | `d5f2145` | 与 `.repos` 同 |
| `diesel_ws` | `6f6f884` | `.repos`/scripts 来源 |

---

## 2. 矩阵：三兵种 × 九阶段

> **重要**：`diesel_robots`（装配根，`3311fe5`）**没有任何 launch、config、package.xml 或源码**（11 个文件全是 md）。因此「整车装配启动」这一阶段对**三个兵种全部**为 🚫 非目标 —— 仓库不存在该交付物。下表 A2/C 的「启动」全部是**把下层包手工拼起来**的实验装配，**不是仓库产物**。

### 2.1 哨兵（Sentry）—— `config/sentry.yaml` @ `diesel_localization` `7f4d81a`

| 阶段 | 状态 | 证据 |
|---|---|---|
| 1. 依赖可获取 | ✅ | `import_repos.sh` exit 0，19/19 pin 命中，**含私有仓 mvs_sdk `b55df46`**；7 个 submodule 全检出；`src/ 下 package.xml 数：45` → `logs/A0_import_repos.log` |
| 2. 干净构建 | ✅ | **44/44 Finished，0 失败，`rc=0`，253 s**（含 frontend 未 skip）；`logs/A1_build_all.log` |
| 3. 干净安装 | ✅ | `install/` 下 44 个包前缀；`libdiesel_vision_frontend.so` `NEEDED libonnxruntime.so.1` + `RUNPATH /.dsh-tmp/onnxruntime/lib`；livox 驱动 `DIESEL_LIVOX_SDK_PROVIDER=PREBUILT`，`nm` 中 301 处 livox 符号（真 SDK，非 stub） |
| 4. 本仓测试 | ❌ | `2432 tests, 1 error, 644 failures, 226 skipped`；自研仓唯一真实功能失败 = `diesel_vision_backend` 2 个 gtest（握手状态机）；其余全为上游 lint → `logs/A3_colcon_test.log` |
| 5. 整车装配启动 | 🚫 | `diesel_robots` `3311fe5` 无任何装配入口。**实验装配**：`bringup + decision + navigation + platform` 手工拼装，结果见 2.5 说明 |
| 6. 跨模块链路 | 🟡→✅(仿真内) | 仅仿真内可闭环：见场景 D。实车链路 🟡 |
| 7. 实机 | 🟡 | 无硬件，受影响未验证 |
| 8. 可发布 | ❌ | 阶段 4 未绿 + CI 不含 `colcon test`（`integration.yml` 末尾自述 "TODO(集成 CI)：colcon test 待启用…现在没绿"） |

**子项 5 分解（实验装配，逐模块）**

| 模块 | 状态 | 详情 |
|---|---|---|
| `diesel_localization_bringup` + `sentry.yaml` | ✅ | 2 节点起：`/diesel_localization`、`/diesel_map_server`；`/localization/state` **50.008 Hz**；`/localization/map_meta` 正常 → `logs/A2_localization_sentry_mapfixture.log` |
| 同上但**无 map_manifest** | ❌ **高危** | 两节点各打 `[ERROR] map_manifest 未设置`，**却仍以 49.993 Hz 持续发布 `/localization/state`，位姿为 `position 0,0,0 / orientation w=1`（恒等位姿）** → `logs/A2_localization_sentry.log` |
| `diesel_decision` `decision.launch.py` @ `.repos` 490fde0 | 🚫 | 该 pin **无 package.xml**，`ros2 launch diesel_decision` → `Package 'diesel_decision' not found`。**CI 通过的 44 包不含决策节点** |
| `diesel_decision` @ dev `63f3560`，默认选项 | ❌ | 构建"成功"但 `install/diesel_decision/lib/` 只有 `libdiesel_decision_core.a`，**无 `diesel_decision_node` 可执行** → 见 2.5 |
| `diesel_decision` @ dev `63f3560`，`-DDIESEL_BUILD_ROS=ON` | ❌ | `CMake Error at CMakeLists.txt:86 (find_package): ... Could not find a package configuration file provided by "behaviortree_cpp"`；`Failed <<< diesel_decision [3.63s, exited with code 1]` |
| `diesel_navigation` `66c2e5a` | ✅构建 / 🚫装配 | 构建通过；包内**无 launch 文件**（只有 `config/*.yaml` + `maps/`），无 ROS 装配入口 |
| `diesel_platform` 驱动（stub） | 🚫 | `grep -rln "rclcpp::Node\|rclcpp::init" src/diesel_platform/src` **命中 0** —— platform 是纯库 + `libexec/diesel-net-helper`，**没有任何 ROS 节点可 launch** |

### 2.2 步兵（Infantry）—— `config/infantry.yaml` @ `diesel_localization` `7f4d81a`（+ `403f408` / `9235f49`）

| 阶段 | 状态 | 证据 |
|---|---|---|
| 1. 依赖可获取 | ✅ | 干净工作区只放 `.repos` 基线的 interfaces/platform/localization 三仓（`git archive` 导出，**无任何既有 overlay**） |
| 2. 干净构建 | ✅ | **8/8 Finished，rc=0，2 min 10 s**，`DRIVER_LIVOX=OFF DRIVER_HIKVISION=OFF` → `logs/B_build_infantry.log` |
| 3. 干净安装 | ✅ | 8 个包前缀，全部本仓自产 |
| 4. 本仓测试 | ⬜ | 本次未对 infantry 工作区单独跑 `colcon test`（A 工作区已覆盖同一批 localiztion 包） |
| 5. 装配启动 | ✅(实验) | 干净工作区 + `infantry.yaml`：`/diesel_localization`、`/diesel_map_server` 起，state **50.008 Hz**，`有效判据: fov=360.0x180.0° voxel=0.10m min_source_points=0 max_unobservable_dofs=6`，`先验地图已加载`；`/tf` 无（无 odom → INITIALIZING，符合 `localization_node.cpp:790-798` 闸门）→ `logs/B_launch_infantry.log` |
| 6. 跨模块链路 | 🟡 | 无视觉/决策/导航接入（见 2.5） |
| 7. 实机 | 🟡 | 无硬件 |
| 8. 可发布 | ❌ | 无测试记录 |

**overlay 独立性结论**：干净工作区（无 `ws_sentry` overlay 参与构建）8/8 通过 → **localization + platform 不依赖 vision / navigation / decision / pb2025_*** 这层隐式依赖在构建期**不存在**（运行时依赖见 2.5 的 bringup 参数）。

### 2.3 重装（Heavy）—— `config/heavy.yaml` @ `diesel_localization` `7f4d81a`

`heavy.yaml` 头注释原文：「本配置为装甲兵种**预留**，不参与任何默认启动或验收；保留以免丢失既有标定值。」

| 阶段 | 状态 | 证据 |
|---|---|---|
| 1. 依赖可获取 | ✅ | 复用 `ws_infantry` 干净工作区 |
| 2. 干净构建 | ✅ | 同 2.2（8/8） |
| 3. 干净安装 | ✅ | 同 2.2 |
| 4. 本仓测试 | ⬜ | 未执行 |
| 5. 装配启动 | 🟡 部分✅ | 干净工作区 + `heavy.yaml`：2 节点起，state **49.999 Hz**，`有效判据: fov=360.0x180.0° voxel=0.12m min_source_points=0 max_unobservable_dofs=6`，`先验地图已加载`，`/tf` 无 → `logs/C_launch_heavy.log` |
| 6. 跨模块链路 | 🚫 **缺配方** | 重装**没有**对应的 decision / moveit / 云台 / 发放组合、没有兵种级装配入口、没有可视化验证记录 |
| 7. 实机 | 🟡 | 无硬件 |
| 8. 可发布 | 🚫 | 兵种整体未批准（`heavy.yaml` 自述"预留"） |

**重装确实缺什么（明确清单）**：
1. 缺**装配入口**：`diesel_robots` 无 package/launch；工厂里唯一的重装相关产物是 `diesel_localization_bringup` 的参数文件。
2. 缺**兵种参数集**：`heavy.yaml` 只覆盖 `diesel_map_server` / `diesel_localization` 两组节点；导航（`diesel_navigation/config/{shared,rmul_2027}.yaml` 无 well-defined 的兵种维度）、决策（只有 `share/diesel_decision/config/decision.yaml`）都没有 heavy 变体。
3. 缺**批准记录**：无任何 `docs/` 或 `decision.md` 记载重装的整机验收组合。

### 2.4 仿真（Simulation，跨兵种 —— 哨兵参数）

独立 colcon 工作区 `work/ws_sim/`（`diesel_simulation` `d5f2145`，5 包，**无自有 `.repos`**，整链依赖来自工作区外）。

| 阶段 | 状态 | 证据 |
|---|---|---|
| 1. 依赖可获取 | ✅(上游 pin) | 上游依赖由 `.repos` 提供；仿真仓本身不含 pin 清单 |
| 2. 独立构建（裸工作区） | ✅ 5/5 | `rc=0`，6.69 s → `logs/D_build_sim_standalone.log` |
| 3. 首次整链启动 | ❌ | `[ign gazebo-1] [Err] [SystemLoader.cc:94] Failed to load system plugin [LivoxMid360System] : couldn't find shared library.`；`accept.py livox` → `livox frames=0 verdict=FAIL`；`accept.py ready` 抛 `RCLError: failed to shutdown: rcl_shutdown already called`（崩溃而非给出 verdict）→ `logs/D_launch_navsim.log`、`logs/D_accept.log` |
| 3'. 修复后整链启动 | ✅ | 见下「场景 D 修复」 |
| 4. 验收脚本 | ✅ | `accept.py livox` → `verdict=PASS`（`achieved_hz=9.94`、`novelty=0.967`、`a1_nonrepeat/a2_offset/a3_rate/a4_msg` 全 PASS）；`accept.py ready` → `ready=PASS ... bt_navigator=active controller_server=active last_state=OK` → `logs/D_launch_navsim_fixed.log` |
| 5. 反例 | ❌ **定位不发 TF** | 全程 `tf2_echo map odom` → `Invalid frame ID "map" ... frame does not exist`；`/aft_mapped_to_init`、`/odometry` **零发布者**；有 `/odometry` 话题存在但无数据 → `logs/D_probe_final.log`、`logs/D_topiclist.log` |
| 6. 实机 | 🟡 | — |

**场景 D 首阻塞与最小修复**

- 首阻塞：`work/ws_sim/install/diesel_sim_livox/lib/libLivoxMid360System.so` **不存在**。
- 根因：`src/diesel_sim_livox/CMakeLists.txt` 用 `foreach(_pkg livox_ros_driver2 ignition-gazebo6 ...) if(NOT ${_pkg}_FOUND) set(_livox_deps_found FALSE); message(STATUS "未找到 ${_pkg}，跳过 diesel_sim_livox 的 gz 插件")`。我首次构建 `ws_sim` 时未 source 含 `livox_ros_driver2` 的 overlay → `livox_ros_driver2_DIR-NOTFOUND` → 插件被跳过，**但包仍 `Finished`、退出码 0**。`message(STATUS)` 被 colcon 吞掉，**构建"成功"与插件缺失无法从构建输出区分**。根因定位依据：`build/diesel_sim_livox/CMakeCache.txt` 中 `livox_ros_driver2_DIR:PATH=livox_ros_driver2_DIR-NOTFOUND`，其余 5 个 `_FOUND`。
- 修复（**仅实验目录**）：`source ws_sentry/install/setup.bash` 后 `rm -rf build/diesel_sim_livox install/diesel_sim_livox` 再 `colcon build --packages-select diesel_sim_livox` → 30.1 s，产出 `libLivoxMid360System.so` → `logs/D_build_sim_livox_fixed2.log`。

**RTF（实时因子，估算）**：`/clock` **421 Hz**。gz Fortress 默认步长 1 ms → RTF ≈ 421/1000 ≈ **0.42**。`/livox/lidar` 实测 8.17–8.54 Hz（目标 10 Hz），与 RTF 一致。→ headless 软件渲染下仿真实时性只有 ~0.4x，**A2/A3 类按 wall-clock 计时的验收会系统性偏慢**。

### 2.5 三兵种共用：实测到的跨模块断点

| 断点 | 严重度 | 证据 |
|---|---|---|
| `.repos` pin 的 `diesel_decision` `490fde0` 无源码 → **CI 全绿的 44 包里没有决策节点** | 高 | `colcon list` 44 包清单 `logs/A1_pkglist_src.txt`；`ros2 launch diesel_decision` → `Package 'diesel_decision' not found` |
| dev `63f3560` 的 `diesel_decision_node` 需 `-DDIESEL_BUILD_ROS=ON`，默认 OFF → launch 指向不存在的可执行 | 高 | `install/diesel_decision/lib/` 仅 `libdiesel_decision_core.a`；`logs/A2_decision_overlay_build.log` |
| 开 `DIESEL_BUILD_ROS=ON` 后强制 `DIESEL_BUILD_SKILLS=ON` → 需 `behaviortree_cpp`（v4），宿主只有 `behaviortree_cpp_v3 3.8.7` | 高 | `logs/A2_decision_overlay_build_ros_on.log` |
| `diesel_localization` 在**无地图**时仍 50 Hz 发恒等位姿 `/localization/state` | **高（安全）** | `logs/A2_localization_sentry.log`；源码 `localization_node.cpp:790-798` 只挡 TF，不挡 state |
| `observability_ratio_threshold_ > 0.0` 同时门控"可观测性分析"与"`unobservable_count` 赋值"；sentry/infantry/heavy 三个 yaml 都是 `0.0` → `max_unobservable_dofs` **恒无效** | 高 | 仿真中 28 次 `配准退化: 3/6 个方向不可观`，但 `sample.unobservable_count = observability_enabled ? ... : 0` → 恒 0 → `health.cpp:182 observable_ok` 恒真 → state 恒 `OK`；`logs/D_launch_navsim_fixed.log` |
| `diesel_robots` `3311fe5` 零装配入口 | 高 | `ls` 仅 11 个 md 文件，无 package.xml |
| `diesel_navigation` `66c2e5a` 无 launch、`diesel_platform` 无 ROS 节点 | 中 | `find` / `grep rclcpp::init` 均空 |

---

## 3. 场景 A 详细构建记录

### 3.1 依赖导入（仿 `.github/ci/import_repos.sh` 语义）

`work/ws_sentry/` 由 `dev_head/diesel_ws` `6f6f884` 的 `git ls-files` 导出（`.repos`/`scripts`/`third_party`），并叠加 `cand_pr8` `c48309b` 的 `.github/ci/{import_repos.sh,build.sh}`（dev 无集成 CI）。来源记于 `ws_sentry/.github/ci/ORIGIN.txt`。

```
bash .github/ci/import_repos.sh      # exit 0
```
- 19/19 pin 逐一 `git checkout` 后断言 `HEAD == pin`：全部 OK
- **私有仓 `third_party/mvs_sdk` 拉到 `b55df46`**（用 `git credential fill` 取的 gh token）
- `pb2025_sentry_nav` 7 个 submodule 全检出（point_lio `e85e795`、livox_ros_driver2 `524e14a` 等）
- `src/ 下 package.xml 数：45`（其中 44 个被 colcon 识别）
- 缺失项：无

### 3.2 全量构建（不 skip frontend）

```
cd work/ws_sentry
DIESEL_LIVOX_SDK2_PREFIX=work/prefix/livox-sdk2
DIESEL_MVS_PREFIX=work/prefix/mvs-sdk
bash scripts/build_livox_sdk2.sh
bash scripts/install_mvs_sdk.sh --prefix "$DIESEL_MVS_PREFIX"
# small_gicp 现场装到 third_party_install/
colcon build --base-paths src --symlink-install \
  --build-base build --install-base install \
  --cmake-args -DCMAKE_BUILD_TYPE=Release \
    -DDIESEL_BUILD_DRIVER_LIVOX=ON -DDIESEL_BUILD_DRIVER_HIKVISION=ON \
    -DDIESEL_LIVOX_SDK_PROVIDER=PREBUILT -DLIVOX_SDK2_ROOT=$DIESEL_LIVOX_SDK2_PREFIX \
    -DONNXRUNTIME_DIR=/home/ryanz/Projects/.dsh-tmp/onnxruntime \
    -DCMAKE_PREFIX_PATH="third_party_install;$DIESEL_LIVOX_SDK2_PREFIX;$DIESEL_MVS_PREFIX" \
    -DFETCHCONTENT_SOURCE_DIR_SMALL_GICP=third_party/small_gicp \
    -DFETCHCONTENT_FULLY_DISCONNECTED=ON -DCMAKE_DISABLE_FIND_PACKAGE_small_gicp=ON
```

| 项 | 值 |
|---|---|
| 目标包数 | 44 |
| 实际完成 | **44**（`Finished <<<` 44 次） |
| 失败 | 0 |
| 耗时 | **253 s** |
| 跳过 | **无**（0 个 `--packages-skip`） |
| 日志 | `logs/A1_build_all.log` |
| 与 CI 差异 | CI 用 `--packages-skip diesel_vision_frontend`（43 包）；本次 **44/44**，frontend 用真 ONNX 构建并通过 |

**说明**：第一次尝试失败于把 `--log-base` 当作 `colcon build` 的子命令参数（`colcon: error: unrecognized arguments: --log-base ...`），已移除后重跑。

### 3.3 构建产物验证

```
readelf -d install/diesel_vision_frontend/lib/libdiesel_vision_frontend.so | grep -E "NEEDED|RUNPATH"
#   NEEDED libonnxruntime.so.1
#   RUNPATH [/home/ryanz/Projects/.dsh-tmp/onnxruntime/lib]
nm -C install/diesel_platform_driver_livox/lib/libdiesel_platform_driver_livox.a | grep -ci livox   # 301
```

---

## 4. 场景 A2 装配启动记录

### 4.1 地图 fixture（**实验假设，非仓库产物**）

仓库**不含**地图资产（`.repos` 无地图仓，`diesel_localization` 不带 `map.pcd`）。为让 `map_server`/`localization` 真正进入配准，我在
`work/exp_maps/sentry_fake/` 生成了最小合成地图：`manifest.yaml` + `map.pcd`（3600 点）+ `map.pgm`（240×160）+ 双 sha256，
字段完全按 `diesel_localization_core/src/manifest.cpp:168+` 的解析要求。副本存于 `fixtures/sentry_fake/`。
**任何依赖该 fixture 的"通过"都不等于真实地图可用。**

### 4.2 定位 bringup（有地图）

```
ROS_DOMAIN_ID=72 GZ_PARTITION=auditA1 \
ros2 launch diesel_localization_bringup localization.launch.py \
  config_name:=sentry.yaml map_manifest:=work/exp_maps/sentry_fake/manifest.yaml
```
- `ros2 node list` → `/diesel_localization`、`/diesel_map_server`、`/transform_listener_impl_*`
- `ros2 topic hz /localization/state` → **50.008 Hz**
- `[INFO] 先验地图已加载: version=1.0 pcd=2097 grid=240x160`
- `ros2 topic hz /tf` → **无输出**（无 rodometry → `INITIALIZING`，闸门生效）
- 日志：`logs/A2_localization_sentry_mapfixture.log`

### 4.3 定位 bringup（无地图 —— 反例）

```
ros2 launch diesel_localization_bringup localization.launch.py config_name:=sentry.yaml
```
- 两节点都打 `[ERROR] map_manifest 未设置 ...`
- **`/localization/state` 仍以 49.993 Hz 发布，位姿 `position x/y/z=0, orientation w=1`（恒等位姿）**
- 日志：`logs/A2_localization_sentry.log`
- 源码位置：`src/diesel_localization/src/diesel_localization_ros/src/localization_node.cpp:790-798` 只对 TF 做状态闸门，state 话题无闸门

### 4.4 决策节点（两个基线都失败）

| 基线 | 命令 | 结果 |
|---|---|---|
| `.repos` `490fde0` | `ros2 launch diesel_decision decision.launch.py` | `Package 'diesel_decision' not found`（无 package.xml） |
| dev `63f3560` 默认 | `colcon build --base-paths src/diesel_decision` | `Finished`，但 `install/diesel_decision/lib/` **无 `diesel_decision_node`** |
| dev `63f3560` + `-DDIESEL_BUILD_ROS=ON` | 同上加该参数 | `CMake Error at CMakeLists.txt:86 (find_package): Could not find a package configuration file provided by "behaviortree_cpp"` → `Failed <<< diesel_decision [3.63s, exited with code 1]` |

`CMakeLists.txt` 关键行：
```
4:option(DIESEL_BUILD_SKILLS "Build BehaviorTree.CPP skill execution layer" OFF)
5:option(DIESEL_BUILD_ROS "Build prototype ROS runtime and local messages" OFF)
7:if(DIESEL_BUILD_ROS)
8:    set(DIESEL_BUILD_SKILLS ON)
```
宿主 `/opt/ros/humble/include` 只有 `behaviortree_cpp_v3`。

### 4.5 导航 / 平台

- `diesel_navigation` `66c2e5a`：构建 ✅；`find` 结果只有 `config/*.yaml`、`maps/`，**无 launch**。
- `diesel_platform` `403f408` / dev `6813659`：`grep -rln "rclcpp::Node\|rclcpp::init" src/diesel_platform/src` **命中 0**；install 中唯一可执行文件是 `libexec/diesel_platform_core/diesel-net-helper`。**没有可 launch 的 ROS 节点**。
- 日志：`logs/A2_platform_driver_node_check.log`

---

## 5. 场景 B / C 包裁剪行为实测

| 命令模式 | 实测结果（`ws_sentry` 44 包） |
|---|---|
| `colcon list --packages-select diesel_localization_bringup` | 1 包（只有它自己，**依赖不自动带上**） |
| `colcon list --packages-up-to diesel_localization_bringup` | **4 包**：`bringup core map ros`（注意：**`relocalization` 不在闭包里**） |
| `colcon list --packages-above diesel_localization_bringup` | 1 包（无人依赖它） |
| `colcon list --packages-up-to diesel_navigation` | 1 包（`package.xml` 只声明 rclcpp/geometry_msgs/nav_msgs，**没有包间依赖**） |
| `colcon list --packages-up-to diesel_vision_backend` | 2 包：`diesel_platform_core` + `diesel_vision_backend` |
| `colcon list --packages-up-to diesel_simulation_bringup` | **空**（simulation 包不在该工作区） |

结论：`--packages-select` 会**静默产出不可运行的 install**（缺 `core/map/ros`）；`--packages-up-to` 才是装配正确性下限。`diesel_navigation` 的 `package.xml` 注释自承「接上游（diesel_interfaces / diesel_platform / diesel_localization）时在这里补 `<depend>`，否则 rosdep 拿不到依赖声明（审计 TS-6）」—— **实际依赖未被声明**，`up-to` 因此检测不到。

**overlay 独立性**：`ws_infantry` 干净工作区仅 3 仓 8 包，`colcon build` 8/8 通过 → 这些包**不靠** `ws_sentry` overlay 提供隐式构建依赖。运行时才需要地图 fixture 与（若有）里程计输入。

---

## 6. 场景 D 详细记录

### 6.1 独立构建
```
cd work/ws_sim        # src/diesel_simulation = d5f2145
colcon build --base-paths src --symlink-install \
  --cmake-args -DCMAKE_BUILD_TYPE=Release
# Summary: 5 packages finished, rc=0, 6.69s
```
`diesel_simulation` **自带 `.repos`？没有**（`ls` 无此文件；README 技术栈表列依赖，靠外层工作区提供）。

### 6.2 整链启动（修复插件后）
```
source /opt/ros/humble/setup.bash
source work/ws_sentry/install/setup.bash          # 上游 44 包
source work/ws_sim/install/setup.bash             # 仿真 5 包
source → ld: /home/ryanz/Projects/.dsh-tmp/onnxruntime/lib
ROS_DOMAIN_ID=77 GZ_PARTITION=auditD2 \
setsid timeout -s INT 95 ros2 launch diesel_simulation_bringup navigation_sim.launch.py headless:=true
```

节点：`ign gazebo`、`pointlio_mapping`、`python3 ros_gz_bridge`、`diesel_localization`、`diesel_map_server`、`robot_state_publisher`、`loam_interface`、`sensor_scan_generation`、`map_server`(nav2)、`lifecycle_manager_map`、`tf_relay`、`bt_navigator`、`controller_server`、`planner_server`、`behavior_server`、`smoother_server`、`waypoint_follower`、`velocity_smoother`+`local_costmap`+`global_costmap`，全部 `active`。

| 指标 | 实测 |
|---|---|
| `/clock` | 421 Hz（RTF ≈ 0.42，步长 1 ms 推算） |
| `/livox/lidar` | 8.17–8.54 Hz（目标 10 Hz） |
| `/localization/state` | 49.99 Hz |
| `/map` | `0.025 m/cell`，512×352，51396 点 |
| `accept.py ready` | `ready=PASS ... last_state=OK state_reason="warmup complete" bridge_missing=none` |
| `accept.py livox` | `verdict=PASS`（`achieved_hz=9.94 dirs_per_frame=20000 novelty=0.967 offset_max_ms=61.50`） |
| `tf2_echo map odom` | ❌ `Invalid frame ID "map" ... frame does not exist` |
| `/aft_mapped_to_init` | 话题存在，**无发布者**（point_lio 完成 IMU 初始化 100% 后不再发） |
| `/odometry` | 话题存在，**无数据** |

---

## 7. 单元测试

```
colcon test --base-paths src --build-base build --install-base install
# Summary: 44 packages finished [1min 6s]
#   8 packages had test failures: diesel_vision_backend livox_ros_driver2
#     pointcloud_to_laserscan rmoss_gz_base rmoss_gz_bridge rmoss_gz_resources
#     terrain_analysis terrain_analysis_ext
colcon test-result --verbose
# Summary: 2432 tests, 1 error, 644 failures, 226 skipped
```

**区分「测试缺失」与「测试失败」**：

| 类别 | 包 | 说明 |
|---|---|---|
| 无任何测试（测试缺失） | `diesel_localization_*`、`diesel_navigation`、`diesel_vision_frontend`、`diesel_decision` 等 | `ctest -N` 为空；2432 项里几乎没有它们的贡献 |
| 自研仓真实功能失败 | **`diesel_vision_backend`** | 2 个 gtest：`AimToUsbBytesAfterHandshake`（`test_control_frame_adapter.cpp:171`，实际 `HostLinkState` = 4-byte `<02-00 00-00>`，期望 `Active=<03>`）、`CppUsbHandshakeObserveStartExpireRecoverStopWithoutFire`（`test_native_control_loop.cpp:94`，`ready` Actual false / Expected true） |
| 上游 lint 失败 | `livox_ros_driver2`、`pointcloud_to_laserscan`、`rmoss_gz_*`、`terrain_analysis*` | uncrustify / cpplint / flake8 / copyright / lint_cmake / xmllint；例如 `livox_ros_driver2` 的 cpplint 501 项中 500 失败、uncrustify 因 rapidjson 头文件报错 |

**注意**：`colcon test` 进程退出码为 `0`，失败的 644 项不会让 CI 步骤变红 —— 这也是 `integration.yml` 至今没敢启用 `colcon test` 的直接原因之一。

---

## 8. 工具链记录

见 `logs/toolchain.txt`：

```
gcc (Ubuntu 11.4.0-1ubuntu1~22.04.3) 11.4.0
cmake version 3.22.1
Python 3.10.12
Ubuntu 22.04.5 LTS / kernel 6.8.0-149-generic / nproc 24
dpkg -l | grep -c ros-humble  →  343
ros-humble-nav2-bringup 1.1.20-1jammy
ros-humble-ros-gz 0.244.27-1jammy
ros-humble-behaviortree-cpp-v3 3.8.7-1jammy     ← 只有 v3，无 v4
libignition-gazebo6 6.18.0-1~jammy               ← Fortress
colcon-core 等：version-check 全部 up-to-date（colcon-cd 0.2.1 本地版本较新）
```

---

## 9. 路径索引

| 用途 | 路径 |
|---|---|
| 场景 A 工作区（44 包，全构建） | `work/ws_sentry/{src,build,install,third_party_install}` |
| 场景 A 前缀 | `work/prefix/{livox-sdk2,mvs-sdk}`、`work/build_ext/livox-sdk2` |
| 场景 A 决策叠加实验 | `work/overlay_a2_devhead/` |
| 场景 B/C 干净工作区 | `work/ws_infantry/` |
| 场景 D 仿真工作区 | `work/ws_sim/` |
| 地图 fixture（实验） | `work/exp_maps/sentry_fake/` → 副本 `evidence/build/fixtures/sentry_fake/` |
| 构建脚本 | `evidence/build/repro.sh`，分场景可单独执行 |
| 原始日志 | `evidence/build/logs/`（24 个文件，420 KB） |