# 实现差距表（计划项 → 实现状态 → 证据 → 判定）

审计对象：ZQU-Foray「Diesel」上位机系统 · 只读基线 `audit-20261208/work/dev_head/`（各仓 dev 头）与 `gh` 远端。
编制时间：2026-12-08。所有行号均指该 SHA 下的文件行号。

## 0. 基线与判定口径

| 仓 | dev 头 SHA | 分层（.diesel-layer） | 包/构建件 | CI 作业 |
|---|---|---|---|---|
| diesel_interfaces | `9235f493` | X2，depends `[]` | **无 package.xml、无 CMakeLists**（决策否决，见 decision.md:78-79） | ci.yml（单文件） |
| diesel_platform | `6813659` | L1，`[X2]` | 3 个 src/* 包 | ci.yml（8 作业） |
| diesel_localization | `ec3da24` | L3，`[X2, L1, L2]` | 5 包 | ci.yml（11 作业） |
| diesel_vision_frontend | `ac11181` | L3，`[X2, L1, L2, L3]` | 1 包（根） | ci.yml |
| diesel_vision_backend | `b97bed6` | L4，`[X2, L1, L2, L3, L4]` | 1 包（根） | ci.yml |
| diesel_navigation | `66c2e5a` | L4，`[X2, L1, L2, L3]` | 1 包（根） | ci.yml（**无 layer-gate**） |
| diesel_decision | `63f3560` | L5，`[X2, L1, L2, L3, L4, L5, X5]` | 1 包 | ci.yml + skills.yml + ros-runtime.yml |
| diesel_robots | `3311fe5` | R（`.diesel-layer:9-10` 存在），`[X2..L5]` | **无** | ci.yml（内容待查，树内确有此文件） |
| diesel_simulation | `d5f2145` | META，`[]` | 5 包 | ci.yml（7 作业） |
| diesel_ws | `6f6f884` | META，`[]` | 无（元仓） | ci.yml（**build-ros2 恒跳过**） |
| foray_mcu（远端 dev） | `1ab53a9` | `.foray-layer` layer: MCU | 多 profile | ci.yml（8 作业） |
| foray_mcu_controller（远端 dev / main） | `c370447` / `a2cfd16` | README 自称「L2」 | 无 CMake | **无 CI** |

判定词固定六类：**已实现且有验证证据** / **已实现但未验证** / **部分实现** / **仅文档/未实现** / **文档滞后（实现超前于文档）** / **已废弃/被替代（指明替代物）**。

统计口径说明：`已实现且有验证证据` 要求「自动化测试（有可见的测试文件/用例）或 CI 作业真跑过」之一；实机/台架类证据单列为「已实现但未验证」或「部分实现」，不因文档写了数字而升级。各仓 plan.md 的 `[x]` 勾选数为：decision 149 / simulation 69 / localization 27 / platform 33 / vision_backend 36 / vision_frontend 30 / navigation 19 / interfaces 16 / ws 16 / robots 8；`[ ]` 共 149（另 localization 有 5 个 `[~]`）。

---

## 1. diesel_interfaces（`9235f493`，X2）

| # | 计划项（出处） | 实现状态 | 证据（文件:行） | 判定 |
|---|---|---|---|---|
| I-1 | 视觉前后端契约冻结 v1.0.0、CI gen-check（plan.md:19-23） | 已冻结 | `protocol/vision.yaml#L18-20`（`version: "1.0.0"` / `status: frozen`）；`.github/workflows/ci.yml#L192,L213,L217`（重生成 + `git diff --exit-code -- generated/`） | 已实现且有验证证据 |
| I-2 | 五条视觉消息（Observation/ObservationArray/TrackedTarget/WorldSnapshot/GimbalCommand） | 已生成 | `generated/msg/*.msg` 5 个；`protocol/vision.yaml#L48,L103,L145,L159` | 已实现且有验证证据 |
| I-3 | 生成物 C++ 编译 + 静态断言（plan.md:19-23「CI gen-check 校验生成物一致」） | 实为 g++ 编译两个测试 | `ci.yml#L231-237`（`g++ -std=c++17 -Wall -Wextra -Werror -I generated`）；`tests/lower_link_test.cpp`、`tests/vision_test.cpp` | 已实现且有验证证据 |
| I-4 | README 快速开始「rosdep + colcon build」（README.md:15-28） | 无 package.xml / CMakeLists，colcon 找不到包 | `find . -name package.xml` 为空；`decision.md#L78-79`（「本批同时建 ROS 2 package」Decision=Rejected） | **部分实现**（命令不可执行） |
| I-5 | README「本仓处于初始化状态，尚无源码」（README.md:13） | 仓内已有 2 生成器 + 5 msg + 4 测试 | `scripts/gen_lower_link.py`、`scripts/gen_vision.py`、`tests/` 4 文件 | **文档滞后** |
| I-6 | 冻结 WorldSnapshot A–F（plan.md:24） | 未见 A–F 定义 | `grep -rn "ActionMask" diesel_interfaces` **0 命中**；`protocol/vision.yaml#L145-157` 的 WorldSnapshot 只有 stamp/frame_id/tracks | **仅文档/未实现** |
| I-7 | 冻结 ActionMask/Decision 消息（plan.md:25） | 不存在 | `grep -rn "ActionMask" .` 0 命中（仅 plan.md:25 / README.md:44 / decision.md:128 文字提及） | **仅文档/未实现** |
| I-8 | 迁入裁判系统消息 V1.7.0（7 个）（plan.md:27） | 不存在 | `grep -rn "Referee" .` 0 命中；`V1.7.0` 仅 plan.md:27、README.md:47 | **仅文档/未实现** |
| I-9 | 机间态势协议（plan.md:26） | 不存在 | `grep -rni "peer\|机间" protocol/` 无消息定义 | **仅文档/未实现** |
| I-10 | lower_link 与 robolink 两份候选稿并行（README.md:43） | 两稿并存、均未冻结 | `protocol/lower_link.md`(45 行) 与 `protocol/robolink.md`(357 行)；`robolink.md#L136`「底盘/射击/电源/裁判系统待定」 | **部分实现** |
| I-11 | 周期调度/超时阈值/frame_id/MCU 绝对时间源（plan.md:9-18） | 全为 `[ ]` | plan.md:9-18 未勾；无对应代码 | **仅文档/未实现** |
| I-12 | 结社断言「每新增模块带独立可执行测试」（plan.md:57-59） | 未勾 | plan.md:57-59 三条 Acceptance 全 `[ ]` | **部分实现** |
| I-13 | README 声称三份优先契约中承载两份（README.md:39） | 仅 vision 一份 frozen | `vision.yaml` frozen；`lower_link.md`/`robolink.md` 无 status 字段声明 | **部分实现** |

## 2. diesel_platform（`6813659`，L1）

| # | 计划项（出处） | 实现状态 | 证据 | 判定 |
|---|---|---|---|---|
| P-1 | 时间/时钟抽象（3 时钟域）（plan.md:29-34；README.md:113-119） | 已实现 | `src/diesel_platform_core/include/diesel/platform/time/timestamp.hpp#L13-15`（`kSystemWall`/`kSteady`/`kSimulated`）、`time/clock.hpp#L17-19`；`test/time/clock_test.cpp` | 已实现且有验证证据（308 条 ctest） |
| P-2 | 参数系统 + config_binder（plan.md:36-45、91-99） | 已实现 | `param/`、`config_binder` 头文件在 README.md:101-111 表内 | 已实现且有验证证据 |
| P-3 | RoboLink v0.2 零槽保活 / 多槽 / 八类载荷（plan.md:8-17） | 已实现 | `README.md#L132-153`；`test/link/robolink_golden_vector_test.cpp`；`test/link/data/golden_v0_2.txt` | 已实现且有验证证据（黄金字节，离线） |
| P-4 | RoboLink 与 MCU 逐字节对账 + 实机联调（plan.md:19-21、Acceptance:376-394 两行未勾） | 未做 | plan.md:382、389 未勾；`README.md#L17-20`「未与 MCU 固件联调」 | **已实现但未验证** |
| P-5 | 发送调度频率/延迟验证（plan.md:18） | 未做 | plan.md:18 `[ ]`；无对应测试名 | **仅文档/未实现** |
| P-6 | 急停硬路径（plan.md:25） | 无实现痕迹 | `grep -rni "estop\|e_stop\|急停" diesel_platform/src` → 仅命中 `handle_stop_signal`（SIGINT/SIGTERM 信号处理，`apps/camera_dump.cpp#L103,L116-117`、`apps/livox_dump.cpp#L44`）与测试名 `CloseStopsStreamingFirst`，**无急停硬路径实现**；README.md:119 仅称 kSteady「将用于」急停/看门狗 | **仅文档/未实现** |
| P-7 | Hikvision 驱动（plan.md:122-152 标注 2026-10-24 完成） | 已实现 | `src/diesel_platform_driver_hikvision/`；107 条 ctest；README 无独立节 | 已实现且有验证证据（mock 81 条 + 实机取流，后者无留档链接） |
| P-8 | Livox 驱动真 SDK + 实机点云/IMU（plan.md:154-182，Acceptance 已勾） | 已实现 | `src/diesel_platform_driver_livox/`；CI `build-cmake-livox-sdk` 真编 SDK2（`ci.yml` 中 `LIVOX_SDK2_COMMIT f5d9375…`） | 已实现且有验证证据（CI 编+ldd 断言；实机读数留档在 plan.md:355-365） |
| P-9 | 双回波 0x11（plan.md 未完成项） | 未做 | plan.md M10 段未完成列 | **仅文档/未实现** |
| P-10 | 雷达网络自举 HIL（Acceptance 未勾；plan.md:184-202） | 部分 | `apps/diesel_net_helper.cpp` + polkit 规则；Acceptance「实机 HIL」未勾 | **部分实现** |
| P-11 | 本仓能独立 colcon build（Acceptance） | CI 只做 CMake Releases 构建 | `ci.yml` build-cmake 段三包 Release + ctest + install；**无 colcon 作业步骤**；plan.md:392-393 未勾 | **部分实现** |
| P-12 | CI 绿灯（Acceptance） | 未勾 | plan.md:394 `[ ]` | **已实现但未验证** |
| P-13 | L2 执行器 / 串口 / CAN（README.md:157-167） | 未开始 | README.md:163-167 明写「未开始」；src 内无对应目录 | **仅文档/未实现** |
| P-14 | ConfigTool 可执行文件（plan.md:66-77） | 待 HAL schema | plan.md 括注「可执行文件待 HAL schema 落地」；`apps/` 下无 config_tool | **部分实现** |
| P-15 | USB3 相机协议级自举（README.md:223） | 未实现 | README.md:223「尚未实现」；`src/**` 无 USB3 Vision 控制通道代码 | **仅文档/未实现** |
| P-16 | 参数序列/数组 + `camera-config --check` supported_keys 比对（plan.md:266-267） | 未做 | plan.md:266-267 `[ ]` | **仅文档/未实现** |
| P-17 | 三包 license（plan.md:355-365「均为 TODO」） | 未定 | 三个 `package.xml` 均 `<license>TODO</license>` | **部分实现** |

## 3. diesel_localization（`ec3da24`，L3）

| # | 计划项（出处） | 实现状态 | 证据 | 判定 |
|---|---|---|---|---|
| L-1 | M0 骨架 5 包（plan.md M0，D16） | 已实现 | `src/` 下 5 个包目录；`.diesel-layer` L3 | 已实现且有验证证据 |
| L-2 | M1 里程计+地图管线（build_map/validate_map/manifest） | 已实现 | `diesel_localization_map` 包；README.md:346 上下游 | 已实现且有验证证据 |
| L-3 | M2 GICP 默认后端 + `DIESEL_WITH_PCL=OFF` 回退 ICP（D21） | 已实现 | 包 CMake 开关；ON 146 / OFF 139 条测试两套口径 | 已实现且有验证证据 |
| L-4 | M3 ROS 层（4 个 msg + 节点 + map_server + TF） | 已实现 | `src/diesel_localization_ros/msg/` 4 个 .msg；`CMakeLists.txt#L24-28` `rosidl_generate_interfaces` | 已实现且有验证证据 |
| L-5 | M5b Gazebo 联调 10 s/<0.30 m/<5°（由 simulation 承接） | 见 simulation 仓 S-3/S-4 | 本仓无回执 | **部分实现** |
| L-6 | M5c 实车 bag 回放（plan.md:493-518 Acceptance 未勾） | 未做 | Acceptance 第一行未勾 | **仅文档/未实现** |
| L-7 | ATE ≤5 cm / 航向 ≤2°（Acceptance） | 无实车数据 | plan.md M11 有一条仿真侧 `max_xy_err=0.039 max_yaw=0.154 verdict=PASS`（samples 8336），属 a2 仿真口径非实车 | **已实现但未验证**（仅仿真） |
| L-8 | GICP 5 Hz 且 p99 ≤40 ms | 无数据 | Acceptance 未勾 | **仅文档/未实现** |
| L-9 | 配准失效 ≤200 ms DEGRADED / ≤1 s LOST | 「≤200 ms 公告」无专门用例 | plan.md Acceptance 未勾 | **部分实现** |
| L-10 | 大地图 2D/3D 一致率 ≥95% / 动态物体检出率 ≥90% | 无标注集 | Acceptance 未勾 | **仅文档/未实现** |
| L-11 | 兵种 launch 可分别启动 | **无 launch 级集成测试** | plan.md L36-39「launch 级集成测试仍缺」；`test/` 无 launch 测试 | **部分实现** |
| L-12 | M7b 审计修复 C1/C2/C3 | C1/C2 由 M10 L11、L9/L6 覆盖；C3 缺 | plan.md:36-39 | **部分实现** |
| L-13 | M9 i8 GUI 审查产物 | 未做 | plan.md M9 段 i8 `[ ]` | **仅文档/未实现** |
| L-14 | M10 L1–L18 全部整改 | 已实现（带回执） | plan.md M10 段 20 条，每条「父提交红/本提交绿」数值；ON 145/OFF 138 容器口径 → 宿主 143/136 | 已实现且有验证证据 |
| L-15 | M12 命名迁移 i6 装配层注入（跨仓 robots） | 未验证 | plan.md M12 i6 `[ ]`「尚未验证」 | **部分实现** |
| L-16 | M13 / M14（PR #13 已 MERGED；PR #14 BLOCKED） | 代码已合/待合 | plan.md M13「PR#13 CI 10/10 已 MERGED」；M14「CI 11/11 全绿 run 44278037152 但 `mergeStateStatus=BLOCKED`」 | **已实现但未验证**（M14 i9 未合） |
| L-17 | P2 可选 ONNX 全局重定位（plan.md:420-423） | **骨架** | `PlaceLocalizer::estimate()` 恒返回「ONNX 推理管线尚未实现」；节点对 MODE_PLACE 写死拒绝 | **仅文档/未实现**（骨架存在） |
| L-18 | 已知缺口：外部位姿策略下 `map→odom` TF 打戳恒 0（plan.md:480-491） | 缺陷在案未修 | `src/localization_node.cpp#L788,L803`（`publish_tf()` 用 `last_align_stamp_ns_`），该值只在 `#L593` 赋值；`kExternal` 策略下 `on_align_timer()` 早返回（plan.md:563-565 描述） | **部分实现**（功能存在、语义缺陷） |
| L-19 | `max_odom_lag_sec_` 只增不减（plan.md:452-453） | 缺陷在案未修 | plan.md:480-491 第二条 | **部分实现** |
| L-20 | 许可口径统一（core/map/ros 为 TODO） | 不统一 | 三 `package.xml` `<license>TODO</license>`，bringup/relocalization 为 Proprietary | **部分实现** |

## 4. diesel_vision_frontend（`ac11181`，L3）

| # | 计划项（出处） | 实现状态 | 证据 | 判定 |
|---|---|---|---|---|
| VF-1 | 双 ONNX 模型离线加载 + 同帧推理 + 共享预处理 + 并行 Session（plan.md:21/L23） | 已实现 | `include/.../dual_detector.hpp`、`armor_pipeline.hpp`；`test/` 7 个文件共 732 行、28 条断言 | 已实现且有验证证据（本地 cmake+ctest） |
| VF-2 | 双模型四角 → PnP（plan.md:25） | 已实现 | `src/pnp_solver.cpp`；`test/test_pnp.cpp` | 已实现且有验证证据 |
| VF-3 | 统一类别 -1/0/1/2 + Pose 标签纠正（plan.md:29-31） | 已实现 | `include/.../target_class.hpp`；`test/test_pattern_match.cpp`、`test_sp_lightbar_geometry.cpp` | 已实现且有验证证据 |
| VF-4 | 单模型 Detector **移除**（plan.md:3、README.md:19） | **未移除** | `include/diesel_vision_frontend/detector.hpp#L1-20` **仍存在**（统一接口抽象基类）；plan.md I3 段声称「删 detector.hpp/.cpp/test_detector.cpp」，实际只删了 `.cpp` 与测试，头文件保留 | **部分实现**（文档超前于实现） |
| VF-5 | 独立海康 MVS 只读调试入口（plan.md:17） | 已实现 | `tools/camera_debug.cpp` | 已实现但未验证（需相机） |
| VF-6 | 现场核对角点/距离、采漏检样本（plan.md:7） | 未做 | plan.md:7 `[ ]` | **仅文档/未实现** |
| VF-7 | 现场红蓝同帧核对颜色契约（plan.md:13） | 未做 | plan.md:13 `[ ]` | **仅文档/未实现** |
| VF-8 | 关键点标注顺序 / 置信度门限 / HSV 仲裁 / 模拟器画面验收（plan.md:15） | 未做 | plan.md:15 `[ ]` | **仅文档/未实现** |
| VF-9 | 多源态势融合 + 生成 WorldSnapshot（plan.md:9/L11/L22） | **归后端**，前端产出 Observation | `grep -rln "world_snapshot\|WorldSnapshot" diesel_vision_frontend/{src,include,test}` → **0 命中**；后端 `include/diesel_vision_backend/{fusion,world_snapshot}.hpp` 存在 | **已废弃/被替代**（替代物：diesel_vision_backend 融合层） |
| VF-10 | WorldSnapshot 生成（plan.md:22「纯函数、零 ROS 依赖」） | 同上 | 本仓无 world_snapshot 源文件（同上 grep 为空） | **已废弃/被替代**（同 VF-9） |
| VF-11 | README 接口表把 WorldSnapshot 列为本仓产出（README.md:89-96） | 与 README.md:7 自相矛盾 | README.md:7「WorldSnapshot 生成归 diesel_vision_backend」 vs README.md:89-96 表 | **文档滞后** |
| VF-12 | 独立 colcon build（Acceptance） | 未勾 | Acceptance `[ ]` | **部分实现**（本地 cmake 可构建，列了 `[x]` 本地构建） |
| VF-13 | CI 绿灯（Acceptance） | 未勾 | Acceptance `[ ]`；ci.yml build-ros2 会 `curl` 下载 onnxruntime 1.20.1 | **已实现但未验证**（本地 CMake） |
| VF-14 | 每新增模块带独立可执行测试（Acceptance） | 未勾 | Acceptance `[ ]`（虽有 7 个测试文件，但计划未认账） | **部分实现** |

## 5. diesel_vision_backend（`b97bed6`，L4）

| # | 计划项（出处） | 实现状态 | 证据 | 判定 |
|---|---|---|---|---|
| VB-1 | EKF 11 维 + Tracker 四板关联（plan.md:1-15，2026-10-03） | 已实现 | `include/.../tracker.hpp`、`src/tracker.cpp`；`test/tracker_test.cpp` 18 条 | 已实现且有验证证据 |
| VB-2 | 类别对齐 -1/0/1/2 + 旋转靶回归 + 快转初值（plan.md:1-15） | 已实现 | `test/world_aim_solver_test.cpp`、`sp_association_test.cpp` | 已实现且有验证证据 |
| VB-3 | I7 融合层 + WorldSnapshot（plan.md:17 附近；README.md:78-92） | 已实现 | `include/.../fusion.hpp`、`world_snapshot.hpp`；`test/fusion_test.cpp` 8 条、`world_snapshot_test.cpp` 4 条 | 已实现且有验证证据（纯函数无 ROS） |
| VB-4 | 弹道解算 + 云台伺服硬实时环（plan.md:7） | **直瞄已落地、伺服环待做、弹道不做** | plan.md:7 原文「弹道暂不做 直瞄已落地 伺服环待做」；`native_control_loop.hpp` 存在但默认只观察（README.md:42-60） | **部分实现** |
| VB-5 | 友军过滤进候选集之前（plan.md:5） | 核心函数 + 7 条测试已落地，**待接入链路** | plan.md:5 原文；`test/world_aim_solver_test.cpp` | **部分实现** |
| VB-6 | 接前端逐帧 Observation 注入（plan.md:3） | 未做 | plan.md:3 `[ ]` | **仅文档/未实现** |
| VB-7 | 时间对齐 / 图像-IMU 对时（plan.md:23；README.md:62） | 未实现 | README.md:62「时间对齐尚未实现，真实控制仍禁用」 | **仅文档/未实现** |
| VB-8 | 实机 MVS 枚举 + 实机运动复测（plan.md:33） | 失败 | plan.md:33「当前 MVS 枚举不到海康相机」 | **部分实现**（代码在、实机不通） |
| VB-9 | 整车底盘平移接云台世界原点/里程计（plan.md:35） | 未做 | plan.md:35「固定原点仅适合台架」 | **仅文档/未实现** |
| VB-10 | 曝光绝对时刻标定（plan.md:39） | 两次采集作废 | plan.md:39；`--exposure-offset-ms` 默认 0 | **已实现但未验证** |
| VB-11 | 独立 colcon build（Acceptance） | 已勾 | Acceptance `[x]`「本地：1 package finished」 | 已实现且有验证证据（仅本地） |
| VB-12 | CI 绿灯（Acceptance） | 未勾 | Acceptance `[ ]`「待 PR 触发」 | **已实现但未验证** |
| VB-13 | 13 条 gtest 全绿（Acceptance） | 已勾 | `CMakeLists.txt` 13 个 `ament_add_gtest`；tree.md 与之一致 | 已实现且有验证证据 |
| VB-14 | 裁判系统「无位置，仅血量/状态」（README.md:94-101 目标源表） | 仓内无 Referee 消息 | `grep -rn "Referee\|裁判" src include` 0 命中 | **仅文档/未实现** |
| VB-15 | tree.md 声明「无 config/ 目录」（自述待补） | 确实无 config/ | `ls diesel_vision_backend` 无 config | 文档与实现一致（**文档滞后**于设计意图，非缺陷） |

## 6. diesel_navigation（`66c2e5a`，L4）

| # | 计划项（出处） | 实现状态 | 证据 | 判定 |
|---|---|---|---|---|
| N-1 | M1a 接口 / M1b GridMap / M2 代价图 / M3 A* / M4 纯追踪（plan.md M0–M4） | 已实现 | `src/` 7 个 cpp；`test/` 6 个测试（grid_map/costmap/astar_planner/pursuit_controller/nav_engine/regions） | 已实现且有验证证据 |
| N-2 | M4.5 NavEngine + 两级膨胀 + 105+94 压测全到达（plan.md M4.5） | 已实现 | `src/nav_engine.cpp`；`apps/nav_fuzz.cpp`、`nav_demo.cpp`、`nav_trace.cpp`、`nav_plot.cpp` | 已实现且有验证证据（离线） |
| N-3 | ROS 2 适配层 nav_node（plan.md 2026-11-10；README.md:149-186） | 已实现 | `ros/nav_node.cpp`（**顶层 `ros/`**，不在 `src/` 7 个 cpp 里）；`CMakeLists.txt#L123` `add_executable(nav_node ros/nav_node.cpp)`；`ros/smoke_nav_node.py` | 已实现但未验证（一次性冒烟，`ros/` 无测试进 ctest） |
| N-4 | 独立 colcon build（Acceptance） | 已勾 | Acceptance「2026-11-07 CI build-ros2 真跑过」 | 已实现且有验证证据 |
| N-5 | CI 绿灯（Acceptance） | 已勾 | Acceptance「2026-11-02 All checks passed」 | 已实现且有验证证据 |
| N-6 | PR #1 合入 | 未合 | Acceptance `[ ]`「只差 Approve 与实机验证」 | **部分实现** |
| N-7 | M5 独立恢复状态机（plan.md M5；README.md:31-42） | 部分内建，独立状态机未做 | plan.md M5 `[ ]` 原文「偏离/停滞重规划、先退再跟；独立的恢复状态机尚未做」 | **部分实现** |
| N-8 | M6 端到端任务（plan.md M6） | 离线已做、任务级未做 | plan.md M6 `[ ]`；README 无任务级节 | **部分实现** |
| N-9 | 接 diesel_localization 位姿与地图（plan.md 清理段） | 未做 | README.md:40、179「现在节点直接吃 odom」 | **仅文档/未实现** |
| N-10 | 接 diesel_vision 动态障碍 | 未做 | README.md:40、179 | **仅文档/未实现**（且目标仓已改名，见 doc_drift） |
| N-11 | 拆出 diesel_robots 装配根（plan.md） | 未做 | `diesel_robots` 无代码（见 §8） | **仅文档/未实现** |
| N-12 | 地图语义层 + 区域表（plan.md 模糊点） | 未标注 | plan.md 模糊点「区域表与语义层（坡道/高地/台阶边沿/补给区）尚未标注」 | **仅文档/未实现** |
| N-13 | fork 基线清理（删 terrain_analysis 等） | 未做 | plan.md `[ ]`；README 无 | **仅文档/未实现** |
| N-14 | tree.md「六个测试 + 两个工具」（tree.md:16） | 实为 8 测试 + 4 工具 | `test/` 8 文件、`apps/` 4 文件（nav_demo/nav_fuzz/nav_plot/nav_trace） | **文档滞后** |

## 7. diesel_decision（`63f3560`，L5）

| # | 计划项（出处） | 实现状态 | 证据 | 判定 |
|---|---|---|---|---|
| D-1 | M1 Commit 2–5：2027 协议类型、分级看门狗、态势估计器、6 态技能、4 通道 Decision、FailureRecovery v2、单一主行为树（plan.md M1 段） | 已实现 | `src/` 9 个 cpp + `src/ros/`；`behavior_trees/sentry_main.xml`（唯一）；`test/` 9 个 C++ 测试 | 已实现且有验证证据（本地 9/9 + 两脚本） |
| D-2 | Ubuntu colcon build + ctest 9/9 + 冒烟（plan.md M1 段回执） | 已执行 | plan.md M1 段「2026-12-06 用户确认」；`test/smoke_ros_runtime.py`、`smoke_diesel_ros_runtime.py` | 已实现且有验证证据（人工回执，无 CI 链接） |
| D-3 | PR #2 CI 6/6 绿（plan.md） | 已绿 | plan.md M1 段；`ci.yml` + `skills.yml` | 已实现且有验证证据 |
| D-4 | 技能层 CI（`DIESEL_BUILD_SKILLS=ON`） | 已覆盖 | `.github/workflows/skills.yml`（ubuntu-24.04 + ros:jazzy）；`CMakeLists.txt#L4` | 已实现且有验证证据 |
| D-5 | ROS 运行时 CI（`DIESEL_BUILD_ROS=ON`） | 已覆盖但只在 **Jazzy** | `.github/workflows/ros-runtime.yml#L8`（`runs-on: ubuntu-24.04`）+ L15（`ros-jazzy-*`）+ L20（`-DDIESEL_BUILD_ROS=ON`） | 已实现但未验证（**整机基线是 Humble**） |
| D-6 | `.repos`/VERSIONS pin 更新（plan.md:31-32） | 已落地但未勾 | plan.md:31-32 `[ ]`；`diesel_ws/.repos` 已有 `src/diesel_decision` `490fde0` | **文档滞后** |
| D-7 | Acceptance「本仓能独立 colcon build」（plan.md Acceptance） | 未勾 | plan.md Acceptance 三条全 `[ ]` | **文档滞后**（与 M1 段 9/9 PASS 矛盾） |
| D-8 | 接口 owner 冻结正式消息契约 / ActionMask / Decision（plan.md:31、39、184-194） | 不存在 | `msg/` 只有 `PrototypeWorld.msg`、`PrototypeDecision.msg`；`grep -rn "ActionMask"` 0 命中 | **仅文档/未实现** |
| D-9 | 接裁判系统（plan.md:68、171、P5） | 不存在 | 无 `Referee` 消息；`PrototypeWorld` 内含 MATCH_PHASE_*/ZONE_*/2027 0x0101 注释 | **仅文档/未实现** |
| D-10 | 与自瞄后端联合构建（plan.md P9 L235-243） | 未做 | plan.md P9 两项「在 Ubuntu 联合构建 diesel_platform_core 与自瞄后端」「核对平台核心 CTest 与完整联合构建输出（截图未覆盖）」为 `[ ]`；「Ubuntu 截图确认自瞄后端 CTest 13/13」为 `[x]` | **部分实现** |
| D-11 | diesel_navigation 适配器（`DIESEL_NAV_SOURCE_DIR`） | 已实现 | `CMakeLists.txt#L6,L46-57`（直接编译 nav 仓 7 个 cpp）、`#L67-69` `diesel_nav_backend_test` | 已实现但未验证（不在任何 CI 作业；README.md:86-87「本机 Ubuntu 手动实跑」） |
| D-12 | 3v3 4–5 态技能 / 规则决策器统一签名 / 轻量对局仿真（plan.md:184-194） | 未勾 | plan.md:184-194 | **仅文档/未实现** |
| D-13 | 真机地图点位 / 动态障碍联调（plan.md:214、222-223） | 未勾 | plan.md 对应行 | **仅文档/未实现** |
| D-14 | 补给区回血与虚弱解除（plan.md:231） | 未勾 | plan.md:231 | **仅文档/未实现** |
| D-15 | 采用旧名 `FORAY_BUILD_ROS` / `patrol.xml`（README.md:308、422、469、492、495） | 实现已超前 | 实际 `CMakeLists.txt#L4-5` 为 `DIESEL_BUILD_SKILLS`/`DIESEL_BUILD_ROS`；`behavior_trees/` 只有 `sentry_main.xml`，**`patrol.xml` 不存在** | **文档滞后**（README 整段失效） |
| D-16 | README「唯一需求来源」条款（AGENTS.md 需求来源） | README 大量旧路径 | README.md:71/74/77/86/228/284/308/309/323/354/422/444/447/459/469/486/492/495 均含 `/mnt/hgfs`、`foray_decision`、`FORAY_BUILD_*` | **文档滞后**（需求源本身失真） |

