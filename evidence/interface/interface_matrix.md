# 接口矩阵 · ZQU-Foray「Diesel」上位机（生产者 → 桥接 → 消费者）

**工作流**：接口与运行　**编制日期**：2026-12-08　**行数**：24

**基线**：`diesel_ws@6f6f884` 的 `.repos` 组合 — interfaces `9235f49` · platform `403f408` · localization `7f4d81a` · vision_frontend `ac11181` · vision_backend `b97bed6` · navigation `66c2e5a` · decision `490fde0`（纯文档）· robots `3311fe5` · simulation `d5f2145`；对照 dev 头 platform `6813659` / localization `ec3da24` / decision `63f3560`。固件 `foray_mcu@1ab53a9`、`foray_mcu_controller@a2cfd16`。

**证据生成时间**：本目录全部 `logs/` 于 **2026-12-08 13:17–13:24（Asia/Shanghai）** 由 `./repro.sh` 一次性重跑覆盖（新窗口 `ROS_DOMAIN_ID=77`）。`contract_findings.md` 中 F-18 早期引用的片段号（如 `89/120`、`41 s`）来自 **13:19 之前**的一次同脚本运行；随后 `logs/` 已被 13:24 的重跑覆盖，**复跑请以重跑后的 `logs/` 为准**，同结论可由 §R6 复现命令重得（差异只在帧计数，见该行）。

**行状态图例**

| 状态 | 含义 |
|---|---|
| **已接线且验过** | 两端代码都在、有运行时证据（正确链路跑通或被拒绝路径实测） |
| **源码对齐待跑** | 两端代码都在且字段一致，但本工作流未做运行时验证（需实机/真固件/真数据） |
| **需要适配** | 两端都在，但类型/单位/时钟/帧/枚举/拒收条件至少一项不一致 |
| **尚未接线** | 生产者或消费者缺一侧，或桥接层不存在 |
| **证据不足** | 无法判定 |

**结论分布**：已接线且验过 **0** ｜ 源码对齐待跑 **5**（R13 R14 R16 R19 R20）｜ 需要适配 **8**（R5 R6 R7 R10 R11 R12 R17 R18）｜ 尚未接线 **11**（R1 R2 R3 R4 R8 R9 R15 R21 R22 R23 R24）｜ 证据不足 **0**。

> 口径：R21（`localization/map_meta`）原判「源码对齐待跑」是自相矛盾的——只有生产者、零消费者，按词表应为**尚未接线**。改正后合计 0+5+8+11 = 24，见 `contract_findings.md` §0。

> 证据目录：`logs/`（本工作流实测日志）、`experiments/`（可复跑脚本）。断链编号 F-xx / 争议项 D-x 见 `contract_findings.md`。
> 每行末尾「复核」列：`双端一致` = 两端各自独立读源码后得出同一结论；`有争议` = 两端读法不同，已列入 `contract_findings.md §6`。

---

## 一、总表

| # | 数据流 | 生产者（文件:行号@SHA） | 桥接 / 契约 | 消费者（文件:行号@SHA） | 话题/服务/Action/API | 判定 | 断链 |
|---|---|---|---|---|---|---|---|
| R1 | 雷达 HAL → 定位 | `diesel_platform@403f408` `include/diesel/platform/hal/lidar.hpp:19` `virtual Result<void> read(FrameLease<PointCloudFrame>&, time::Duration)` | **无** | `diesel_localization@7f4d81a` `config/sentry.yaml` `cloud_topic: /livox/lidar` | 无话题（C++ 拉取 API） | 尚未接线 | **F-05** |
| R2 | 相机 HAL → 视觉前端 | `diesel_platform@403f408` `hal/frame.hpp:12-45` `ImageFrame` | **无** | `diesel_vision_frontend@ac11181` `src/armor_pipeline.cpp`（OpenCV `Mat`，无 ROS） | 无话题（C++ API） | 尚未接线 | **F-05** |
| R3 | 视觉前端 → 后端 | `diesel_vision_frontend@ac11181` `src/detector_registry.cpp` | **无** | `diesel_vision_backend@b97bed6` `include/diesel_vision_backend/observation.hpp:20-40` | 无话题（进程内 `Observation`） | 尚未接线 | F-03 |
| R4 | 视觉后端 → 世界状态 | `diesel_vision_backend@b97bed6` `world_snapshot.hpp:10-38` `WorldSnapshotData` | **无** | `diesel_interfaces@9235f49` `protocol/vision.yaml` `WorldSnapshot` | `WorldSnapshot`（未使用） | 尚未接线 | **F-03**, F-06, F-16 |
| R5 | 视觉指令 → 云台 | `diesel_vision_backend@b97bed6` `include/diesel_vision_backend/world_aim_solver.hpp:19-30` `WorldAimResult{gimbal_to_world, …}` + `src/native_control_loop.cpp:168-196` 已组装 `ControlSnapshot{source=2,mode=4,flags=0x0002}` | `protocol/vision.yaml` `GimbalCommand` | 云台执行方（无 ROS 消费者） | `GimbalCommand`（未使用） | **需要适配** | F-06 |
| R6 | 定位 → 导航 | `diesel_localization@7f4d81a` `localization_node.cpp:181` | 无 remap / 无 bridge | `diesel_navigation@66c2e5a` `ros/nav_node.cpp:95-96` 订阅 `odom` | `/diesel/sentry/odom`(Odometry) → `odom` | **需要适配** | **F-07**, F-12, F-18 |
| R7 | 定位 → 决策 | `diesel_localization@7f4d81a` `localization_node.cpp:181` | 无 | `diesel_decision@63f3560` `decision_node.cpp:582-606` | `localization/state` vs `pose_*` 字段 | 需要适配 | **F-07** |
| R8 | 决策 → 导航（目标） | `diesel_decision@63f3560` `src/ros/decision_node.cpp:626-633` | 无（进程内 `DieselNavigationBackend`） | `diesel_navigation@66c2e5a` `ros/nav_node.cpp:97-99` `goal_pose` | `NavigationBackend::start()` vs `goal_pose`(PoseStamped) | **尚未接线** | **F-01** |
| R9 | 导航反馈 / 终态 → 决策 | `diesel_navigation@66c2e5a` `ros/nav_node.cpp:184-194` | 无 | `diesel_decision@63f3560` `navigation.hpp:20-26` `NavigationStatus` | `cmd_vel` 归零 vs 五态枚举 | **尚未接线** | **F-01** |
| R10 | 决策 → 底盘（cmd_vel → MCU） | `diesel_decision@63f3560` `decision_node.cpp:323,626-633` | `diesel_simulation@d5f2145` `sim_mcu_bridge.cpp:135-205` / 实车无桥 | `foray_mcu@1ab53a9` `middleware/robolink/messages.cpp:290-320` | `cmd_vel` → CONTROL_SNAPSHOT | 需要适配 | F-08, F-09, D-5 |
| R11 | platform link ↔ MCU（RoboLink） | `diesel_platform@403f408` `link/robolink_codec.cpp:333-365` | `protocol/robolink.md` | `foray_mcu@1ab53a9` `wire.cpp:24` + `messages.cpp:301` | 0x01/0x02/0x03/0x04/0x05/0x10/0x20/0x30 | 需要适配 | **F-02**, F-11, F-14 |
| R12 | MCU → platform（状态/姿态） | `foray_mcu@1ab53a9` `app/pc_link/pc_link.cpp:85` | `session.cpp:260-300` | `diesel_platform@403f408` `link/robolink_host_link.cpp` STATUS 分支 | SYSTEM_STATUS(0x10) / GIMBAL_ATTITUDE(0x30) | 需要适配 | **F-11** |
| R13 | lower_link 规范 → 生成物 | `diesel_interfaces@9235f49` `protocol/lower_link.yaml:44` `messages: []` | `scripts/gen_lower_link.py` | `generated/lower_link.hpp` | MsgId 空枚举 | 源码对齐待跑 | F-04, **F-17** |
| R14 | vision 规范 → 生成物 | `diesel_interfaces@9235f49` `protocol/vision.yaml`（sha256 `ba928eb9…`）→ `scripts/gen_vision.py:340` `main()`（输出 `generated/msg/*.msg`） | `scripts/gen_vision.py` | `generated/{vision.hpp,msg/*.msg}` | — | 源码对齐待跑 | F-04, F-16 |
| R15 | 裁判系统 → 决策 | **无生产者**：`foray_mcu_controller@a2cfd16` 无裁判解析；`foray_mcu@1ab53a9` `app/command/arbiter.cpp:1-80` 无 referee 输入 | 无 | `diesel_decision@63f3560` `src/ros/decision_node.cpp:420` 订 `/decision/prototype_world` | 无 | 尚未接线 | F-15, `integration.md` #6 |
| R16 | RoboLink 解码 → 固件仲裁 | `foray_mcu@1ab53a9` `app/pc_link/pc_link.cpp:17-38` | `topics::pc_link::Control` | `foray_mcu@1ab53a9` `app/command/arbiter.cpp:210,242-246` | 固件内部 topic | 源码对齐待跑 | F-11 |
| R17 | 底盘指令 → 执行（电机/云台/发射） | `foray_mcu@1ab53a9` `arbiter.cpp:300-341` | `safety_gate.cpp:40-60` | 电机/云台驱动（无代码） | — | 需要适配 | F-11 |
| R18 | 仿真 ↔ 实机边界 | `diesel_simulation@d5f2145` `simulation.launch.py:152-203` | `virtual_cdc.py` | `foray_mcu@1ab53a9` `app/host_sim/main.cpp:33` | CDC 字节流 | 需要适配 | **F-08** |
| R19 | Nav2（仿真）→ 底盘 | Nav2 stock `navigation_launch.py`（`simulation.launch.py:194-217` 以 `PushRosNamespace` 载入） | `config/bridge.yaml` `cmd_vel → /diesel/sentry/cmd_vel` | `diesel_sim_mcu` `mcu_bridge.launch.py` | `/diesel/sentry/cmd_vel` | 源码对齐待跑 | D-5 |
| R20 | 定位节点 → 自身 TF | `diesel_localization@7f4d81a` `localization_node.cpp:786-810` | — | TF 树消费者（仿真：Nav2 / 决策） | `/tf` `map→odom` | 源码对齐待跑 | F-12 |
| R21 | 定位 → 决策（地图元数据） | `diesel_localization@7f4d81a` `localization_node.cpp:184` | — | 无消费者 | `localization/map_meta` | 尚未接线 | F-07 |
| R22 | 决策 → 导航（地图） | 无人发布 `/map` 到决策 | — | `diesel_decision@63f3560` `decision_node.cpp:326` | `map`（OccupancyGrid） | 尚未接线 | F-09 |
| R23 | 视觉后端 → 决策（世界状态） | `diesel_vision_backend@b97bed6` `include/diesel_vision_backend/world_snapshot.hpp:10-38`（无帧字段，见 F-03） | 无 | `diesel_decision@63f3560` `PrototypeWorld` | 无 | 尚未接线 | F-03 |
| R24 | X5 机间共享（AllyShared） | 无 | — | `diesel_vision_backend@b97bed6` `observation.hpp:12` `AllyShared=1` | 无 | 尚未接线 | F-03 |

