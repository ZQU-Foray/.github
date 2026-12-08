# 主审：设计与架构对照（Q1/Q2 证据表）

基线：`dev_head/`（各仓 dev 头）+ `.repos` 锁定基线（`ws_sentry`）+ foray_docs `133ed74`(main)。
行号以所列 SHA 为准；判定词与报告状态词表一致。

## A. 契约/装配事实（源码取证）

| # | 事实 | 证据 | 判定 |
|---|---|---|---|
| A1 | **整车装配链不存在**：`diesel_robots@3311fe5` 只有五件套文档（11 个 md），无 `package.xml`/launch/config/源码 | `evidence/build/build_matrix.md §2`、`evidence/gap/gap_matrix.md` robots 节 | 装配缺口（阻断） |
| A2 | **决策不在任何 launch 内**：`diesel_simulation@d5f2145` 的 `navigation_sim.launch.py` 只组合 场地+桥+point_lio+localization+TF 中继+Nav2；全树 grep `diesel_decision|decision_node` = 0 | `interface_matrix.md` R10/R19；`build_matrix.md §2.4` | 装配缺口（阻断） |
| A3 | **决策输出无消费者**：决策 dev@63f3560 发布 `/decision/prototype_status`（5 Hz 实测）、订阅 `/decision/prototype_world`；全组织除 decision 自身外 0 个消费者 | `decision_humble_evidence.md`、`interface_matrix.md` R8/R9/R23 | 断链（阻断，F-01） |
| A4 | **`diesel_interfaces@9235f49` 不是 ROS 包**：无 package.xml/CMakeLists；`generated/msg/` 仅 5 个视觉 msg，且其中 3 个字段写了枚举类型名，rosidl 不接受 | `interface_matrix.md` R13/R14，`contract_findings.md` F-04 | 契约缺口（阻断） |
| A5 | **决策接口未冻结**：interfaces README 自述「WorldSnapshot / ActionMask / Decision — 待冻结（P0）」，`grep ActionMask` 仅有文字 | `diesel_interfaces/README.md:44`、`gap_matrix.md` I-7 | 计划内缺口 |
| A6 | **下位机协议只搭骨架**：`protocol/lower_link.yaml:47` `messages: []`，生成 `MsgId` 空枚举、`kProtocolVersion 0x0001(draft)`；真正落地的是 `protocol/robolink.md`（357 行） | `interface_matrix.md` R11/R13，F-17 | 契约缺口（D-4：两份候选稿未收敛） |
| A7 | **视觉契约与后端结构对不上**：协议 `TrackedTarget` 有 id/target_class/age_s/missed_frames，`xyz_world` 未知填 **NaN**；后端 `SnapshotTrack` 无 id/class，缺省填 `Vector3d::Zero()` | `vision.yaml` TrackedTarget；`world_snapshot.hpp:10-38@b97bed6` | 需要适配（F-03） |
| A8 | **时钟域分叉**：协议 `WorldSnapshot.stamp` 是绝对 Unix time；后端 `WorldSnapshotData.stamp_s` 是单调秒，消费者直接当 stamp → 年龄 1.765e9 s → STALE（实测必然踩中） | `world_snapshot.hpp:22`；`exp_vision_contract_consumer.log` | 需要适配（F-06） |
| A9 | **IFF 缺失**：vision 协议与后端均无 `enemy_confirmed`/阵营字段，`armor_id` 只是板号；决策侧 `PrototypeWorld.enemy_confirmed` 无生产者 | `interface_matrix.md` R4/R23；`integration.md` §5 | 需要适配（安全相关，F-16） |
| A10 | **视觉前后端无 ROS 边界**：frontend 只 `find_package(ament_cmake)`，无 rclcpp/Image 订阅；backend 无 rclcpp；二者是纯 C++ 库，后端还要独占 USB 直连电控 | `vision_frontend/CMakeLists.txt:6,57-58`；backend 全树 rclcpp=0 | 尚未接线（F-03） |
| A11 | **定位→导航语义不通**：导航 `nav_node@66c2e5a` 只订 `map`/`odom`/`goal_pose`、发 `cmd_vel`，不读 `LocalizationState.pose_valid`、不读 `dynamic_obstacles`；且 `on_odom` 只读 `pose.pose` 设 `has_pose_=true` 且**永不复位** → 定位先好后挂仍持续 41 s 发速度、130 次「规划成功」（实测） | `nav_node.cpp:136-143,176`；`nav_node_odom_stops.log`；`contract_findings.md` F-18 | 需要适配（安全高危） |
| A12 | **决策→导航无跨进程接口**：决策只有进程内 `NavigationBackend::start/poll/cancel/status`；导航侧只有 `goal_pose`，无 Action/feedback/终态；`goal_pose` 的 frame_id/stamp 也完全不校验（实测 60/60 帧被接受） | `decision/navigation.hpp:14-43`；`nav_node.cpp:97-99`；`nav_experiments_all.log` | 尚未接线（F-01）+ 需要适配（F-10） |
| A13 | **platform 无 ROS 节点**：`diesel_platform@403f408` README 自述「本仓是 C++ 库，不是 ROS 节点」，core 无 rclcpp；定位要 `/livox/lidar`，ws 只提供 SDK | `interface_matrix.md` R1/R2，F-05 | 尚未接线（F-05） |
| A14 | **固件 SYSTEM_STATUS 死值**：`foray_mcu@1ab53a9` `app/pc_link/pc_link.cpp:85` 唯一 `set_status` 传空结构 → `safety_state` 恒 0 → platform 永不 Active → `queue_control` 恒被挡 | `contract_findings.md` F-11 | 失败（F-11，实车阻断） |
| A15 | **决策 dev 头默认不建 ROS 节点**（`DIESEL_BUILD_ROS` 默认 OFF）；开 ON 需 BT.CPP ≥4，Humble 默认只带 v3（`behaviortree_cpp_v3` 3.8.7），仓库/rosdep 均不给 v4 获取路径。**补 4.11.1 前缀后实测可构建（48.7 s）、17/17 测试通过、Retreat/HoldFire 冒烟正常** | `decision_humble_evidence.md`；`qa/cross_conflicts.md` C-1 裁定 | 受阻待验证（装配），非「不可构建」 |
| A16 | **版本治理漂移**：`.repos` 把 platform 锁在 `403f408`、localization `7f4d81a`、decision `490fde0`（纯文档），而 dev 头分别是 `6813659`/`ec3da24`/`63f3560`；`VERSIONS.md` 仍称 decision/robots 为「纯文档仓」；ws plan 称「11 仓无旧名残留」但 check_naming.sh 在 5 仓 rc=1 | `gap/doc_drift.md`；`ws/VERSIONS.md:11-17,38` | 文档滞后 + 版本治理缺口 |
| A17 | **无整机 tag**；`.repos` 第三方直接 pin 上游 `SMBU-PolarBear-Robotics-Team`（未 fork 成 `*-foray-fork`，违反 repository_structure §4.1） | `diesel_ws/.repos`；gh release list 全 org 空 | 版本治理缺口 |
| A18 | **仿真不锁环境**：`diesel_simulation` 根目录无 `.repos`，依赖工作区 install 提供 ros_gz_bringup/point_lio/nav2；`diesel_sim_livox` 缺 `livox_ros_driver2` 时**静默跳过插件仍 rc=0**；实测 RTF≈0.42；point_lio 不出 `/aft_mapped_to_init`，map→odom TF 全程缺失 | `build_matrix.md §2.4`；`D_launch_navsim_fixed.log`；`D_probe_final.log` | 受阻待验证（仿真独立复现） |
| A19 | **定位健康门控的兵种口径不一致**：`observability_ratio_threshold` 同时门控可观测性分析与 `unobservable_count` 赋值；sentry.yaml=0.05（生效，3/6 不可观仍 OK 属 `3<=3` 合格），infantry/heavy=0.0 → 强制置 0 → `max_unobservable_dofs` 永不触发 | `localization_node.cpp:628-661`、`health.cpp:182`；`qa/cross_conflicts.md` C-2/C-3 | 需要适配（兵种配置缺陷） |
| A20 | **定位无地图仍发恒等位姿**：无 `map_manifest` 时两节点报 ERROR 但 `/localization/state` 仍 49.993 Hz 发 `0,0,0/w=1`（TF 有闸门、state 无闸门） | `localization_node.cpp:790-798`；`A2_localization_sentry.log` | 需要适配（安全高危） |