## 8. diesel_robots（`3311fe5`，R）

| # | 计划项（出处） | 实现状态 | 证据 | 判定 |
|---|---|---|---|---|
| R-1 | sentry_bringup / infantry_bringup 两个装配根（plan.md:5-19） | 无 | 仓内仅 6 个 md + CODEOWNERS + `.diesel-layer` + `.gitignore` + `.gitattributes` + `.github`；**无 src/ package.xml CMakeLists** | **仅文档/未实现** |
| R-2 | config/shared.yaml + config/<robot_type>.yaml | 无 | `find . -name "*.yaml"` 空 | **仅文档/未实现** |
| R-3 | 场地资产目录 + Git LFS | 无 | 无 `assets/`；`.gitattributes` 存在但无 LFS 规则（待构建流交叉确认） | **仅文档/未实现** |
| R-4 | 调试装配根 + 无硬件回放根（都进 CI） | 无 | 同上；**仓内无 CI 可跑物** | **仅文档/未实现** |
| R-5 | 验收「同一套 L1–L5 代码三个根启动三种系统」（plan.md:19 附近） | 无法验证 | plan.md:41-44 Acceptance 三条全 `[ ]` | **仅文档/未实现** |
| R-6 | 本仓能独立 colcon build（无代码时跳过） | 恒跳过 | 无 package.xml | **仅文档/未实现** |
| R-7 | 上游依赖表已改名（README.md:127） | 已改 | `diesel_vision_frontend`、`diesel_vision_backend` 在表内 | 已实现且有验证证据（文档层） |
| R-8 | README「本仓处于初始化状态，尚无源码」（README.md:11） | 事实一致 | `ls` 无源码 | 文档与实现一致 |
| R-9 | 2026-11-14 决策「提前写 package.xml 依赖」= Rejected（decision.md） | 有意延期 | `decision.md` 该条 Rejected | 已实现且有验证证据（决策留痕） |