> 「需要适配」与「尚未接线」严格区分：前者两端代码都在、有类型/语义冲突；后者缺一侧或桥接层不存在。

---

## 二、逐行明细

### R1 雷达 HAL → 定位客户端　【尚未接线】【F-05】

- **设计契约及版本**：HAL 只给 C++ 拉取 API，不定义话题。`hal/lidar.hpp` doc「每个雷达只允许一个消费者线程调用读取接口」。`protocol/vision.yaml` 与 lower_link 均不涉及。
- **生产者**：`diesel_platform@403f408` `include/diesel/platform/hal/lidar.hpp`（`read`/`read_imu`），实现 `src/diesel_platform_driver_livox/`。`hal/frame.hpp:59-70 struct PointCloudFrame`：`points/count/base_time(首点绝对时间，无绝对同步时为 0)/receive_stamp(SteadyClock)/device_base_time_ns/sync/sequence/frame_id/dropped_packets`。
- **消费者**：`diesel_localization@7f4d81a` `src/diesel_localization_bringup/config/sentry.yaml` 的 `cloud_topic: /livox/lidar`，`lidar_timeout_sec: 0.2`，`min_source_points: 100`；`heavy.yaml:16`、`infantry.yaml:13` 同为 `/livox/lidar`。
- **桥接**：**不存在**。`diesel_platform` `README.md:95`「本仓是 C++ 库，不是 ROS 节点」；三个包 `package.xml` 只依赖 `cmake` + `diesel_platform_core`；core 全树 grep 无 `rclcpp`/`sensor_msgs`。
- **配置与实际接线**：`lidar.frame_id` 默认 `"lidar"`（`src/hal/config_binder.cpp:591-594`），`TimestampSync` 七档（`hal/types.hpp:49-56`）；定位要的是 ROS 消息且期望 `CustomMsg`（仿真 `config/bridge.yaml` 里 `lidar_points` 的 `ros_type: livox_ros_driver2/msg/CustomMsg`）。
- **语义兼容**：不兼容。`PointCloudFrame.base_time` 可为零（「无绝对同步时」），定位若拿 0 当绝对时间 → 直接被 `lost_timeout` 判丢；`frame_id="lidar"` 不是 `front_mid360`，TF 查不到；`TimestampSync` 的 `kPtp/kPps/kDeviceCalibrated` 语义在 ROS `sensor_msgs/PointCloud2` 里**没有承载字段**。
- **验证结果**：未运行（无驱动二进制的 ROS 侧）。源码推断：`ws` 里第三方只有 `livox_sdk2`（SDK），不是 ROS 驱动（`diesel_ws/.repos`）。
- **缺口 / owner / 验收**：见 F-05。owner：platform（HAL 出口）+ 定位（订阅契约）。验收：`ros2 topic hz /livox/lidar` ≈ 10 Hz 且 `header.frame_id == front_mid360`、`header.stamp` 为 Unix 绝对时间、`base_time` 非零。
- **复核**：双端一致（两端都承认「桥接层不存在」）。

### R2 相机 HAL → 视觉前端　【尚未接线】【F-05, F-13】

- **契约**：`hal/frame.hpp:12-45 ImageFrame`：`data/size/width/height/stride/pixel_format(kMono8)/sequence/device_frame_number/trigger_index/stamp/receive_stamp/device_time_ns/device_tick_frequency_hz/sync/frame_id/exposure_time_us/gain_db/lost_packets`。
- **生产者**：`diesel_platform@403f408` `src/diesel_platform_driver_hikvision/src/hikvision/camera.cpp`（dev 头 `6813659` 修了 `kStreaming` 竞态，接口无变化）。`camera.frame_id` 默认 `"camera"`（`config_binder.cpp:460-463`）。
- **消费者**：`diesel_vision_frontend@ac11181` —— `package.xml` 只有 `ament_cmake` + `libopencv-dev`，**不依赖 `diesel_interfaces`**，全仓无 `diesel_interfaces`/`vision.hpp` 引用；`src/armor_pipeline.cpp` 吃 OpenCV `Mat`。
- **桥接**：不存在。
- **语义兼容**：不兼容。视觉 `Observation.frame_id` 契约要求**光学系**（vision.yaml doc：`frame_id` 为相机光学系，名字 `_frame` 结尾），HAL 默认给 `"camera"`（F-13）；`exposure_time_us/gain_db/lost_packets` 在视觉契约里无字段承载。
- **验证结果**：未运行。**【源码事实】** 无 ROS 出口。
- **缺口 / owner / 验收**：F-05 + F-13。验收：`ros2 topic hz /camera/image_raw` 与 `camera_info` 同帧、`frame_id` 以 `_optical_frame` 结尾。

### R3 视觉前端 → 后端　【尚未接线】【F-03】

- **生产者**：`diesel_vision_frontend@ac11181` `src/detector_registry.cpp` / `dual_detector.cpp` / `pnp_solver.cpp` / `pattern_match.cpp` / `armor_pipeline.cpp`。
- **消费者**：`diesel_vision_backend@b97bed6` `include/diesel_vision_backend/observation.hpp:20-40` `struct Observation{ double stamp_s(单调秒); TargetClass; ObservationSource; Eigen::Vector3d xyz_camera; normal_camera; int armor_id=-1; bool normal_valid; double reprojection_error; double confidence; }`。
- **桥接**：无。后端 `package.xml` 只依赖 `eigen` + `diesel_platform_core`。
- **语义兼容**：不兼容。后端自建枚举（注释「与 diesel_interfaces 数值一致……I8 接入 ROS 包后本枚举删除」，`observation.hpp:10-18`）。`TargetClass`/`ObservationSource` 数值**恰好**一致（0..4 / 0..1），但**无自动对拍机制**，靠注释维持。
- **字段缺失**：契约 `Observation` 有 `corners[8]`（像素）、`yaw`、`frame_id`、`stamp`(Unix)，后端都没有（F-16）。
- **验证结果**：未运行。**【源码事实】** 无连接代码。
- **验收**：前端产出 → 后端 `Observation` 的转换函数 + 单元测试；`stamp_s` 与 `frame_id` 补齐。

### R4 视觉后端 → 世界状态消息　【尚未接线】【F-03, F-06, F-16】

- **契约**：`diesel_interfaces@9235f49` `protocol/vision.yaml`（protocol `vision` v1.0.0 `frozen`，tracks 8 / observations 32）及 `generated/msg/WorldSnapshot.msg`。
  - `stamp`：「快照生成时刻，绝对时间，Unix 纪元」；`frame_id`：「世界系帧名，通常 map」；`tracks[]`：`id uint8`（**255 保留无效**）、`target_class`、`xyz_world`（未解算填 **NaN**，**禁 0**）、`velocity_world`（**NaN=不可观测，0=静止**）、`armor_id`、`confidence [0,1]`、`age_s`、`missed_frames uint16`、`state`(TrackState)。
- **生产者**：`diesel_vision_backend@b97bed6` `include/diesel_vision_backend/world_snapshot.hpp:10-38`
  ```cpp
  struct SnapshotTrack { int armor_id{-1}; Eigen::Vector3d xyz_world; Eigen::Vector3d velocity_world; double confidence; int state; };
  struct WorldSnapshotData { double stamp_s;  // 单调秒
                             bool valid; std::vector<SnapshotTrack> tracks; };
  ```
- **桥接**：**不存在**（F-03）。
- **语义兼容**：三重不兼容 —— ①时间口径：`stamp_s` 单调秒 vs 契约 Unix 绝对时间；②字段：缺 `id`/`target_class`/`age_s`/`missed_frames`/`frame_id`；③枚举：`state` 是裸 `int`，与 `TrackState{Lost0,Detecting1,Tracking2,TempLost3}` 无映射。
- **验证结果【实测】**：`experiments/vision_contract_consumer.cpp` 的 `backend_monotonic_stamp_adapted` 一例把后端单调秒直接写成 `Time.stamp` → 年龄 **1.765e9 s** → 消费者判 `STALE`（`logs/exp_vision_contract_consumer.log`）。同一实验 16 例全部按契约正确拒绝/接受（0 failed），说明**契约本身可被严格实现**，缺的是生产者。
- **验收**：见 F-03/F-06。补 `diesel_vision_ros`；`stamp` 用 `pc_now() - steady_now()` 换算；`velocity_world` 不可观测时写 NaN（当前后端默认 `Vector3d::Zero()`，会被契约当成「静止」，属**伪有效**）。

### R5 视觉指令 → 云台执行　【需要适配】【F-06】