## B. 设计 vs 实现（Q1 定稿判定）

| 类别 | 条目 |
|---|---|
| **设计已变更** | 视觉职责 2026-11-14 由 frontend 拆到 backend（`vision_frontend/decision.md` 当日条目）；决策 `integration.md` 以 robolink v0.2 + 2027 协议为准，而 interfaces README 仍写旧协议版本 V1.7.0；`lower_link.md` 与 `robolink.md` 两份候选稿并存未收敛（A6）→ interfaces 层面「唯一权威链路定义」并未成立 |
| **文档滞后（实现超前）** | A16（VERSIONS.md、ws plan 命名门禁结论）、`interfaces/README.md:13` 自称「尚无源码」但已有 2 生成器 + 5 msg + 4 测试、`diesel_decision@63f3560 integration.md` 的 #8/#12/#13 记录的是 `752f8a4/467e9d1/33f692b` 旧 SHA（历史快照）、decision README 23 处 `/mnt/hgfs`、`FORAY_BUILD_*`、`patrol.xml` 已不存在 |
| **只实现一部分** | 决策：核心库+技能层+原型节点已有（3117 行），跨仓契约未接（A3/A4/A5）；导航：引擎核心可独立测试，ROS 适配只有 demo 级（A11/A12）；interfaces：视觉 5 msg 已冻结，决策契约/裁判消息/机间协议全空（A4/A5） |
| **有据可查的明显偏差** | A6（lower_link 空表 vs integration.md 要求的 v0.2 扩展）、A7（NaN vs 0）、A8（绝对时间 vs 单调秒）、A14（固件 status 死值）、A19（infantry/heavy 门控失效）、A20（无地图恒等位姿）、视觉后端 7/15 头文件 include guard 仍是 `FORAY_AUTO_AIM_*`（`doc_drift.md §1.2`） |
| **实际不稳定** | 仿真 `diesel_sim_livox` 静默降级（A18）；`colcon test` 44 包 644 项失败但退出码 0、CI 至今不含 colcon test（`build_matrix.md` BA-11/BA-14）；`accept.py ready` 失败路径抛 RCLError 而非 verdict=FAIL（BA-16） |