## 9. diesel_simulation（`d5f2145`，META）

| # | 计划项（出处） | 实现状态 | 证据 | 判定 |
|---|---|---|---|---|
| S-1 | A0 场地资产（README §1 A0） | 通过 | plan.md A14 复测段「A0/A6/A8/A9 通过」；`src/diesel_rmul_2027_field/` | 已实现且有验证证据 |
| S-2 | A1 Livox 话题/频率/IMU | 部分 | 实测「163 组同戳、IMU 3305 帧、扫描 9.89 Hz」；README 已把 A1 从「200 Hz 生效」改为「配置 200，实测约 156 Hz」（**未留痕需求变更**，plan.md 记录） | **部分实现** |
| S-3 | A2 定位收敛 10 s / <0.30 m / <5° | 通过 | 实测「最大 XY 0.085/0.101 m、偏航 0.481°/0.707°」 | 已实现且有验证证据（仿真） |
| S-4 | A3 Nav2 穿隧道 SUCCEEDED | **未通过** | 实测「约 240 s 超时（`cross_samples=0` 不足以判定）」；plan.md:48、61「仍待定位及底盘运动排查」 | **部分实现** |
| S-5 | A4/A5 地图契约 + IoU≥0.90 | 通过 | 实测 IoU 0.9335 | 已实现且有验证证据 |
| S-6 | A6 sim_up.sh 300 s | 通过 | 实测 A6 通过 | 已实现且有验证证据 |
| S-7 | A7 致谢 | 通过 | 实测通过；`THIRD_PARTY_NOTICES.md` | 已实现且有验证证据 |
| S-8 | A8 装配可配置 / A9 桥接自检 | 通过 | 实测通过 | 已实现且有验证证据 |
| S-9 | A10 下位机链路双向停止门槛 | **失败** | 实测「停上位机桥后真值仍移动约 0.157 m」；握手/判活本身通过（停固件 509 ms 判断开、`--expect-drop` 540 ms） | **部分实现** |
| S-10 | A11 accept.py link | 通过 | 实测链路握手 Active | 已实现且有验证证据 |
| S-11 | A12 里程计漂移 max_xy_err ≤0.05 m / yaw ≤0.5° | **FAIL** | 实测「开阔走廊真值 0.670 m、XY 0.0531 m、yaw 1.345°」；README 纯仿真启动命令未启动 point_lio | **部分实现** |
| S-12 | A13 非重复扫描四断言 | 口径错误 | 「短组偏移 61.80 ms 仍通过（**计算把 80 ms 下限写成 8 ms**）、163 帧仅 74 帧末点落在文档区间」 | **部分实现**（断言可被绕过） |
| S-13 | A15 IMU 优先定位实验链 | 无数据 | 五组回放定位精度均 `NOT_MEASURED` | **已实现但未验证** |
| S-14 | A14 浏览器仿真 | 有实现 | `scripts/browser_nav*.py`、`browser_scene.py`、`sim_up.sh --web`；README §5.1 | 已实现但未验证（README 命令与实参未全对齐：导航栅格派生命令遗漏必填 `--parameters`） |
| S-15 | 三门禁 + selftest（check_style/check_tree_doc/check_layer + selftest） | 已实现 | `scripts/ci/` 4 脚本 + `tests/`；CI `gate-selftest` 注入缺陷断言门禁会红 | 已实现且有验证证据 |
| S-16 | I8 跨仓收尾「.repos 增 diesel_simulation」（plan.md:336） | 未做 | `grep -n "simulation" diesel_ws/.repos` → 空 | **仅文档/未实现** |
| S-17 | I10 解除 A3/A6 阻塞（plan.md:335） | 阻塞中 | plan.md 阻塞清单「GICP 不收敛（真值位姿下 mean residual 0.1069 m、inlier 0.437 vs 阈值 0.10/0.55）」 | **部分实现** |
| S-18 | I31/I32/I33（plan.md 阻塞清单） | 阻塞 | I31 先验图配准运动退化（`a3 result=ABORTED path_len_m=12.824 cross_samples=0 max_xy_err=5.495`，point_lio 同期 1.257）；I32 首次配准失败无重试；I33 point_lio IMU 窗口主动不做 | **仅文档/未实现** |
| S-19 | I11–I16 M5 调车可视化（plan.md:339） | 部分 | I11/I12/I13/I15 代码与门禁完成（开窗与真实频率回执缺），I14/I16 未开工 | **部分实现** |
| S-20 | docker 容器全链回归 | **不在 CI** | `ci.yml#L201-203` 注释「由 docker/ 镜像 + 本地容器回归承担」 | **已实现但未验证** |
| S-21 | 本机 clang-format 门禁 | 未执行 | plan.md「当前机器未找到 clang-format，C/C++ 专用格式项未执行」 | **已实现但未验证** |
| S-22 | test_doc_trace 基线缺口 | 已知 | plan.md「报基线已有 D42–D59 缺口」 | **部分实现** |