- **契约**：`GimbalCommand{stamp; frame_id("恒为 gimbal"); yaw(-π,π]; pitch(-π/2,π/2]; distance_m(NaN=无法测距); target_id int16(-1=无); valid bool}`。
- **生产者**：`diesel_vision_backend@b97bed6` `include/diesel_vision_backend/aim_pipeline.hpp` `WorldAimResult`（`yaw/pitch/distance` 世界系）；`freshness_policy.hpp`：`max_command_age_s 0.055`、`max_frame_age_s 0.06`、`max_attitude_gap_s 0.03`、`attitude_time_offset_s 0.0（±0.1）`。
- **消费者**：**无**。`foray_mcu` 的 RoboLink v0.2 CONTROL_SNAPSHOT 只有 `gimbal_yaw/gimbal_pitch/yaw_rate/pitch_rate`，没有「跟踪目标」语义；platform 也没有 `GimbalCommand` 的编码器。
- **桥接**：无。
- **语义兼容**：①`GimbalCommand.frame_id` 必须是 `gimbal`，而后端角度是**世界系**（`gimbal_to_world` 变换由 `AttitudeSample` 提供）——**换算责任方未定义**；②`yaw` 契约是 `(-π,π]`，而 RoboLink 的 `gimbal_yaw` 是「世界系 rad，不区分圈数」（`protocol/robolink.md §4.3`），**圈数信息在消息层就丢了**；③`valid=false` 时「链路侧必须撤销控制」的链路侧实现不存在。
- **验证结果【实测】**：`command_normal`→ACCEPTED、`command_stale`→`COMMAND_STALE`、`command_frame_wrong`(`gimbal_link`)→`COMMAND_FRAME`、`command_invalid`→`COMMAND_INVALID`（`logs/exp_vision_contract_consumer.log`）——**校验逻辑可按契约实现，但没有真实生产者/消费者**。
- **验收**：定义「世界系 → gimbal 系」的换算归属（建议后端，因它已持有 `gimbal_to_world`）；platform 增加 `GimbalCommand` → 控制快照的映射；`valid=false` 必须在 50 ms 内把云台速率清零。

### R6 定位 → 导航　【需要适配】【F-07, F-12】

- **生产者**：`diesel_localization@7f4d81a` `src/diesel_localization_ros/src/localization_node.cpp:181`（`localization/state`，QoS(10) reliable transient_local）、`:184`（`localization/map_meta`）、`:185-186`（`localization/dynamic_obstacles`）、`:782-786`（只放行 OK/DEGRADED 才发 TF `map→odom`）。
- **消费者**：`diesel_navigation@66c2e5a` `ros/nav_node.cpp:95-96` 订阅 `odom`（`nav_msgs/Odometry`，depth 10）；`nav_node.cpp:29-30` 设计取舍注释：
  > 「位姿直接吃 odom，不做 TF 树——定位模块（diesel_localization）还没接，先保证『地图 + 位姿 + 目标 → 速度指令』这条最小闭环。接定位时只换这一处。」
- **桥接**：**无**。`localization.launch.py`（`diesel_localization_bringup/launch/localization.launch.py`，65 行）默认 `config_name=sentry.yaml`、起 `map_server_node`(name=`diesel_map_server`) + `localization_node`(name=`diesel_localization`)，**无 namespace、无 remap**；`nav_node` 订阅相对名 `odom` → 若在 `/diesel/sentry` 下则听 `/diesel/sentry/odom`。
- **配置与实际接线**：仿真整链把定位放在 `/diesel/sentry`（`localization_sim.launch.py:186,196` `namespace=robot_namespace`），odom 由 Nav2 栈的 `sensor_scan_generation` 产生；实车若只有定位节点，它**不发 `odom` 消息**（只发 TF + state）。
- **语义兼容**：①`nav_node` 完全不读 `localization/state.pose_valid`（F-07）；②`odom.header.frame_id`/`stamp` 不校验（F-10，实测接受）；③`localization_state` 是 50 Hz 周期发布、与配准结果解耦（`localization_node.cpp:226-236` 四个 `create_wall_timer`），LOST 时 `pose_valid=false` 且 `confidence=0`（`:769-771`），但**下游根本没看**。
- **验证结果【实测】**：独立起 `nav_node` + 自造 odom：`--no-odom` 时 7 个阶段全部零速、`logs/nav_node_no_odom.log` 中 190 行「还缺位姿，先记下目标」；`odom.header.frame_id="odom"` 与 `odom.stamp=now+5 s` 均**被接受并产生非零 cmd_vel**（`logs/nav_experiments_all.log` case `odom_wrong_frame` / `odom_stamp_ahead`）。
- **帧/时钟责任**：TF `map→odom` 由定位发；`odom→base_footprint` 在仿真由 `loam_interface`/`sensor_scan_generation` 补（`navigation_sim.launch.py:8-10` 明说「diesel_localization 只发 map→odom，point_lio 只发 camera_init→aft_mapped，谁都不发 odom→base_footprint」），**实车责任人缺失**（F-12）。
- **验收**：`nav_node` 增加可配置 `pose_source`（odom / localization/state / TF），并在 `pose_valid=false` 或 `age_sec > lost_timeout_sec` 时进入「定位不可用」显式状态（而不是静默零速）。
- **复核**：有争议（D-5 / F-07 两端对「定位已接」的说法不一致）。

### R7 定位 → 决策　【需要适配】【F-07】

- **生产者**：同 R6 的 `localization/state`（`msg/LocalizationState.msg`：`STATE_INITIALIZING=0/OK=1/DEGRADED=2/LOST=3`、`bool pose_valid`「只有本字段为 true 时才允许消费 pose（导航/决策的唯一放行条件）」「INITIALIZING/LOST…禁止用于闭环控制（审计 B2：静默外推）」、`age_sec`、`confidence`、`source`）。
- **消费者**：`diesel_decision@63f3560` `src/ros/decision_node.cpp:582-606`：从 `PrototypeWorld.pose_x/pose_y/pose_stamp` 取位姿（`:582-592`，年龄 ≤ `max_pose_age_ms`=250 才置 `world.robot_pose`，**frame 固定写 `"map"`**）；`:596-606` 从 `target_*` 取目标；`:463-465` `world.navigation_available &= diesel_navigation_.ready(now_ms)`。
- **桥接**：**不存在**。`localization/state` → `PrototypeWorld.pose_*` 的填充没人写；`diesel_ws` 里没有这个节点。
- **语义兼容**：①决策用「源时间戳年龄」判新鲜，**不看 `pose_valid`**；②若有人把 LOST 状态的位姿继续填进 `pose_*`（因为字段里没有 `pose_valid`），决策会把 LOST 当正常（F-07）。
- **验证结果**：未运行（`localization/state` → `PrototypeWorld` 的填充方不存在）。
- **验收**：`PrototypeWorld`（或正式决策接口）加 `pose_valid`/`pose_source`；或决策改订阅 `localization/state` 并把它作为放行条件。

### R8 决策 → 导航（目标）　【尚未接线】【F-01】

- **生产者**：`diesel_decision@63f3560` `src/ros/decision_node.cpp:626-633`（`use_diesel_` 时把 `diesel_navigation_.command()` 写成 `geometry_msgs/Twist` 发到 `cmd_vel`（`:323`，depth 10））。目标本身从不离开进程：`DieselNavigationBackend::start`（`src/diesel_navigation_backend.cpp:76-92`）→ `NavEngine::set_goal`。
- **消费者**：`diesel_navigation@66c2e5a` `ros/nav_node.cpp:97-99` 订阅 `goal_pose`（`geometry_msgs/PoseStamped`，depth 1），`on_goal`（`:146-153`）只取 `pose.position.x/y` 与 yaw。
- **桥接**：无。
- **语义兼容**：`NavigationGoal{frame_id="map", x,y,yaw}`（`include/diesel/decision/navigation.hpp:14-20`）与 `PoseStamped{header.stamp, header.frame_id, pose}` **字段可映射**；但 `nav_node` 忽略 `header`（F-10），决策侧 `valid_goal` 才校验 frame（`skill_executor.cpp:65-69`：`frame_id == frame && !frame.empty() && isfinite`）。
- **验证结果【实测】**：契约消费者实验证明「目标 frame 错」在决策侧会被拒（`skill_executor.cpp:65-69`），但导航侧实测 `frame_id="odom"` 被**接受**（R10 同一份日志）——**两侧准则相反**。
- **验收**：见 F-01。目标必须带 `goal_id`（UUID），导航回传的 feedback 必须带同一个 id。
- **复核**：有争议（D-1 相关：是否已存在 ROS 侧实现——答案是不存在，主审的决策运行证据用的是 `backend=mock`）。

### R9 导航反馈 / 终态 → 决策　【尚未接线】【F-01】

- **生产者**：`diesel_navigation@66c2e5a` `ros/nav_node.cpp:174-194` `on_timer`：到达 → `RCLCPP_INFO("到达目标")` + `has_goal_=false` + 零速；失败 → `RCLCPP_ERROR("导航失败 err=%d")` + `has_goal_=false` + 零速；空闲 → 零速。三条路径**发同一种 `Twist{}`**。
- **消费者**：`diesel_decision@63f3560` `include/diesel/decision/navigation.hpp:20-26` `enum class NavigationStatus{Idle,Running,Succeeded,Failed,Canceling,Canceled}`，`DieselNavigationBackend::poll`（`src/diesel_navigation_backend.cpp:94-118`）在 `!ready(now_ms)` 时立刻 `status_ = Failed` 并清指令。
- **语义兼容**：不兼容 —— 导航侧**没有**终态消息；`Failed/Canceled` 与 `Succeeded` 在线上完全不可区分。
- **验证结果【实测】**：nav 实验里 far_goal 触发 `规划失败 err=2`（`NavError::kStartOutsideMap`），只出现在 ROS 日志；决策侧无从得知。
- **验收**：同 F-01（feedback + result 两条）。另外 `err` 数值需要一份枚举表（`include/diesel/nav/types.hpp:92-106`：kNone=0/kNoPath=1/kStartOutsideMap=2/kGoalInLethal=3/kProgressStalled=4/kRecoveryExhausted=5/kInvalidInput=6）挂进契约。

### R10 决策 → 底盘（cmd_vel → MCU 控制快照）　【需要适配】【F-08, F-09, D-5】