## C. 架构调整建议（Q2 定稿，最小范围）
1. **装配缺口（P0）**：把 `diesel_robots` 变成真有 package 的装配根（launch + config/shared.yaml + `<robot>.yaml` + 自测），先把「同一 launch 里跑 point_lio+localization+nav+decision」做成可复现的最小整机；决策加入 `navigation_sim.launch.py`。
2. **版本治理（P0）**：`.repos` 把 decision 推进到 dev 头、补 simulation 的 `.repos`（ROS/Gazebo/point_lio pin）、BT.CPP ≥4 的获取方式写入 `scripts/` 或 rosdep key；第三方保持 pin 但补 `*-foray-fork` 或显式豁免记录。
3. **模块职责（P1）**：视觉后端补 ROS 适配层（发布契约 `WorldSnapshot`，或在 robots 里写桥）；`/cmd_vel` 所有权与 `/map` 所有权定死（D-5）；决策的下行输出（云台/发射/底盘模式）补一条到 platform 的消费路径。
4. **结构调整（P2，非本轮）**：`foray_mcu_controller`（dev 落后 main 一个月、无 CMake/CI）纳入或被替代；`diesel_interfaces` 是否变为 ROS 包需要一次明确决策（现状是 0 生成物）。
5. **兼容边界**：保持 `diesel_*` 命名与 `.diesel-layer` 层级，不在本轮引入新仓；回退条件：任何一条装配路径若不能在干净机器 + `.repos` 单一来源复现，即回退到「只声明包级可构建」而不宣称整机。