## 10. diesel_ws（`6f6f884`，META）

| # | 计划项（出处） | 实现状态 | 证据 | 判定 |
|---|---|---|---|---|
| W-1 | .repos 骨架 + 本仓即构建根（plan.md） | 已实现 | `.repos` 20 条 pin；plan.md `[x]` 段「`colcon_build.sh` 38 包通过」 | 已实现且有验证证据 |
| W-2 | navigation fork pin / 一键脚本 / MVS pin | 已实现 | `.repos`（`pb2025_sentry_nav`、`mvs_sdk`）；`scripts/{colcon_build,install_mvs_sdk,import_repos,build_livox_sdk2}.sh` | 已实现且有验证证据 |
| W-3 | 漂移检查负向自检 | 已实现 | `scripts/check_repos_drift.sh`；plan.md `[x]` 段「改一个 pin → exit 1」 | 已实现且有验证证据 |
| W-4 | 命名门禁自称「11 仓全部无旧名残留」（plan.md:28） | **实测失败** | 见 doc_drift §1：platform rc=1（含**活代码引用** `foray_interfaces`）、localization rc=1、vision 两仓 rc=1、decision 大量；仅 interfaces/navigation/simulation/robots/ws 通过 | **部分实现**（门禁存在但结论不成立） |
| W-5 | 集成 CI「按 .repos 拉全量 → 全量 build」（plan.md:21-23） | **未落地** | plan.md:22-23 原文「现 build-ros2 作业不执行 vcs import，且 src/ 被 .gitignore，CI 检出后无 package.xml ⇒ 作业恒跳过」 | **仅文档/未实现** |
| W-6 | 打第一个整机 tag（M6）（plan.md:32） | 未做 | plan.md:32 `[ ]`；`VERSIONS.md`「整机 tag 尚未产生（M6）」 | **仅文档/未实现** |
| W-7 | 版本锁定三层机制（README.md:76-88） | 部分（仓级 tag 未打） | `VERSIONS.md` 列 Dev 头 vs pin 差异：platform `403f408`≠`6813659`、decision `490fde0`≠`63f3560`、localization `7f4d81a`≠`ec3da24`；interfaces/navigation/vision 两仓相等 | **部分实现** |
| W-8 | README「自研仓待接口冻结后加入」（README.md:11、62-66 只列 4 个自研仓） | 已 pin 8 个 | `.repos` 已有 `src/diesel_interfaces…diesel_robots` 8 条 | **文档滞后** |
| W-9 | 本仓能独立 colcon build（无代码时跳过） | 恒跳过 | 无 package.xml | **仅文档/未实现** |
| W-10 | CI 绿灯（plan.md Acceptance） | 未勾 | plan.md:78 `[ ]` | **已实现但未验证** |
| W-11 | 运行仿真整链命令（README.md:56） | 未 pin simulation | README 命令 `source /path/to/diesel_simulation/install/…` 依赖仓外目录 | **部分实现**（与 S-16 同源） |