- **生产者**：`diesel_decision@63f3560` `src/ros/decision_node.cpp:323`（`cmd_vel` Twist depth 10）+ `:626-633`。
- **消费者（仿真）**：`diesel_simulation@d5f2145` `src/diesel_sim_mcu/src/sim_mcu_bridge.cpp`：`:42 MODE_AUTO_NAV = 2U`、`:135-147 snapshot()`、`:155-161 firmware_confirms()`、`:195` 仅 Active 才 `queue_control`、`:200-205` 判据通过才 `publish_body`。`mcu_bridge.launch.py` 默认 `cmd_vel_topic=/diesel/sentry/cmd_vel`。
- **消费者（实车）**：`foray_mcu@1ab53a9` 的 CONTROL_SNAPSHOT 解码（见 R11）。
- **配置与实际接线**：决策默认 `backend: mock`（`config/decision.yaml:3`）→ **默认根本不起导航引擎，也不发 `cmd_vel`**；即便 `backend:=diesel`，`decision.launch.py` 无 namespace → 发到根 `/cmd_vel`，桥订阅 `/diesel/sentry/cmd_vel`（D-5）。Nav2（仿真）同样发 `/diesel/sentry/cmd_vel`，与决策**争用同一话题**。
- **语义兼容**：①`mode=2` 错位（F-08）；②决策的 `DieselNavigationBackend` 从未拿到地图（`decision_node.cpp:326` 订阅了 `map` 但无消费者，引擎 `ready()` 恒 false，F-09）；③`cmd_vel` 是 `base_link` 平面速度，MCU 侧要的是 `chassis_vx/vy/wz`（`protocol/robolink.md §4.3`）——单位一致（m/s、rad/s），但**坐标系 base_link vs 底盘前向**无显式约定。
- **验证结果【实测】**：导航引擎侧实测最大线速度 0.60 m/s、0 条 NaN/Inf 指令（`logs/nav_experiments_all.log`），说明引擎本身安全；但 `cmd_vel` 到 MCU 这一段未做运行时验证。
- **验收**：`MODE_AUTO_NAV` 改 1；明确 `/cmd_vel` 归属（建议：导航/决策统一在 `/diesel/sentry` 下，底盘桥订阅同一相对名）；F-09 修好后补 `backend:=diesel` 的端到端 smoke。
- **复核**：有争议（D-5）。

### R11 platform link ↔ MCU（RoboLink 控制下行）　【需要适配】【F-02, F-11, F-14】

- **设计契约及版本**：`diesel_interfaces@9235f49` `protocol/robolink.md` v0.2（帧层 14 B 头：`0xD3 0x91` / Version `0x02` / Flags(bit0 ACK, bit1 KEEPALIVE) / Length[18,512] / Frame Seq u16 / Timestamp u32 µs / Slot Count / Reserved=0 / CRC-32 ISO-HDLC）。
- **生产者**：`diesel_platform@403f408` `src/diesel_platform_core/src/link/robolink_codec.cpp`：`kControlPayloadSize = 48`（`:20`）、`control_subsystem_floats_finite`（`:113-122`，**只校验 flags 位启用的 vx/vy/wz 与 yaw/pitch，不校验 yaw_rate/pitch_rate/friction/feeder**）、`control_body_valid`（`:124-132`，拒保留 flags 位与 `offset 46 != 0`）、`encode_control_snapshot_payload`（`:333-365`，`:356 append_u16(0)` 写 reserved@46）。`robolink_host_link.cpp`：`kLinkTimeoutMs 500`、`kHeartbeatMs 20`、HELLO 退避 500→5000 ms、`kHostCapabilities` 不含 0x20、非 HELLO 帧 `slot.sequence = 0`；`set_control_enabled` 在 `NDEBUG` 下恒 false（【源码事实】生产构建没有放行路径）。
- **消费者**：`foray_mcu@1ab53a9` `src/middleware/robolink/`：`wire.cpp:24` 注册表 `{CONTROL_SNAPSHOT, LATEST_ONLY, 48U, PC_TO_MCU}`；`messages.hpp:29-31`：`CONTROL_SNAPSHOT_CORE_SIZE{48U}`（「旧端（没有角加速度）的最小长度」）+ `CONTROL_SNAPSHOT_SIZE{56U}`（「本端编码的长度：核心 + 两个角加速度」）；`messages.cpp:290-320 decode_control_snapshot`：`:292` **按 `CORE_SIZE`(48) 判断最小长度**、`:301` `if ((flags & ~KNOWN) != 0U || get_u16(payload+46) != 0U) return false;`、`:317` `if (length >= CONTROL_SNAPSHOT_SIZE) has_gimbal_acceleration = true;`；`read_subsystem`（`:40-54`）对**启用子系统的每一个浮点**要求 `isfinite`；`encode_control_snapshot`（`:145-172`）把两个 `f32` 写在 `p+48/p+52`；`session.cpp:117-130` 只在 READY/ACTIVE 收，收后 `state_=ACTIVE`。
- **语义兼容性**：**下行 wire 层可连通**（48 B 是双端都认可的 core 长度，`reserved@46=0` 双端一致）。三处需要注意（F-02，已从「阻断」降级）：①platform 不发 56 B，故 `has_gimbal_acceleration` 恒 false、云台前馈缺失；②固件 `wire.cpp:24` 写的是字面量 `48U` 而非 `CONTROL_SNAPSHOT_CORE_SIZE`，改 core 尺寸会漂移；③**两端对「启用子系统浮点是否必须有限」的定义不同**：platform 只查 5 个字段，固件查被启用子系统的全部字段 → NaN 的 `yaw_rate`/`friction_rads` 会**整帧被固件丢弃**而 platform 认为已发出。
- **枚举/单位**：`mode` 0..7 双端一致（platform `mode>7` 校验 + `link_types` 同名枚举）；`safety_state` 0..3 双端一致；`validity_hint_ms ∈ [0,50]` 双端一致（platform `std::min(..,50)`，固件 `min(..,50)`）；全部小端 IEEE754。
- **版本号 / HELLO**：`proto_ver_major=2` 双端一致；固件 `decode_hello`（`messages.cpp:196-214`）**不校验 major**，只在 `session.cpp:172-190` 用 `hello.proto_ver_major < VERSION` 拒绝；platform `encode_hello_payload`（`robolink_codec.cpp:443-466`）要求 `max_frame_bytes ∈ [96,512]`，与固件 `MAX_FRAME_SIZE=512` 一致。
- **离线兼容性**：robolink.md §9「双端上线：从未上线，无兼容性负担」；platform 侧 `set_control_enabled` 在 `NDEBUG` 下恒 false → **当前发布构建永远发不出控制帧**（需编译期放行）。
- **验证结果**：离线**未做**十六进制对拍（本工作流只能单向读固件源码，见 F-14/F-15）。**【源码事实】+【复核】**：初版误判「48 vs 56 必断」，复读 `messages.cpp:292` 后推翻，见争议项 D-6。
- **验收**：见 F-02/F-11/F-14。最小验证：在 `work/iface_firmware` 编译 `foray_mcu/host_sim`，用 platform 的 `encode_control_snapshot_payload` 输出喂给固件 `decode_control_snapshot`，断言 48 B → true 且 `has_gimbal_acceleration==false`、56 B → true 且 `==true`；再用 NaN 的 `yaw_rate` 复现两端分歧。

### R12 MCU → platform（SYSTEM_STATUS / GIMBAL_ATTITUDE 上行）　【需要适配】【F-11】

- **生产者**：`foray_mcu@1ab53a9` `app/pc_link/pc_link.cpp:85` `session_.set_status(robolink::Session::StatusContent{});`（**全零**，全仓唯一 `set_status`；注释「第一版固定值」）；`session.cpp:260-300` 组帧（握手帧 = HELLO_ACK + 本端 HELLO；诊断尾部每 1 s；姿态单独一帧）；`session.hpp:85-88` CAPABILITIES 含 0x30，`:141 peer_accepts_attitude`。
- **消费者**：`diesel_platform@403f408` `link/robolink_host_link.cpp` STATUS 分支（`:286-310`）：`safety_state==1` 才 Ready→Active，Active 期间 `safety_state!=1` 立刻退回 Ready；`robolink_codec.cpp:398-425 decode_system_status_payload`（`mode>7→6`、`control_source>4→0`、`safety_state=data[6]<=3?data[6]:2`）。
- **语义不兼容（这是真断点）**：固件 `safety_state=0`（=「未收快照」）→ **platform 永远进不了 Active** → `queue_control` 被 `state==Active` 挡住。这是「48 vs 56」被推翻后剩下的、真正阻断实车控制链路的一条（F-11）。`link_state` 由 session 填（不是死值），`last_rx_control_seq` 由 session 填；`last_accepted/last_applied/control_msg_age_ms` 全死值。
- **验证结果**：无真机；仿真里 `sim_mcu_bridge` 用自己的 mock Session 填 `link_state=3`，**绕过了整条 platform 判据**（F-08）。
- **验收**：固件把 `arbiter` 的 `SafetyState`/`Mode`/`last_rx_control_seq` 填进 `set_status`；platform 加「`safety_state` 恒 0 超 N 秒 → 诊断 WARN」；CI 加一个 host_sim 假进程对 platform link 做回环。

### R13 lower_link 规范 → 生成物　【源码对齐待跑】【F-04, F-17】

- **契约**：`diesel_interfaces@9235f49` `protocol/lower_link.yaml`（v0.1.0 `draft`，`messages: []`，第 46 行；只有 22-28 行的注释模板）、`protocol/lower_link.md`（ID 分段 0x00-0x0F 上→下、0x10-0x1F 下→上、0x70-0x7F 链路管理；每条消息必带 `stamp`(time)；云台「yaw 左正、pitch 下正」；小端/IEEE754/pack(1)/禁变长）。
- **生产者（生成器）**：`scripts/gen_lower_link.py`（输出「生成 generated/lower_link.hpp」「生成 generated/message_table.md」）。
- **消费者（生成物）**：`generated/lower_link.hpp` —— `enum class MsgId : uint8_t {};`（**空**）、`expected_payload_size(MsgId) { return 0; }`；`generated/message_table.md` 只有表头。
- **验证结果【实测】**：把仓 rsync 到 `work/iface_lowerlink` 重跑 `python3 scripts/gen_lower_link.py` → diff **LOWERLINK_SYNC_OK / MSGTABLE_SYNC_OK**（生成器行为正确，缺的是内容）。脚本**不支持 `--check`**，需重生成后 `git diff --no-index`。
- **验收**：算法组 + 电控组填 `lower_link.yaml`；每个 ID 一条 golden bytes 测试；生成器加 `--check` 供 CI。

### R14 vision 规范 → 生成物　【源码对齐待跑】【F-04, F-16】

- **生产者**：`scripts/gen_vision.py`（输出「generated 5 messages from …/protocol/vision.yaml」）。
- **消费者**：`generated/vision.hpp`、`generated/vision_table.md`、`generated/msg/{GimbalCommand,Observation,ObservationArray,TrackedTarget,WorldSnapshot}.msg`。
- **验证结果【实测】**：重生成 diff → **VISION_SYNC_OK**（同步）。但 `msg/*.msg` 中 `target_class`/`source`/`state` 三个字段写成**枚举类型名**，rosidl **不接受** —— 实测必须在最小 rosidl 包里改成 `uint8` 才能 `colcon build`（见 `experiments/README.md`）。因此这些 `.msg` 目前**不是合法 ROS 消息定义**。
- **验收**：生成器输出 `uint8` + 枚举注释；或生成 `msg/` 时把枚举展开成常量；给 `diesel_interfaces` 加 `package.xml`/`CMakeLists.txt` 后用 `ros2 interface show` 验证。

### R15 裁判系统 → 决策　【尚未接线】【F-15, integration.md #6】

- **生产者**：无。`foray_mcu_controller@a2cfd16`（2026-10-22 最后提交）目录 `Application/{Entry,Imu,Module,Task}`、`Libraries/{dji,sbus}`，**`Libraries/Protocol` 下无 robolink、也无裁判解析**。
- **消费者**：`diesel_decision@63f3560` `PrototypeWorld` 里的 `match_phase/hp_ratio/ammo/score_*/buff_*/rfid_*` 等字段由 `diesel_mock_world` 填（`scripts/mock_world.py`），真实来源为空。
- **契约**：`integration.md` §M1 #6「P0 给 platform：裁判串口解析器」未实现。
- **验证结果**：未运行（无来源）。
- **验收**：`diesel_platform` 增加裁判 UART HAL（`foray_mcu_controller` 侧的裁判串口在 MCU 上，实际是 MCU→PC 的上行）；`PrototypeWorld.status_stamp/status_valid` 已有时间戳字段，可承载新鲜度。

### R16 RoboLink 解码 → 固件仲裁　【源码对齐待跑】【F-11】

- **生产者**：`foray_mcu@1ab53a9` `app/pc_link/pc_link.cpp:17-38 to_topic()` → `topics::pc_link::Control`；`:101-107 publish`。
- **消费者**：`app/command/arbiter.cpp:210` `topic::Subscriber<topics::pc_link::Control> control_`；`:242-246` 收后 `control_received_us_ = now`（**用本地接收时刻判新鲜，不用消息里的时间**）；`:300-317` `pc_target_valid` 要求 `has_control && (flags & GIMBAL) && !ESTOP`；`:185` `estop = flags & 0x0008`；`:341` 发 `topics::safety::Stop`。
- **语义**：与 `protocol/robolink.md` 一致（flags 位语义、ESTOP 位）。**但受 F-02 影响，`decode_control_snapshot` 永远返回 false，这条链路实际不会触发。**
- **验证结果**：未运行（固件需交叉编译/host_sim）。**【源码事实】** 依赖 F-02 修复。
- **验收**：修 F-02 后，用 `app/host_sim/main.cpp`（Config `{{0U,1U,0U}, 0U, 0U, 20U, 5000U, 1000000U, 500000U, 8U}`，`:33`）跑一次「收快照 → 仲裁 → 出指令」的回环。

### R17 底盘指令 → 执行（安全闸）　【需要适配】【F-11】

- **生产者（裁决输出）**：`foray_mcu@1ab53a9` `app/command/arbiter.cpp:300-341`。
- **安全闸**：`app/actuator/safety_gate.cpp:40-60`——以 `topics::safety::Stop` 超时（`stop_timeout_us`）或 `stop=true` 锁存。
- **消费者（电机/云台驱动）**：`Libraries/dji`（控制器仓）。**【源码事实】** 本工作流未读电机实装。
- **语义**：仲裁用**本地接收时刻**判失效（`:242-246`），而消息里存在 `validity_hint_ms`（platform 发 `min(hint,50)`）。两者对「指令多旧算失效」的判定不共享同一基准——平台若在快照里写 hint，固件不读。
- **验证结果**：未运行。【推断】。
- **验收**：明确 `validity_hint_ms` 的消费者与生效条件（当前固件只把它写进解码结果，仲裁不读）。

### R18 仿真 ↔ 实机应用边界　【需要适配】【F-08】

- **设计契约**：`diesel_simulation` 应有与实机相同的应用边界（同一 `diesel_platform` link、同一固件）。
- **实际**：`diesel_simulation@d5f2145` `src/diesel_simulation_bringup/launch/simulation.launch.py:152-203 _mcu_link_actions`：`mcu_link:=true` 才起 `virtual_cdc.py`（`ExecuteProcess`）+ `sim_mcu_bridge`；`:433-441` `mcu_firmware` 默认 `""`，注释「`foray_mcu` 仓，用 `mcu_firmware:=<firmware_sim 绝对路径>` 才代起」。**默认链路：决策/Nav2 → `cmd_vel` → `sim_mcu_bridge` 自带 mock Session → 底盘插件**，完全不经过 `diesel_platform` 的 link 层，也不经过 `foray_mcu`。
- **与实机的差异**：①`mode=2` 错位（`:42`）；②`firmware_confirms()` 不看 `safety_state`（`:155-161`）；③`VALIDITY_HINT_MS 50`、`COMMAND_TIMEOUT_MS 500` 是硬编码副本，与 platform/固件的常量各自维护；④`mcu_bridge.launch.py` 的 `cmd_vel_topic` 默认 `/diesel/sentry/cmd_vel`、`gz_topic` `/model/diesel_sim_robot/cmd_vel`（底盘执行由仿真侧顶替，`sim_mcu_bridge.cpp` 头注释「固件目前没有 chassis 能力」）。
- **验证结果**：未运行（需构建流产出 `firmware_sim`，见交叉确认 #4）。
- **验收**：`mcu_firmware` 默认指向构建流产出的 `firmware_sim`；`sim_mcu_bridge` 至少在「真固件路径」下做一次对照；`MODE_AUTO_NAV` 改 1。
- **复核**：有争议（D-3）。

### R19 Nav2（仿真）→ 底盘　【源码对齐待跑】【D-5】

- **生产者**：Nav2 stock `navigation_launch.py`（`PushRosNamespace("/diesel/sentry")`，`navigation_sim.launch.py:194`）。
- **桥接**：`diesel_simulation@d5f2145` `config/bridge.yaml` 的 `cmd_vel` 条目：`ros_topic /diesel/sentry/cmd_vel`、`ros2gz required:true`。
- **消费者**：`diesel_sim_mcu`（同时订阅同一话题，D-5 争用）。
- **语义**：`geometry_msgs/Twist` → gz `Twist`，单位一致；按 `use_sim_time` 走 `/clock`。
- **验证结果**：未运行（需整栈仿真）。
- **验收**：与决策同时在线时只允许一方发 `cmd_vel`（或决策只在 Nav2 不跑时启用）。

### R20 定位节点 → TF 树　【源码对齐待跑】【F-12】

- **生产者**：`diesel_localization@7f4d81a` `src/localization_node.cpp:782-786`（只有 OK/DEGRADED 才发 TF）；`:660-676` LOST 粘滞（只有人工重定位 `reset` 才重新接受配准）；`tf_rate_hz 20`。
- **契约**：REP-105，`map→odom` 由定位发；`odom→base_footprint` **无人发**（仿真靠 `loam_interface`/`sensor_scan_generation`，`navigation_sim.launch.py:8-10`）。
- **验证结果**：未运行。**【源码事实】** `plan.md:217-230`：point_lio 硬编码 `body` 帧、只发 `camera_init→aft_mapped`；仿真只发 `base_footprint→front_mid360`，靠补 `base_footprint→body` 恒等静态 TF 才对上；**实车链同样缺这条父级**。
- **验收**：`diesel_robots@3311fe5`（仓里**只有 6 个 md，没有 launch/config**）必须产出完整 URDF/静态 TF：`base_footprint→body`、`base_footprint→front_mid360`、`base_footprint→camera_optical`；并指定 `odom→base_footprint` 的发包方。

### R21 定位 → 决策（地图元数据）　【源码对齐待跑】

- **生产者**：`localization_node.cpp:184` `localization/map_meta`（QoS(1) reliable transient_local）。
- **消费者**：无。决策侧地图来自 Nav2 的 `/map`（`decision_node.cpp:326`，且未被使用，F-09）。
- **验收**：明确 `map_meta` 是否服务决策（地图版本/分辨率/原点），否则删除或标注「预留」。

### R22 决策 ← 地图　【尚未接线】【F-09】

- **消费者**：`diesel_decision@63f3560` `src/ros/decision_node.cpp:326` 订阅 `map`（`nav_msgs/OccupancyGrid`，transient_local reliable）。
- **生产者**：实机上没人发 `/map`（定位不发地图，`diesel_map_server` 在 `localization.launch.py` 里起，但需要 `map_manifest`）；仿真里 `map_server` 在**根**命名空间（D60）；决策通常在 `/diesel/sentry` 下。
- **语义**：即便收到，`NavEngine` 需要 `CostmapView`，代码里没有 `OccupancyGrid → CostmapView` 的转换（`nav_node.cpp` 里有一份实现，见 R10 备注：`<-1 → kCostUnknown(253)`、`>=65 → kCostLethal(255)`、其余 `kCostFree(1)`，**丢掉 0~64 梯度与膨胀层**）。`DieselNavigationBackend::ready()` 恒 false。
- **验收**：抽出一份共享的 `OccupancyGrid→CostmapView`（放 `diesel_navigation` 或新建 `diesel_nav_ros`），统一 3 档压缩；决策在 `/diesel/sentry` 下能拿到 `map`。