## 11. foray_mcu（远端 `1ab53a9`，MCU）

| # | 计划项（出处） | 实现状态 | 证据 | 判定 |
|---|---|---|---|---|
| M-1 | G1 清理（plan.md:34） | 完成 | plan.md 进度记录 2026-12-04：三固件 `.bin` 逐字节一致、宿主测试 156/156 | 已实现且有验证证据 |
| M-2 | G2 / G2b 硬件契约改写（plan.md:40、44） | 完成 | plan.md：G2 各提交 156/156；G2b 虚接口 + `arch_check.py interfaces` 反例 | 已实现且有验证证据 |
| M-3 | G3 OS 抽象与调度器进框架（plan.md:52） | 完成 | plan.md：8 固件/167 测试全过；20 处故意改坏被拦 | 已实现且有验证证据 |
| M-4 | G4 外部 Flash / 参数服务 / 录制缓冲（plan.md:68） | 完成 | plan.md：179/179；台架 27/33、22/28；参数掉电保留 | 已实现且有验证证据 |
| M-5 | G4 EmberProbe 调参与录制流程（plan.md:87） | **负责人暂缓** | plan.md:87 `[ ]` 原文「负责人 2026-12-06 决定暂缓」 | **已废弃/被替代**（暂缓，非替代） |
| M-6 | G4b 参数通信口（plan.md:88） | 未做 | plan.md:88 `[ ]`（RoboLink v0.3 或底盘 USB 未定） | **仅文档/未实现** |
| M-7 | G5 按厂商板级适配（plan.md:90） | 未做 | plan.md:90 `[ ]` | **仅文档/未实现** |
| M-8 | B F407 C 板（plan.md 阶段 B） | 未做 | plan.md:141 `[ ]` | **仅文档/未实现** |
| M-9 | 上车 S1–S6 底盘 / 板间链路 / 云台 / 裁判系统（plan.md 阶段 A 余项） | 未做 | plan.md 各 `[ ]`；「实车还要两周以上才到」（plan.md:9） | **仅文档/未实现** |
| M-10 | 不接调试器调参并掉电保存（plan.md:143） | 未做 | plan.md:143 `[ ]`（依赖 G4b） | **仅文档/未实现** |
| M-11 | 实车两节点联调 / 遥控开车 / 拔线刹停（plan.md:144） | 未做 | plan.md:144 `[ ]` | **仅文档/未实现** |
| M-12 | 框架独立构建 + Cortex-M0+ 在 CI 通过（plan.md:145） | 通过 | `ci.yml` `framework` 作业；plan.md 进度记录 G3「framework、framework-m0plus 0 告警」 | 已实现且有验证证据 |
| M-13 | CI 架构门禁（依赖方向/生成区/禁 GLOB/编解码一处）（plan.md:146） | 通过 | `ci.yml` `lint-arch`（`tool/ci/arch_check.py`）；`.github/workflows/ci.yml#L1-20` 说明 | 已实现且有验证证据 |
| M-14 | 底座协议字段待合入（plan.md:88 + decision 20261126-02） | 阻塞 | `tool/robolink/README.md:15`「控制快照末尾 8 B 待 `foray_interfaces` 合入；PC 端同步前 `pc_crosscheck` 记为差异」 | **部分实现** |
| M-15 | 固件 CI 上传/烧录 | 无 | `ci.yml` 作业仅 8 个（lint-python/lint-c/lint-naming/lint-arch/test-python/host-tests/framework/firmware），无台架任务 | 已实现但未验证（台架证据全靠人工进度记录） |