### R23 视觉 → 决策（世界状态）　【尚未接线】【F-03】

- **生产者**：`diesel_vision_backend@b97bed6`（无 ROS 出口）。
- **消费者**：`diesel_decision@63f3560` `PrototypeWorld.target_*`/`enemy_visible`/`enemy_confirmed`（由 `diesel_mock_world` 填）。
- **契约冲突**：决策的 `PrototypeWorld` 与 `diesel_interfaces/msg/WorldSnapshot` **同名不同物**；`target_*` 的 `target_frame` 由决策方给，但 `_valid_goal` 只认 `goal_frame`（`decision_node.cpp:238` 默认 `map`）——目标坐标系与决策自身坐标系的绑定关系没有契约。
- **验收**：见 F-01/F-03；决定「决策吃 `WorldSnapshot` 还是吃自己的 `PrototypeWorld`」，二者只留一个。

### R24 X5 机间共享（AllyShared 态势）　【尚未接线】【F-03】

- **契约**：`diesel_interfaces@9235f49` `protocol/vision.yaml` 有 `ObservationSource::AllyShared = 1`（doc：来自友机共享的观测）。
- **实现**：`diesel_vision_backend@b97bed6` `observation.hpp:12` 有同名枚举；**没有任何生产者会写 `AllyShared`**（全仓 grep 无赋值点）。X5（RoboMaster 的机间通信模块）在三个仓里都没有出现。
- **验收**：定义 X5 → ROS 的桥（`diesel_platform` 还是新仓待定），并规定 `ObservationSource` 的信任级别（友机观测是否允许直接进 `WorldSnapshot`）。

---

## 三、横切：健康与诊断（X1）

| 项 | 状态 | 证据 |
|---|---|---|
| HAL 设备状态机 | 已实现 | `diesel_platform@403f408` `hal::DeviceState`；dev 头 `6813659` 修了 `kStreaming` 竞态（`hikvision/camera.cpp`：`state_.store(kStreaming)` 挪到起线程之前） |
| 定位健康 | 已实现，**无消费者** | `LocalizationState` 四态 + `pose_valid`（`msg/LocalizationState.msg`）+ `localization_node.cpp:660-676,769-771,782-786`；但 nav/decision 均未订阅（F-07） |
| 链路诊断 | 部分 | platform `decode_system_status_payload` 可解 52 B 全帧诊断（`robolink_codec.cpp:398-425`）；固件不填（F-11） |
| 固件故障位 | 未实现 | `fault_flags` 字段存在（robolink.md §4.2 `:24-27`），`pc_link.cpp:85` 全零 |
| 决策侧世界健康 | 已实现 | `PrototypeWorld.valid/status_valid/hp_ratio…` 各有独立 `*_valid`/`*_stamp`（`src/ros/decision_node.cpp:438-465`） |
| 跨时钟 | 已实现（决策）/未实现（视觉） | 决策用 `get_clock()->now()` 算源时刻年龄、`steady_ms()` 记接收时刻（`decision_node.cpp:438-446,585-592`）；视觉 `stamp_s` 单调秒（F-06） |

---

## 四、导航 Action 生命周期（任务项 3）

> 结论：**契约要求的 Action 生命周期在代码里不存在**，只有 `MockNavigation` 上的等价状态机 + `SkillExecutor` 的软件超时。以下逐项对照。

| 生命周期事件 | 契约要求（`integration.md` §导航） | 实际实现（`diesel_decision@63f3560`） | 证据 | 判定 |
|---|---|---|---|---|
| 发目标 | 带任务句柄；旧目标迟到反馈必须被隔离 | `MockNavigation::start` 在 `busy`（Running/Canceling）时返回 false；无句柄，靠「一次只跑一个」 | `mock_navigation.cpp` start；`navigation.hpp:24-32` doc「后端负责目标标识与迟到反馈隔离」 | 部分（仅 mock） |
| 换目标 | 平滑换目标，不得先停车 | `pursuit_replan_distance_m` 达阈值 → `p.stop()`（haltTree + request_cancel）再起新目标 —— **先取消再起**，不是平滑 | `skill_executor.cpp` tick 中的 replan 分支 | 未实现 |
| feedback 过期 | 迟到 feedback 必须丢弃 | 无 timestamp 的 feedback；`poll(now_ms)` 单调 `now_ms` 即可，`now_ms <= last_poll_ms_` 直接跳过（`diesel_navigation_backend.cpp:97`） | 同上 | 部分 |
| 取消 | 取消必须有终态反馈 | `NavigateToGoal::onHalted → request_cancel()`；`cancel_expired()` = `now-cancel_started >= cancel_timeout_ms` → FAILURE；取消超时 → `Failed "cancel_timeout"`；等待中 → `Canceling "waiting_for_cancel"` | `skill_executor.cpp:46-62,503-577` | 实现（mock） |
| 终态 | Succeeded/Failed/Canceled 三态可区分 | `NavigationStatus` 五态齐全；`MockNavigation::poll` 在 Canceling+超时 → Canceled、Running+到时长 → Succeeded/Failed | `navigation.hpp:20-26`；`mock_navigation.cpp` poll | 实现（mock） |
| 总超时 | — | `navigation_timeout_ms` 到 → `timing_out_=true` + `request_cancel()`，下一 tick 若无终态则 FAILURE | `skill_executor.cpp:503-577` | 实现 |
| 定位失效 | nav 与 decision 都不得继续行驶 | 决策：`DieselNavigationBackend::poll` 在 `!ready()` 时**立刻** `status_=Failed` + `command_={}`（`diesel_navigation_backend.cpp:94-110`），注释「没有新鲜位姿或时钟倒退时立即归零，禁止沿旧指令行驶」；导航：`on_timer` 里 `has_pose_` 为真就继续用**旧位姿**算（`nav_node.cpp:174-194`），**没有超时判定** | 两端源码 | **两侧不一致** |

**定位失效时的两端行为对照（源码 + 实测）**

| 情形 | 决策（`backend=diesel`） | 导航 `nav_node` |
|---|---|---|
| `odom` 停发（**发过再断**） | `ready()` 依赖 `pose_ms_` 年龄 ≤ `max_pose_age_ms`(250) → `Failed` + 零速 | `has_pose_` 一旦为真永不复位 → **继续用最后一帧位姿**，20 Hz 持续发速度 |

**实测（`odom_stops`，2026-12-08 13:19 重跑）**：`experiments/run_nav_experiments.sh` 的 `odom_stops` case 让 `nav_pose_emitter.py` 先正常发 odom、`--stop-after 12.0` 后彻底停发。

| 证据 | 内容 | 文件 |
|---|---|---|
| 注入 | `[WARN] nav_pose_emitter: 定位失效注入：停止发布 odom（t=12.00s），之后 nav_node 仍按旧位姿行驶`（墙钟 `1796707119.51`；发射器随后因 SIGINT 退出，退出栈见 `logs/emitter_odom_stops.log`，不影响结论） | `logs/emitter_odom_stops.log` |
| 断流后仍在规划 | `nav_node` 日志跨度 `1796707105.52 → 1796707158.46`（53 s）；t=12 s 之后仍持续打出「规划成功：3 个路径点」，直到 t≈31.6 s 才出现唯一一条 `[ERROR] 导航失败 err=5`（随后其余目标阶段照旧出非零速度） | `logs/nav_node_odom_stops.log:462` |
| 断流后仍有非零 `cmd_vel` | 断流之后的 4 个目标阶段 `frame_wrong` 60/60、`stamp_zero` 48/60、`stamp_backward` 37/60、`nan_yaw_pose` 58/60 帧非零（各阶段 60 帧 @20 Hz = 3 s），`max_v` 0.60 m/s | `logs/nav_experiments_all.log` case `odom_stops` |
| 物理量 | 从停发（t=12.00 s）到本次测量窗口末尾（约 t=38 s，取最保守的窗口下界 13 s 计）**带过期位姿行驶 ≥ 13 s 且期间无任何「定位失效」上报**；`stamp_zero` 阶段的最迟一帧已到 t≈31 s，此时位姿年龄 ≥ 19 s | 由上面两条时间戳推出【推断】 |

> 判读：**odom 断流后导航不会停车，会带着停发前的位姿继续指挥底盘**。注意「带旧位姿重规划出路径」本身不矛盾（位姿是常量、目标不变 → 同一路径），恰恰是问题所在——它**看起来完全正常**。整轮 `NaN/Inf` 指令数为 0（`isfinite` 守卫有效），所以危险不是 NaN 而是「过期位姿被静默沿用」。
>
> 口径说明：`contract_findings.md` F-18 早期写作「实测 41 s / 89/120 帧」，来自 13:19 之前的同脚本运行、其 `logs/` 已被本次重跑覆盖，**帧计数不再可对账**；可复现的结论是上表的「≥13 s 无失效上报、断流后 4 个阶段仍出非零速度」。

（`no_odom` case 因为从未收到过 odom 而全程零速，不能代表真实失效场景；但 `logs/nav_node_no_odom.log` 中 190 行「还缺位姿，先记下目标」说明它在 `replan()` 里会被 `has_map_||has_pose_` 拦下——这条路径是安全的。）
| `odom` 时间倒退 | `now_ms <= last_poll_ms_` 跳过（`:97`）；`set_pose` 里 `ready()` 要求 `now_ms >= pose_ms_` | 完全不读 stamp（F-10），实测倒退 10 s 无害也无感 |
| 位姿 NaN | `set_pose` 要求有限（`diesel_navigation_backend.cpp:59-68`） | `nav_engine.cpp:326-329` 的 `isfinite` 守卫挡住，实测 0 条 NaN 指令，**但注释说 NaN 位姿会被 `reached()` 判成「到了」** |
| 定位 LOST | 不知道（不订阅 `localization/state`，F-07） | 不知道（不订阅） |

**这是整机安全性上最值得补的一条**：`nav_node` 的「位姿只进不出」意味着**定位模块挂了之后导航会带着旧位姿无限期继续指挥底盘**——已由上表 `odom_stops` 实测证实（12 s 断流后仍持续输出非零速度、持续重规划）。

**最小复现命令**

```bash
# 依赖：work/iface_nav_build_ws 已构建 diesel_navigation@66c2e5a
source /opt/ros/humble/setup.bash
NAV=work/iface_nav_build_ws/install/diesel_navigation/lib/diesel_navigation/nav_node
$NAV &                                              # 端子 1
python3 experiments/nav_pose_emitter.py --stop-after 12 &   # 端子 2：12 s 后停发 odom
ros2 topic echo /cmd_vel --field linear.x &          # 端子 3：t>12 s 仍看到非零
python3 experiments/nav_goal_producer.py             # 端子 4
# 一键版：experiments/run_nav_experiments.sh 的 odom_stops case
```

判定标准：停止发 odom 后 250 ms 内 `cmd_vel` 应归零并上报「定位失效」；当前实测 **≥13 s 仍非零且从不上报** → **不通过**。

---

## 五、交叉复核说明（任务项 5）

| 关键结论 | 复核方式 | 结果 |
|---|---|---|
| 决策→导航无 ROS 接口 | 决策侧读 `navigation.hpp` + 导航侧读 `nav_node.cpp` 订阅表 | **双端一致**（都确认只有进程内接口） |
| CONTROL_SNAPSHOT 48 vs 56 | platform 读 `robolink_codec.cpp:20,104,124-132`；固件读 `messages.hpp:29-31` + `messages.cpp:292,301` + `wire.cpp:24` | **初版结论被推翻**（D-6）：48 是双端认可的 core 长度，可连通；剩下的分歧是「启用子系统浮点是否必须有限」 |
| safety_state 恒 0 导致永不 Active | 固件读 `pc_link.cpp:85`（唯一 `set_status`）；platform 读 `robolink_host_link.cpp` STATUS 分支 | **双端一致** |
| 视觉世界状态无 ROS 生产者 | 视觉读 `package.xml` 与 `world_snapshot.hpp`；interfaces 读 `vision.yaml` | **双端一致** |
| 导航不校验 frame/stamp | 导航读 `nav_node.cpp:136-153`；**实测** 4 组输入 | **一致 + 实测** |
| 决策节点不可构建 | — | **有争议**（D-1，已按主审证据修正为「缺 BT v4 依赖」） |
| 仿真是否代表实机 | 仿真读 `simulation.launch.py:152-203,433-441` + `sim_mcu_bridge.cpp`；固件读 `host_sim/main.cpp` | **有争议**（D-3） |
| `/cmd_vel` 归属 | 决策/导航侧 `decision.launch.py` 无 namespace；仿真侧 `mcu_bridge.launch.py` 订阅 `/diesel/sentry/cmd_vel` | **有争议**（D-5） |

**SHA 组合一致性**：本矩阵所有「已接线且验过 / 需要适配」的行都在 `.repos` 组合（`interfaces@9235f49` + `platform@403f408` + `localization@7f4d81a` + `navigation@66c2e5a` + `vision_backend@b97bed6` + `simulation@d5f2145`）内取证；涉及决策的行同时标注 `decision@63f3560`（dev 头，`.repos` 里是 `490fde0` 纯文档，无代码可读）。dev 头与基线的差异已核实为**接口无关**：platform `403f408→6813659` 只改 `hikvision/camera.cpp` 的竞态与对应测试；localization `7f4d81a→ec3da24` 只改 `CMakeLists.txt` 与测试文件，运行代码零差异。
---

## 六、阻断整机的前 5 条断链（按阻断力排序）

排序依据：先去「整机根本跑不起来」，再去「跑起来但语义错」，最后去「跑得起来但没人看得见」。每条给两端归属与**可执行验收命令**（均在 `work/baseline_dev` / `work/dev_head` 只读取证组合下可跑，命令前先 `source /opt/ros/humble/setup.bash`）。

| 排名 | 断链 | 两端归属 | 为什么阻断 | 验收命令（通过判据） |
|---|---|---|---|---|
| **1** | **决策 → 导航没有任何跨进程接口**（F-01 / R8 R9）：决策侧只有进程内 `DieselNavigationBackend`（`diesel_decision@63f3560` `include/diesel/decision/navigation.hpp:20-32`、`src/diesel_navigation_backend.cpp:94-118`），导航侧只有 `goal_pose` 订阅 + `cmd_vel` 发布（`diesel_navigation@66c2e5a` `ros/nav_node.cpp:88-99,146-171`），没有 Action、没有 target UUID、没有到达/失败/取消终态话题 | 决策（owner：决策组）+ 导航（owner：导航组），契约由 interfaces 冻结 | 决策层的「目标执行」技能无论选哪个后端，`backend=mock` 是假导航、`backend=diesel` 是进程内引擎，**两者都到不了 `nav_node`**；映射到整机上就是「决策算出的目标车永远不知道」 | 见下「验收命令 A」 |
| **2** | **实车没有任何进程把 platform 的 RoboLink 主机链路挂起来**（**F-05b** / R10 R11 R12）：`RoboLinkHostLink` 全仓唯一实例在仿真 `diesel_simulation@d5f2145` `src/diesel_sim_mcu/src/sim_mcu_bridge.cpp:261`；`diesel_platform@403f408` 自身零 ROS（`grep -r rclcpp src` 无命中）、无 node、无 launch；`diesel_robots@3311fe5` 无 `package.xml`/launch/源码；而**唯一的通信路径**（`sim_mcu_bridge.cpp:100-175`）已经把「ROS `cmd_vel` ⇄ RoboLink CONTROL_SNAPSHOT / SYSTEM_STATUS」的实现写死在仿真包内 | platform（owner：platform link 组）+ 装配根 `diesel_robots`（owner：机器人集成组） | 装配根缺失意味着「上位机软件」在真车上**没有入口**：没有任何一个 launch 能同时起定位、导航、视觉、决策与链路桥；RoboLink 的唯一可用桥还是仿真专用、且在 #3 处语义错 | 见下「验收命令 B」 |
| **3** | **上行状态死值让 RoboLink 永远进不了 Active**（F-11 / R12，叠加 F-08 / R10）：固件 `foray_mcu@1ab53a9` `app/pc_link/pc_link.cpp:85` 把 `SYSTEM_STATUS` 恒填默认值（`safety_state=0 NO_SNAPSHOT`、`last_accepted/applied=0`、`control_msg_age_ms=0xFFFF`），platform `robolink_host_link.cpp:308-315` 只在 `safety_state==1` 时进/留在 Active，`queue_control` 又被 `state==Active` 挡住；与此同时 `sim_mcu_bridge.cpp:155-165` 的 `firmware_confirms()` 用 `last_rx_control_seq>0` 绕开了同一个死字段，**于是仿真绿灯、真车永红** | 固件（owner：电控）+ platform link（owner：platform link 组）；仿真桥（owner：仿真组） | 这是「跑得起来但一条控制都下不去」的典型：Active 永不成立 → `queue_control` 从不执行 → 底盘/云台收不到任何 PC 指令，而仿真里因为 mock 桥绕开了它，**测试永远发现不了** | 见下「验收命令 C」 |
| **4** | **定位与决策之间没有契约**（F-07 / R6 R7，叠加 F-12 R20）：`diesel_localization@7f4d81a` 发 `localization/state`（含 `pose_valid`，「导航/决策的唯一放行条件」，`msg/LocalizationState.msg:20-24`）与 `map→odom` TF，**零消费者**；导航只订 `odom`（`nav_node.cpp:95-96`）、决策只订 `odom`+`map`（`decision_node.cpp:326,374`），**两边都不订 `localization/state`、都不查 TF**；且定位自身在仿真里因 point_lio 无 `/aft_mapped_to_init` 而**整轮没有发出 `map→odom`**（`evidence/build/build_matrix.md:300-325`，`tf2_echo map odom` → `Invalid frame ID "map"`） | 定位（owner：定位组）+ 导航（owner：导航组）+ 决策（owner：决策组） | 定位「算得对」和「有人说它算得对」是两件事：现在 `localization/state` 是孤儿，导航在 odom 断流后会带旧位姿继续开（F-18，实测 ≥13 s），决策的 `max_pose_age_ms` 只对 `odom` 生效；也就是说**定位失效在整机上不可见** | 见下「验收命令 D」 |
| **5** | **视觉世界状态没有 ROS 生产者，决策永远拿不到目标**（F-03 / R3 R4 R5 R23）：`diesel_vision_backend@b97bed6` 自带 `Observation`（单调秒 `stamp_s`、无 `frame_id`、无 `corners/yaw`、`SnapshotTrack` 无 `id`）且 `package.xml` 不依赖 ROS；契约 `protocol/vision.yaml` 的 `WorldSnapshot`/`TrackedTarget`/`GimbalCommand` 无任何生产者；决策 `PrototypeWorld`（`/decision/prototype_world`）只有 mock 世界在发 | 视觉（owner：视觉组）+ interfaces（owner：interfaces 组）+ 决策（owner：决策组） | 没有这条，决策只能在 mock 世界里「打假靶」；`GimbalCommand` 也没有消费者，自瞄只能走决策的 `cmd_vel` 兜底（而 `cmd_vel` 在 #1/#3 处已经断） | 见下「验收命令 E」 |

> 未进前 5 但同样阻断「可发布」的：**F-04**（`diesel_interfaces` 不是 ROS 包、`.msg` 里写了 rosidl 不认的枚举类型名，只能改 `uint8` 才能编译）、**F-02**（CONTROL_SNAPSHOT 两端浮点校验口径不同：`vx/vy/wz/yaw/pitch` 之外，速率/摩擦/弹链是否有限未对齐）、**D-5**（`/cmd_vel` ownership：导航与决策都发根节点 `/cmd_vel`，仿真底盘桥订 `/diesel/sentry/cmd_vel`，默认配置下两者都到不了底盘）。

### 验收命令 A：决策 → 导航跨进程契约（#1）