## 12. foray_mcu_controller（远端 `c370447` / main `a2cfd16`）

| # | 计划项（出处） | 实现状态 | 证据 | 判定 |
|---|---|---|---|---|
| C-1 | 文档体系（plan/tree/decision） | **不存在** | `ls *.md` → 仅 `README.md` | **仅文档/未实现** |
| C-2 | CI | **无** | 仓内无 `.github/` | **仅文档/未实现** |
| C-3 | 代码（267 个 C/C++ 源/头文件，Application/Libraries/Platform） | 存在 | `find . -name "*.c*"\|"*.h"` = 267 | 已实现但未验证（无构建脚本、无测试、无 CI） |
| C-4 | 与 foray_mcu 关系（foray_mcu 自称「历史基线 ControllerCode」，README.md:66-70） | 未在 foray_mcu 文档中登记本仓 | foray_mcu README 上下游表无 foray_mcu_controller；`foray_mcu` tree.md 指 `legacy remote (ControllerCode)` | **文档滞后**（双仓关系未在任一侧成文） |
| C-5 | dev 分支落后 main 一个提交 | 分支漂移 | dev `c370447` 2026-09-20 vs main `a2cfd16` 2026-10-22 | **部分实现** |

---

## 13. 判定分布汇总

**主表数据行共 171 条**（由表格首列 `I-/P-/L-/VF-/VB-/N-/D-/R-/S-/W-/M-/C-` 编号统计，脚本核对无重复）。