目标：把「目标下发 → 接受/拒绝 → 运行 → 到达/失败/取消终态」变成 ROS 上可观测、可断言的一条链路，任一侧重连后旧目标迟到反馈必须被隔离。

```bash
source /opt/ros/humble/setup.bash
# 1) 契约先在 interfaces 冻结：新增 diesel_interfaces/action/NavigateToGoal.action（goal: map 系 PoseStamped + target_uuid；result: outcome enum{SUCCEEDED,FAILED,CANCELED,REJECTED_REASON} + detail；feedback: 剩余距离/当前位姿/进度）
# 2) 导航侧必须是 Action server（diesel_navigation ros/ 下新增，现有 nav_node 保留为纯 CMake 核心的薄适配）
ros2 interface show diesel_interfaces/action/NavigateToGoal
ros2 action info /navigate_to_goal -t                # 期望：Action servers: 1
ros2 action send_goal /navigate_to_goal diesel_interfaces/action/NavigateToGoal "{...}" --feedback
ros2 action send_goal --cancel-after 2 /navigate_to_goal ...   # 期望：result outcome=CANCELED 且 500 ms 内 cmd_vel 全零
# 3) 决策侧 backend=diesel 改为 Action client；验收断言：
#    a. 取消后立刻发新目标，旧目标的迟到 feedback/result 不得进入决策状态机（ros2 bag 回放断言 target_uuid 不匹配即丢弃）
#    b. 导航进程 kill 后决策 ≤ max_pose_age_ms(250) 内停止下发非零速度
# 4) 一键回归（本工作流已有导航侧 harness，可复用）：
./evidence/interface/experiments/run_nav_experiments.sh                 # 现基线：healthy 18/60 非零
```

通过判据：动作层四项（接受/拒绝/到达/失败）各一条 bag 回放用例全绿；取消终态 ≤ `cancel_timeout_ms(1000)` 且 `cmd_vel` 归零；旧目标迟到反馈被丢弃（无状态迁移）。

**现状证据**：`ros2 action list` 为空（`diesel_navigation@66c2e5a` 无 action 定义），`contract_findings.md` F-01；`integration.md` 第 3 节自己把这条列为 P0「当前 `ros/nav_node.cpp` 仅订阅 `goal_pose`，无目标 UUID、无 `NavStatus` 反馈及取消终态确认」。

### 验收命令 B：实车装配根（#2）

目标：真车上存在一个可启动的装配根，把 RoboLink 主机链路、定位、导航、视觉、决策按 .diesel-layer 方向装在一起，且与仿真**共用同一份**桥实现（而不是把桥留在 `diesel_sim_mcu`）。

```bash
# 1) 结构判据（源码事实，立即可查）：
test -f work/baseline_dev/diesel_robots/package.xml && echo OK || echo "BLOCK: diesel_robots 无包描述"     # 现状：BLOCK
grep -rl "RoboLinkHostLink" work/baseline_dev --include=*.cpp --include=*.hpp | sed 's#.*baseline_dev/##'
#   期望：diesel_platform 的 host_link 实现 + 一个【非仿真】的 ROS 桥节点；现状只有 diesel_simulation/src/diesel_sim_mcu/src/sim_mcu_bridge.cpp
# 2) 运行时判据（真机或 udev 模拟 tty）：
ros2 launch diesel_robots sentry.launch.py link_device:=/dev/ttyACM0
ros2 node list | grep -E "robolink|localization|nav_node|decision|vision"      # 期望：五类齐全
ros2 topic echo /mcu_link/status --once        # 期望：link_state=Active（依赖 #3 修复）
```

通过判据：`diesel_robots` 至少 `sentry.launch.py` 一条装配能用；桥节点不在 `diesel_*sim*` 包内；manifest 与 `diesel_ws` 一致（一套 SHA 能同时构建出应用与仿真）。

### 验收命令 C：RoboLink 上行状态与 Active 门（#3）

```bash
# 1) 源码对账（本工作流 repro.sh 0c 已内置）：
./evidence/interface/repro.sh --skip-nav --skip-build
grep -n "set_status" work/iface_firmware/foray_mcu/app/pc_link/pc_link.cpp     # 期望：不再只有 :85 一处默认值
grep -n "kSafetyStateControlValid" work/baseline_dev/diesel_platform/src/diesel_platform_core/src/link/robolink_host_link.cpp  # 现状：:44,:308-315
# 2) 双端联调（真固件 host_sim + 真 platform 主机链路，串口用 virtual_cdc 对拷）：
work/iface_firmware/foray_mcu/build/host_sim/foray_mcu_host_sim --port /tmp/diesel_mcu &
ros2 run <装配根> robolink_bridge --device /tmp/diesel_host     # 期望 stdout: HELLO_ACK → SYSTEM_STATUS safety_state=1 → ACTIVE
ros2 topic pub -r 50 /cmd_vel geometry_msgs/msg/Twist "{linear: {x: 0.3}}"
# 期望：固件侧 arbiter 收到 CONTROL_SNAPSHOT(last_accepted_seq 递增)；pc_link 上报 last_accepted/last_applied/control_msg_age_ms 为真实值
```

通过判据：`safety_state` 从 0 走到 1（且反映真实仲裁态，而不是常量）；`last_accepted_control_seq`/`last_applied_control_seq`/`control_msg_age_ms` 三个字段随控制流变化；platform 侧进入 `Active` 且 `queue_control` 成功（仿真与实机走**同一份**判活逻辑，`firmware_confirms()` 的旁路删除）。

### 验收命令 D：定位 → 导航/决策的放行契约（#4）

```bash
source /opt/ros/humble/setup.bash
# 1) 静态判据：两侧必须订阅 localization/state（或等价 TF 断言）
grep -n "localization/state\|LocalizationState" work/baseline_dev/diesel_navigation/ros/nav_node.cpp \
     work/dev_head/diesel_decision/src/ros/decision_node.cpp          # 现状：两侧均无命中
# 2) 运行时判据（仿真或 bag 回放）：
ros2 topic echo /diesel/sentry/localization/state --once               # 期望：pose_valid + state∈{OK,DEGRADED}
ros2 run tf2_ros tf2_echo map odom                                     # 现状（仿真）：Invalid frame ID "map"
# 3) 故障注入（本工作流已实现）：12 s 后停发 odom
python3 experiments/nav_pose_emitter.py --stop-after 12 &
# 期望：断流 ≤250 ms 后 cmd_vel 全零，且出现一条「定位失效」上报（话题或日志）；现状：≥13 s 持续非零、零上报
```

通过判据：`map→odom` 在仿真 300 s 内**始终存在**（连带修 point_lio 无 `/aft_mapped_to_init`，见 `build_matrix.md` ID 77 的行）；导航/决策在 `pose_valid=false` 或位姿超时后 ≤250 ms 归零；两条消费者都能在 `ros2 node info` 里看到订阅。

### 验收命令 E：视觉世界状态的 ROS 生产者（#5）

```bash
source /opt/ros/humble/setup.bash
# 1) 契约侧：interfaces 先成为真正的 ROS 包（F-04），把 TargetClass/ObservationSource/TrackState 变成合法的枚举定义，而不是在 .msg 里写裸类型名
colcon build --packages-select diesel_interfaces && ros2 interface show diesel_interfaces/msg/WorldSnapshot
# 2) 生产者侧：视觉后端（或新增 diesel_vision_ros）把 Observation/WorldSnapshot 一对一映射并发布
ros2 topic info /vision/tracked_targets -v        # 期望：publisher 1（真后端）+ 决策后端订阅
ros2 topic echo /vision/tracked_targets --once
#    断言：stamp 是 Unix 绝对时间（不是 steady 秒）；frame_id="map"；track.id ∈[0,254]；confidence ∈[0,1]
# 3) 时钟口径判据（本工作流 16 例消费者 + 后端管道实验已覆盖）：
./evidence/interface/experiments/run_cpp_vision_consumer.sh && ./evidence/interface/experiments/run_backend_pipeline.sh
```

通过判据：`WorldSnapshot` 有真实生产者且字段满足 `vision.yaml`（绝对时间戳、`frame_id`、`id`、`confidence` 范围）；决策端的 `PrototypeWorld` 来自真实视觉而非 mock；`GimbalCommand` 有明确执行方（决策转发 / 云台节点），不存在孤儿消息。

---

## 七、判定口径与待确认项

1. **词表严格性**：「已接线且验过」要求两端代码都在**且**本工作流有运行时证据（正确链路跑通或拒绝路径实测）；因此视觉契约与云台指令的运行时证据记在 R5/R14 的「局部」，整行仍判「需要适配」（缺真生产者）。若 report 需要按「段」计数，可用 `contract_findings.md` §0 的 F-xx 分布。
2. **【现场待确认】**（只能在实车/真固件上判定，本矩阵不冒充）：① `foray_mcu` 真实 USB CDC 链路的帧往返与 `HELLO_ACK` 时序；② 固件 `arbiter.cpp` 对 CONTROL_SNAPSHOT 中**速率/摩擦/弹链**字段的拒收口径（F-02c）；③ 相机/雷达 HAL 的真实帧率与时间戳源；④ `base_footprint→body` 在实车 TF 树上是否有人发（D25 只在仿真里写了）。
3. **不要跨基线合并**：本矩阵所有结论分别绑定 `interface_matrix.md` 头部的 SHA；`decision` 行一律用 dev 头 `63f3560`（`.repos` 的 `490fde0` 无代码），与其他行的 `.repos` 组合合看时，必须按「跨基线推断」读取，不得当成同一套整机。

---

**本文件与 `contract_findings.md` 的对应**：24 行矩阵给出「每条数据流两端在哪、判成什么」；`contract_findings.md` 给出「为什么判成这样、怎么修、修完怎么验」。断链编号 F-01…F-18、F-05b 在两者中一一对应；§六 的验收命令 A–E 分别覆盖 F-01、F-05b、F-11+F-08、F-07+F-12、F-03。**复跑**：`./repro.sh`（约 6 min，`--skip-nav` / `--skip-build` 可裁剪）。