| 判定 | 行数 | 占 171 行比例 | 行号分布 |
|---|---|---|---|
| 已实现且有验证证据 | 48 | 28.1% | interfaces 3 / platform 5 / localization 5 / vision_frontend 3 / vision_backend 5 / navigation 4 / decision 4 / robots 2 / simulation 8 / ws 3 / mcu 6 |
| 已实现但未验证 | 18 | 10.5% | platform 2 / localization 2 / vision_frontend 2 / vision_backend 2 / navigation 1 / decision 2 / simulation 4 / ws 1 / mcu 1 / controller 1 |
| 部分实现 | 39 | 22.8% | interfaces 4 / platform 4 / localization 8 / vision_frontend 3 / vision_backend 3 / navigation 3 / decision 1 / simulation 8 / ws 3 / mcu 1 / controller 1 |
| 仅文档/未实现 | 52 | 30.4% | interfaces 5 / platform 6 / localization 5 / vision_frontend 3 / vision_backend 4 / navigation 5 / decision 5 / robots 6 / simulation 2 / ws 3 / mcu 6 / controller 2 |
| 文档滞后（实现超前于文档） | 10 | 5.8% | interfaces 1 / vision_frontend 1 / vision_backend 1 / navigation 1 / decision 4 / ws 1 / controller 1 |
| 已废弃/被替代（指明替代物） | 3 | 1.8% | vision_frontend 2（WorldSnapshot 生成 → diesel_vision_backend）/ mcu 1（G4 EmberProbe 流程，负责人暂缓） |
| 其他（文档与实现一致，无需判定） | 1 | 0.6% | robots R-8 |
| **合计** | **171** | 100% | — |

口径说明：
- 「已实现但未验证」= 代码完整、只缺运行时/实机/CI 留下的一般性证据；「部分实现」= 存在计划内明确分支未落地。
- 「已实现且有验证证据」要求有可见的测试文件或 CI 作业落点，**实机/台架类证据不因 plan.md 写了数字而升级**（除非 plan 同时给了台架设备号/时间/可复现命令）。
- 各仓 plan.md `[x]` 勾选数（149+ 量级）与上表不可直接相加：一个 `[x]` 勾选常被拆成多个可验收行，也有多个勾选合并为一行。

## 14. foray_docs（`133ed74`）与两处基线的补充

| 项 | 内容 | 判定 |
|---|---|---|
| docs-1 | `foray_docs/diesel_naming_migration.md#L408-422` 已记录「原 `diesel_vision`（检测+融合）与原 `diesel_auto_aim`（自瞄）职责重叠，按『前端=检测、后端=融合+跟踪』重划」，并列 GitHub 原地改名 + 旧 URL 重定向已验证 | 已实现且有验证证据（文档层） |
| docs-2 | `diesel_naming_migration.md#L38-44` 的迁移表仍以「旧名 → 新名」两列呈现，`#L281-299` 的残留统计表里 `diesel_auto_aim` / `diesel_vision` 仍作为统计对象 | 文档滞后（属改名台账，非残留） |
| docs-3 | `naming.md#L57-63` 给出 `foray_platform→diesel_platform`、`foray_auto_aim→diesel_decision` 等对照，`#L76-77` 规定「只换前缀、保留原有结构」 | 已实现且有验证证据（规范清晰） |
| docs-4 | 命名迁移覆盖范围（`diesel_naming_migration.md#L389`）只列上位机 7 仓 + 构建根 + 4 个临时克隆，**未覆盖 `foray_mcu` 的 `.foray-layer`** | **部分实现**（见 cross_check X-5） |
| base-1 | `baseline_dev/diesel_interfaces` pin `9235f49` = dev 头，内容一致 | 已实现且有验证证据 |
| base-2 | `baseline_dev/diesel_decision` pin `490fde0`：**无 package.xml / CMakeLists / src**，属纯文档版；其 `plan.md` 与 dev 头差异是 M1 段整段新增（`plan.md#L3-184`） | 已实现且有验证证据（与任务已知事实一致） |
| base-3 | `cand_pr8/` 当前内容为 **diesel_ws 形态**（`.repos`/`VERSIONS.md`/`scripts`/`third_party`），不是某个算法仓的 PR#8 工作树 | **需其他工作流确认**（本工作流未逐条核验，见 cross_check 附注） |

> 基线 pin 与 dev 头的对齐情况：interfaces（`9235f49`）、navigation（`66c2e5a`）、vision_frontend（`ac11181`）、vision_backend（`b97bed6`）、simulation（`d5f2145`）、robots（`3311fe5`）**一致**；platform（`403f408`）、localization（`7f4d81a`）、decision（`490fde0`）**落后**。
