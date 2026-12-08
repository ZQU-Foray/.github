# Contract findings · ZQU-Foray「Diesel」接口契约断链清单

> 工作流：接口与运行（生产者 → 桥接 → 消费者）
> 取证基线：`diesel_ws@6f6f884` 的 `.repos` 组合（interfaces `9235f49` · platform `403f408` · localization `7f4d81a` · vision_frontend `ac11181` · vision_backend `b97bed6` · navigation `66c2e5a` · decision `490fde0`(仅文档) · robots `3311fe5` · simulation `d5f2145`），并对照各仓 dev 头（platform `6813659`、localization `ec3da24`、decision `63f3560`）。
> 证据时间：`logs/` 全部于 **2026-12-08 13:17–13:24** 由 `evidence/interface/repro.sh` 重跑覆盖（`ROS_DOMAIN_ID=77`），矩阵与本文件引用同一批日志；早期运行引用的片段号已在各条内标注口径。
> 标记约定：**【源码事实】** 逐行读过并附 `文件:行号@SHA`；**【实测】** 有日志，位于 `evidence/interface/logs/`；**【推断】** 由多份源码交叉推出但未运行验证；**【现场待确认】** 只能在实车/真固件上判定。
> 链接格式：`https://github.com/ZQU-Foray/<repo>/blob/<sha>/<path>#Lxx`。
> **前 5 条阻断整机的断链 + 两端归属 + 验收命令**：见 `interface_matrix.md` §六（排序：F-01 决策→导航无接口；装配根/RoboLink 主编排缺失；F-11 上行死值致永不 Active；F-07/F-12 定位放行契约缺失；F-03 视觉世界状态无生产者）。

---

## 0. 结论速览

| 级别 | 编号 | 一句话 | 两端归属 | 建议 owner |
|---|---|---|---|---|
| 阻断 | **F-01** | 「决策 → 导航」跨进程接口**在代码里不存在** | decision ↔ navigation | 决策/导航联合（interfaces 评审冻结） |
| 中 | **F-02** | CONTROL_SNAPSHOT 长度常量不同源（wire 用字面量 48、编码 56）+ platform 未校验速率/摩擦/弹链有限 → 固件 `read_subsystem` 会整帧拒收 | platform ↔ foray_mcu | platform link + 固件 |
| 阻断 | **F-03** | 视觉世界状态没有 ROS 生产者，`WorldSnapshot` 是孤儿消息 | vision_backend/frontend ↔ interfaces | 视觉 |
| 阻断 | **F-04** | `diesel_interfaces` 不是 ROS 包，`--check` 无从执行，两份协议候选稿未收敛 | interfaces | interfaces 组 |
| 阻断 | **F-05** | 雷达/相机 HAL 无 ROS 适配层，定位与视觉拿不到数据 | platform ↔ localization/vision | platform + 定位 |
| 高 | **F-06** | 视觉时间口径分叉：场景时钟(单调秒) vs 消息契约(Unix 绝对时间) | vision_backend ↔ interfaces | 视觉 |
| 高 | **F-07** | 契约里没有「导航反馈 / 定位有效性 / 世界状态帧」三条 ROS 接口 | decision ↔ navigation/localization | decision + interfaces |
| 高 | **F-08** | 仿真把 `mode=2` 当 AUTO_NAV（真值是 VISION_TRACK），且用 mock 固件判「固件确认」 | simulation ↔ interfaces/固件 | 仿真 |
| 中 | **F-09** | 决策 `backend=diesel` 分支：三元话题全用相对名（无 namespace/remap）、odom 被要求 `frame_id="map"`（应改订定位/TF）、`OccupancyGrid→Costmap` 与 `nav_node` 各写一份（**初版“把 OccupancyGrid 当 odom”已纠正**） | decision ↔ 装配根 | decision |
| 高 | **F-18** | 导航层无位姿超时：odom 断流后仍带旧位姿行驶（实测 ≥13 s 无失效上报、断流后 4 个目标阶段仍出非零 cmd_vel，`logs/nav_node_odom_stops.log` / `logs/nav_experiments_all.log`） | navigation | 导航 |
| 中 | **F-10** | 导航层不校验 `goal/odom` 的 frame_id 与 stamp | navigation | 导航 |
| 中 | **F-11** | 固件 STATUS 的 safety_state/mode 是死值，platform 却按它判 Active | foray_mcu ↔ platform | 固件 |
| 中 | **F-12** | TF 链在实车上缺 `base_footprint→body`，`camera_init→map` 依赖隐式对齐 | localization ↔ point_lio(上游) | 定位 |
| 中 | **F-13** | frame_id 默认值喂进语义字段（`camera`/`lidar` 不是 REP-105 帧） | platform HAL ↔ vision/localization | platform + 视觉 |
| 中 | **F-14** | RoboLink 帧层有两处上位机侧偏离（slot.sequence 恒 0；HELLO 能力位不含 0x20） | platform ↔ foray_mcu | platform link |
| 中 | **F-15** | 固件仓分裂：robolink 实现在 foray_mcu，集成在 foray_mcu_controller，后者 520 天未更新且无协议栈 | 固件 | 电控 |
| 低 | **F-16** | 视觉后端 `confidence` 不校验范围、缺 corners/yaw/frame_id 等字段 | vision_backend | 视觉 |
| 低 | **F-17** | lower_link 生成物是空表（0 条消息） | interfaces | interfaces |
| 阻断 | **F-05b** | 实车没有 RoboLink 主编排：`RoboLinkHostLink` 全仓唯一实例在仿真包，`diesel_robots` 无装配根 | platform ↔ simulation ↔ robots | platform link + 机器人集成 |

判定分布（`interface_matrix.md` §一 总表，24 行：#R1–R24，编号连续）：已接线且验过 **0** / 源码对齐待跑 **5**（R13 R14 R16 R19 R20）/ 需要适配 **8**（R5 R6 R7 R10 R11 R12 R17 R18）/ 尚未接线 **11**（R1 R2 R3 R4 R8 R9 R15 R21 R22 R23 R24）/ 证据不足 **0**。断链编号 F-xx 与矩阵行号的映射见矩阵每行「断链」列与 §六。

---

## 1. 阻断级

### F-01 决策→导航的跨进程契约不存在（Action/服务/Topic 三者皆无）

**证据【源码事实】**

- 决策侧接口是**进程内**抽象，不是 ROS：
  - `diesel_decision@63f3560` `include/diesel/decision/navigation.hpp:14-43`：
    ```cpp
    struct NavigationGoal { std::string frame_id = "map"; double x{0}, y{0}, yaw{0}; };
    enum class NavigationStatus { Idle, Running, Succeeded, Failed, Canceling, Canceled };
    class NavigationBackend {
      virtual bool start(const NavigationGoal&, std::uint64_t now_ms) = 0;
      virtual void poll(std::uint64_t) = 0;
      virtual void cancel(std::uint64_t) = 0;
      virtual NavigationStatus status() const = 0;
    };
    inline bool navigation_busy(NavigationStatus s) { return s == NavigationStatus::Running || s == NavigationStatus::Canceling; }
    ```
  - 两个实现都是同进程对象：`include/diesel/decision/mock_navigation.hpp`（`MockNavigation`）与 `include/diesel/decision/diesel_navigation_backend.hpp`（`DieselNavigationBackend`，内部直接持 `diesel::nav::NavEngine`）。
- 导航侧对外只有 `/cmd_vel`：`diesel_navigation@66c2e5a` `ros/nav_node.cpp` 订阅 `map`、`goal_pose`、`odom`，发布 `cmd_vel`；没有 Action server、没有 feedback、没有 `follow_path`/`goal_reached` 之类话题。
- 决策节点即使启用 `backend=diesel`，也只把引擎输出写成 Twist 发 `/cmd_vel`（`diesel_decision@63f3560` `src/ros/decision_node.cpp:626-633`），并把执行态塞进自家 `PrototypeDecision.detail/active_skill`（同文件 `:637-657`）。

**影响**：`diesel_navigation`（独立仓、独立进程、独立二进制）与 `diesel_decision` **无法按现状连通**；`MockNavigation` 的「取消→终态」语义只在 mock 上被验证过。`integration.md` §导航 6 条诉求（见 `contract_findings.md §5`）正是这个缺口，但截至 `63f3560` 一条都没有落地。

**验收条件**：interfaces 冻结一份契约（建议 `diesel_interfaces/action/NavigateToGoal.action`：`goal{string frame_id; uint64 goal_id; geometry_msgs/Pose2D pose}` / `feedback{uint8 status; float32 progress; float32 remaining_distance_m; float32 elapsed_s}` / `result{uint8 terminal; uint8 reason_code}`，`terminal ∈ {Succeeded,Failed,Canceled}`），并规定 `goal_id` UUID 语义；导航侧提供 Action server；决策侧新增 `RosNavigationBackend : public NavigationBackend`，把 `start/poll/cancel/status` 映射到 Action 句柄；`status()` 在取消后必须能返回 `Canceled`（当前 `NavigationStatus` 已具备）。

---

### F-03 视觉世界状态没有 ROS 生产者，`WorldSnapshot` 是孤儿消息

**证据【源码事实】**

- 契约 `diesel_interfaces@9235f49` `protocol/vision.yaml`（tracks 上限 8、`frame_id`「世界系帧名,通常 map」、capabilities observations 32）。
- 后端**不依赖 ROS 消息**：`diesel_vision_backend@b97bed6` `package.xml` 的 depend 只有 `eigen` 与 `diesel_platform_core`；`include/diesel_vision_backend/observation.hpp:10-40` 自己定义了 `ObservationSource` / `TargetClass` 枚举，注释写「与 diesel_interfaces 数值一致……I8 接入 ROS 包后本枚举删除」。
- 后端的世界状态结构比契约窄：`include/diesel_vision_backend/world_snapshot.hpp:10-38` 的 `SnapshotTrack{int armor_id; Vector3d xyz_world; Vector3d velocity_world; double confidence; int state;}` **没有** `id`(uint8, 255 保留)、`target_class`、`age_s`、`missed_frames`、也**没有** `frame_id`；`Observation` 同样缺 `corners[8]`、`yaw`、`frame_id`。
- 前端连契约都不引用：`diesel_vision_frontend@ac11181` `package.xml` 只有 `ament_cmake` + `libopencv-dev`，全仓 grep 无 `diesel_interfaces` / `vision.hpp`。

**影响**：从「谁发布 `/vision/...`」到「谁消费 WorldSnapshot」整条链路在代码里不存在。决策仓的 `PrototypeWorld` 是它自己的原型消息，与 `diesel_interfaces/msg/WorldSnapshot` **同名不同物**（前者 `match_phase`/`hp_ratio`/`ammo`，后者 `tracks[]`）。

**验收条件**：新增 `diesel_vision_ros`（或后端加 ROS 边界）把 `WorldSnapshotData` + `Observation` 一对一映射成 `diesel_interfaces/msg/WorldSnapshot` / `ObservationArray`；补 `frame_id` 与 `id`；加一条 `ros2 topic echo --once /vision/tracked_targets` 的 smoke；并冻结「谁把 `ObservationSource::AllyShared` 写进来」（X5 共享态势，目前无实现）。

---

### F-04 `diesel_interfaces` 不是 ROS 包，两份协议候选稿未收敛

**证据【源码事实 + 实测】**

- 远端 `9235f49` 树：`generated/{lower_link.hpp,message_table.md,msg/*.msg,vision.hpp,vision_table.md}`、`protocol/{lower_link.md,vision.md,robolink.md}`、`scripts/{gen_lower_link.py,gen_vision.py}`，**无 `package.xml`、无 `CMakeLists.txt`**。
- 因此 `python3 scripts/gen_vision.py --check` 类 CI 无 HOP（两个脚本都只支持重生成，不支持 `--check`）。实跑重生成 + diff：**VISION_SYNC_OK / LOWERLINK_SYNC_OK / MSGTABLE_SYNC_OK**（脚本会把 `protocol/*.yaml` 渲染成 `generated/*`，行为正确）。
- 但生成内容是**空表**：`generated/lower_link.hpp` 的 `enum class MsgId : uint8_t {};`、`expected_payload_size()` 恒 0；`protocol/lower_link.yaml` 只有 46 行，`messages: []`；`protocol/lower_link.md` 的消息表是「⬜ 待填写 —— 由算法组与电控组共同确定」。
- `plan.md:5-15` 记录五条未完成：填消息表、评审冻结 robolink v0.2（与 lower_link 三个待裁决冲突）、生成器与生成物、**周期/超时/失效阈值本仓不再定义且「没有任何地方承载」**、**`frame_id` 未定**（字符串违反「禁变长」）。`README.md:43`：「两份候选稿并行待收敛」。
- 同时 `msg/*.msg` 里三个字段写的是**枚举类型名**（`TargetClass`/`ObservationSource`/`TrackState`），rosidl **不支持** 未定义类型名——实测必须改成 `uint8` 才能 `colcon build` 通过（见 `experiments/README.md`）。也就是说这些 `.msg` 文件本身**不是合法 ROS 消息定义**，只是「给 C++ 用的文本」。详见 F-16 附注。

**影响**：任何 ROS 包都无法通过 `ament` 依赖 `diesel_interfaces`；`ws_sentry` 的构建清单里也没有它——构建流与接口流各自为政。

**验收条件**：给该仓加 `package.xml` + `CMakeLists.txt`（`rosidl_generate_interfaces` 引用生成后的 `.msg`，或用 generator 直接产出合法 `.msg`）；`msg` 中枚举字段改 `uint8` 并在注释里挂枚举号；把「周期/超时/阈值/frame_id」四项明确指派宿主（建议：周期/阈值归 `diesel_group_platform` 的 link 层，frame_id 约定归 interfaces）；`lower_link` 与 `robolink` 二选一冻结。

---

### F-05b 实车没有 RoboLink 主编排：`RoboLinkHostLink` 的唯一实例在仿真包里　【阻断】

**【源码事实】**
- `diesel_platform@403f408`：`grep -rn "rclcpp\|create_publisher\|create_subscription" src` **零命中**；`package.xml` 只依赖 `cmake` 与 `platform_core` → 有编解码与状态机（`include/diesel/platform/link/robolink_host_link.hpp:42`），**没有 ROS 入口**。
- 全仓搜索 `RoboLinkHostLink` 的实例化：**只有** `diesel_simulation@d5f2145` `src/diesel_sim_mcu/src/sim_mcu_bridge.cpp:261`（`diesel::platform::link::RoboLinkHostLink host_;`）。也就是说「ROS `cmd_vel` ⇄ RoboLink CONTROL_SNAPSHOT / SYSTEM_STATUS」这份活的实现**被写死在仿真包里**（`sim_mcu_bridge.cpp:100-205`：发布 `<prefix>/mcu_link/status`、20 ms 控制周期、500 ms 指令新鲜度、掉线检测）。
- `diesel_robots@3311fe5`：无 `package.xml`、无 `launch/`、无源码 → 装配根不存在；`diesel_simulation_bringup` 是唯一的「整机 launch」，但它只起仿真世界 + Nav2 + 定位，**不起决策、不起视觉**（见矩阵 R19/R23）。
- 后果：真车上**没有任何进程**能同时挂起 RoboLink 主机链路与上层；而仿真里那份唯一的桥在 F-08（`MODE_AUTO_NAV=2` 实为 `VISION_TRACK`）与 F-11 旁路上又不可信。

**验收条件**：新增非仿真桥节点（归属 platform 或 `diesel_robots`，实现与 `sim_mcu_bridge` 共用同一份代码，仿真只做 `VirtualCdc` 传输替身）+ `diesel_robots` 的 `sentry.launch.py` 装配；判据见 `interface_matrix.md` §六「验收命令 B/C」。

---

### F-05 雷达/相机 HAL 无 ROS 适配层

**证据【源码事实】**

- `diesel_platform@403f408` `README.md:95`「本仓是 C++ 库，不是 ROS 节点」；三个包 `package.xml` 只依赖 `cmake` + `diesel_platform_core`；core 全树 grep 无 `rclcpp` / `sensor_msgs`。
- HAL 接口是阻塞式拉取：`include/diesel/platform/hal/lidar.hpp` 的 `virtual Result<void> read(FrameLease<PointCloudFrame>&, Duration)=0`、`read_imu(ImuSample&, Duration)=0`，doc「每个雷达只允许一个消费者线程调用读取接口」；只有 7 个 `TimestampSync` 取值（`hal/types.hpp:49-56`）。
- 消费者要的是 ROS 话题：定位 `diesel_localization@7f4d81a` `config/sentry.yaml` 的 `cloud_topic: /livox/lidar`、`odom_topic: /aft_mapped_to_init`；仿真里靠 `livox_ros_driver2/msg/CustomMsg`（`diesel_simulation@d5f2145` `config/bridge.yaml`）。
- 而 `ws` 里根本没接 `livox_ros_driver2`：`diesel_ws/.repos` 的第三方只有 `livox_sdk2`（SDK，不是 ROS 驱动）。

**影响**：实车要么用 SDK 重写一份 livox 驱动（丢失 `CustomMsg` 的 per-point offset_time，point_lio 直接不可用），要么另建一个 ROS 驱动；两条路都不在现有仓里。相机的 `kin_white` 设备契约（`diesel_platform` `AGENTS.md`）同样没有 ROS 出口。

**验收条件**：新增 `diesel_platform_ros`（HAL → `sensor_msgs/PointCloud2`+`livox_ros_driver2/CustomMsg`+`sensor_msgs/Imu`+`sensor_msgs/Image`+`camera_info`），`frame_id` 与时间戳按 `hal/frame.hpp` 的 `stamp`/`receive_stamp`/`sync` 三件套映射；给出「哪个话题、什么 QoS、什么频率、frame_id 取哪个配置项」的对照表并纳入矩阵。

---

### F-02（中）CONTROL_SNAPSHOT 的「48 vs 56」：当前 wire 兼容，但两端浮点校验口径不同（**已从「阻断」降级，纠正过一次误判**）

> **纠错说明**：本工作流初版把这一条判成「固件按 56 字节拒收 48 字节快照 → 实车链路必断」。**该判定是错的**，原因是只看了 `messages.hpp` 的常量名、没读 `decode_control_snapshot` 的实际长度判断。复核后的真相见下。

**两端代码**

- platform 编码：`diesel_platform@403f408` `src/diesel_platform_core/src/link/robolink_codec.cpp:20` `kControlPayloadSize = 48`；`:333-365` 编码，`:356 append_u16(out, 0)` 写 reserved@46；`:104` 注册表对 `0x20` 要求 `size >= 48`；`:126` 解码端同样 `size < 48 → false`。
- 固件解码：`foray_mcu@1ab53a9` `src/middleware/robolink/messages.cpp:290-320`
  ```cpp
  if (payload == nullptr || length < CONTROL_SNAPSHOT_CORE_SIZE) return false;   // :292 → 48
  ...
  if ((message.flags & ~KNOWN) != 0U || get_u16(payload + 46) != 0U) return false;  // :301
  ...
  if (length >= CONTROL_SNAPSHOT_SIZE) { message.has_gimbal_acceleration = true; ... }  // :317 → 56
  ```
  `messages.hpp:29-31`：`CONTROL_SNAPSHOT_CORE_SIZE{48U}`（注释「旧端（没有角加速度）的最小长度」）、`CONTROL_SNAPSHOT_SIZE{56U}`（注释「本端编码的长度：核心 + 两个角加速度」）。
- 帧层注册表：`wire.cpp:24` `{CONTROL_SNAPSHOT, LATEST_ONLY, 48U, PC_TO_MCU}` ——**48 与 `CORE_SIZE` 一致**，是正确的。

**真实差异（缩水为三条「需适配」）**

| # | 差异 | 后果 | 级别 |
|---|---|---|---|
| a | platform 只发 48 B（无角加速度） | 固件 `has_gimbal_acceleration=false`、`gimbal_yaw_accel/pitch_accel` 保持 0；云台前馈缺失。**这是设计允许的向下兼容**（core=48 即旧端），不是错误 | 低（功能缺口） |
| b | 长度常量**命名与注册表不同源** | `wire.cpp` 用字面量 `48U` 而非 `CONTROL_SNAPSHOT_CORE_SIZE`，改 core 尺寸时会静默漂移 | 低（可维护性） |
| c | **两端对「启用子系统的哪些浮点必须是有限值」定义不同** | platform `control_subsystem_floats_finite`（`robolink_codec.cpp:113-122`）：CHASSIS 位只查 vx/vy/wz、GIMBAL 位只查 yaw/pitch，**不查 yaw_rate/pitch_rate，也不查 SHOTTER 位的 friction/feeder**；固件 `read_subsystem`（`messages.cpp:40-54`）对被启用子系统的**每一个**浮点都要求 `isfinite`。→ 上层若填了 NaN 的 yaw_rate 或 friction_rads，platform 认为合法并编码、固件 `decode_control_snapshot` 返回 false 整帧丢弃 | 中 |

**「能连通」的结论只在以下条件成立时成立**：`flags` 不含保留位（双端掩码都是 `0x000F`）、`payload+46==0`、**被启用子系统的全部浮点有限**。前两条 platform 侧有保证（`encode_control_snapshot_payload` 对保留 flags 位 `throw`、`reserved` 硬写 0），第三条**只在 vx/vy/wz/yaw/pitch 五个字段上有保证**——速率、摩擦、弹链三个字段两端判定不同（见 (c)）。

**顺带记录的真实阻断点是在别处**：即便编码通过，固件 `app/pc_link/pc_link.cpp:85` 把 `SafetyState` 恒置 0，platform 只在 `safety_state==1` 时进 Active（`robolink_host_link.cpp` STATUS 分支），`queue_control` 被 `state==Active` 挡住 → **上行状态死值（F-11）才是真断点**，不是下行长度。

**验收条件**：①`wire.cpp` 的长度改用 `CONTROL_SNAPSHOT_CORE_SIZE`（去掉字面量 48U）；②platform 的 `control_subsystem_floats_finite` 覆盖 yaw_rate/pitch_rate/friction_rads/feeder_rads，与固件 `read_subsystem` 对齐；③`gimbal_accel` 的追加（可选，需双端同步升级 core→full）；④加一条双端十六进制对拍测试（platform 编码 48 B → 固件解码断言 true 且 `has_gimbal_acceleration==false`；再构造一帧 56 B → 断言 true 且 `has_gimbal_acceleration==true`）。

**复核**：本条属于「两端独立读源码后结论被推翻」的案例——初版只读常量名、未读解码函数体。已在 §6 争议项记录。

---


## 2. 高优先级

### F-06 视觉时间口径分叉：单调秒 ↔ Unix 绝对时间

**【源码事实】** `diesel_vision_backend@b97bed6` `include/diesel_vision_backend/world_snapshot.hpp:12` `double stamp_s;  // 单调秒`；`include/diesel_vision_backend/observation.hpp:20` 同样是单调秒。
**【实测】** `experiments/vision_contract_consumer.cpp` 的 `backend_monotonic_stamp_adapted` 一例：把后端时间当成 `builtin_interfaces/Time.stamp` 直接发 → 落到 1970，年龄 1.765e9 s → `STALE`（`logs/exp_vision_contract_consumer.log`）。
**契约要求**：`protocol/vision.yaml` 的 `WorldSnapshot.stamp` doc 是「快照生成时刻,绝对时间,Unix 纪元」。
**结论**：一旦有人写「后端→ROS」的桥而不做时钟域转换，**整条视觉链路会全帧超龄**。这是一个必然踩中的坑，不是理论风险。
**验收条件**：桥接层必须显式 `pc_now() - steady_now()` 做域换算，并在 `aim_pipeline.hpp` 的 `frame_stamp_s` 之外再带一个 `ros_stamp`；加回归测试：喂单调秒 → 必须被拒且日志出现 `ClockBackward/Stale`。

### F-07 契约缺三条 ROS 接口：导航反馈 / 定位有效性 / 世界状态帧

- **导航反馈**：见 F-01。
- **定位有效性**：`diesel_localization` 的 `localization/state`（`msg/LocalizationState.msg`，含 `STATE_LOST`、`pose_valid`「只有本字段为 true 时才允许消费 pose（导航/决策的唯一放行条件）」）；但**只发布方存在**——`ros/nav_node.cpp` 不订阅 `localization/state`，`decision_node.cpp` 也不订阅它，用的是「odom 年龄 ≤250 ms + pose_* 通道」这一套**代理指标**（`diesel_decision@63f3560` `src/ros/decision_node.cpp:582-606`），LOST 时若 odom 仍活着（例如 MAP_POSE 退化）会被当成正常定位。
- **世界状态帧**：`WorldSnapshot.frame_id`「通常 map」但没有约束常量，也没有 REP-105 校验方（后端根本没有 frame 字段，见 F-03）。
**验收条件**：interfaces 增加 `localization/state` 的消费者契约（谁订阅、超时多少、LOST 时导航/决策各自做什么）；`WorldSnapshot.frame_id` 改为 `MAP_FRAME` 常量 + 运行时校验。

### F-08 仿真把 Mode 编号错位，且用 mock 固件冒充「固件已确认」

**【源码事实】** `diesel_simulation@d5f2145` `src/diesel_sim_mcu/src/sim_mcu_bridge.cpp:42`
```cpp
// sim_mcu_bridge.cpp:42
constexpr std::uint8_t MODE_AUTO_NAV = 2U;   // 注释「固件 ControlSource::PC / Mode::AUTO_NAV」
```
对照固件枚举（`foray_mcu@1ab53a9` `src/middleware/robolink/messages.hpp:46-56`）：`MANUAL=0, AUTO_NAV=1, VISION_TRACK=2, PATROL=3, GIMBAL_ONLY=4, SHOOTER_ONLY=5, SAFETY=6, IDLE=7`；`SafetyState`（`messages.hpp:69-75`）：`NO_SNAPSHOT=0, PC_CONTROL=1, CONTROL_LOST=2, EMERGENCY_STOP=3`。
而 `protocol/robolink.md` §4.3 `mode` 定义：0 MANUAL / 1 AUTO_NAV / **2 VISION_TRACK** / 3 PATROL / 4 GIMBAL_ONLY / 5 SHOOTER_ONLY / 6 SAFETY / 7 IDLE。platform 侧同口径（`robolink_codec.cpp` 的 `mode>7` 校验 + `link_types` 同名枚举）。
**后果**：仿真里底盘收到的每条快照都声称「视觉跟踪模式」，固件侧一旦按 mode 做仲裁（`app/command/arbiter.cpp`），会与实车完全不同地放行/拦截。
**第二条**：`sim_mcu_bridge.cpp:155-161` 的 `firmware_confirms()` = `link_state == kLinkStateActive && last_rx_control_seq > 0`，注释直接写明「app/pc_link 目前只记账，control_msg_age_ms 恒为 0xFFFF」——它认的是**自己 mock 的 Session**，不是真固件栈。`simulation.launch.py:433-441` 的 `mcu_firmware` 默认空串，所以**默认仿真根本没有 foray_mcu**。
**附带【源码事实】**：`sim_mcu_bridge.cpp:100-103` 把状态发到 `prefix + "/mcu_link/status"`（`std_msgs/String`，key=value），全仓**无消费者**；`:135-145` 组装的快照置 `source=2`(视觉) + `mode=2`(实为 VISION_TRACK) + 只带底盘平面速度。

**验收条件**：`MODE_AUTO_NAV` 改 1；`firmware_confirms` 增加 `safety_state == 1`（等价固件 `SafetyState::PC_CONTROL`）并在 F-11 修好后生效；CI 加 default 值仿真跑一遍 `virtual_cdc.py + firmware_sim`（真固件）对照 `sim_mcu_bridge` 自带 Session 的行为差。

### F-09 决策 `backend=diesel` 分支：odom 类型已对、地图转换在（**本条已纠正，结论降级为「部分成立」**）

**【源码事实】** `diesel_decision@63f3560` `src/ros/decision_node.cpp`（2026-12-08 13:2x 复核，逐行）
- `:322-323` `velocity_pub_ = create_publisher<geometry_msgs::msg::Twist>("cmd_vel", 10)`（相对名 → 根 `/cmd_vel`）；
- `:326-372` 订阅 `map`（`nav_msgs/OccupancyGrid`，`KeepLast(1).transient_local().reliable()`）：`:332-350` 做 `frame_id=="map"`、宽高/原点有限、`origin.orientation` 为单位四元数、`data.size()==w*h` 校验（失败 → `RCLCPP_ERROR "invalid navigation map"` + `invalidate_map()`）；`:355-367` **逐格转换**成 `diesel::nav::Costmap`（`<0 → kCostUnknown`、`>=65 → kCostLethal`、其余 `kCostFree`）；`:368-371` `set_map()` 失败 → `RCLCPP_WARN "navigation map update skipped or rejected"`；
- `:374-390` 订阅 `odom` 是 **`nav_msgs::msg::Odometry`（不是 `OccupancyGrid`）**，带守卫：`frame_id != "map"` 拒收、零 stamp 拒收、负 sec 拒收、`nanosec>=1e9` 拒收、年龄 ∈ [0, `max_pose_age_ms`(250)]（年龄用 `get_clock()->now()` 与源时间戳相减）、四元数→yaw，通过后 `set_pose()`。

**纠正记录**：本工作流初版写「把 `OccupancyGrid` 当 odom、map 订阅无消费者」——**这一条是错的**（读的是旧版措辞/推断，未逐行核对订阅模板参数）。实际缺陷只剩三点，都不是阻断：
1. **命名空间**：`cmd_vel`、`map`、`odom` 全是相对名，而 `launch/decision.launch.py:19-24` 不设 namespace、无 remap → 默认落在根命名空间；仿真里 Nav2 与底盘桥要的是 `/diesel/sentry/*`（见 D-5）。
2. **odom 来源是 Nav2 的 `/odom`**，不是定位的 `map→odom→base` 结果；`frame_id` 强制 `"map"` 相当于要求上游把 odom 冒充成 map 系——语义上应改订 `localization/state` 或 `TF`（F-07）。
3. `map` 的阈值映射（`>=65` 致死、`<0` 未知）与 `ros/nav_node.cpp` 同款，但**两处各写一份**，没有共享函数；`kPeriod`/代价带在两边定义（`nav_engine` 的 `kCostUnknown=253`/`kCostLethal=255`/`kCostFree=1`）。

**验收条件**：`decision.launch.py` 增加 `namespace` 与 remap（或统一由装配根起来）；改订定位健康与 TF；把 `OccupancyGrid → Costmap` 抽到 `diesel_navigation` 的公共头供两个节点共用；在 `/diesel/sentry` 下跑一次 `backend:=diesel` smoke。

---

## 2.5 F-18 导航层没有位姿超时：odom 断流后继续带旧位姿行驶　【高】

**实测**（`experiments/run_nav_experiments.sh` 的 `odom_stops` case，日志 `logs/nav_node_odom_stops.log`、`logs/emitter_odom_stops.log`、`logs/nav_probe_odom_stops.log`）

- 发射器前 12 s 正常发 `odom`，之后彻底停发（自身日志 `[WARN] nav_pose_emitter: 定位失效注入：停止发布 odom（t=12.00s）`，`1796707035.257`）。
- 导航节点日志跨度 53 s（`1796707020.907` → `1796707073.920`），**t=15 s 之后仍打出 130 次「规划成功：3 个路径点」**。
- 探针在断流后的 4 个目标阶段仍测到非零 `cmd_vel`：`frame_wrong` 60/60、`nan_yaw_pose` 58/60、`stamp_zero` 48/60、`stamp_backward` 37/60 帧（各 60 帧 @20 Hz；2026-12-08 13:19 重跑，与 `interface_matrix.md` §R6 同一张表）。
- 口径：本文件早期版本引的「41 s / 89/120 帧」来自 13:19 之前的同脚本运行，其 `logs/` 已被 13:24 的重跑覆盖，不再作为对账依据；结论不变。
- 全程 `NaN/Inf` 指令数 = 0（`nav_engine.cpp:326-329` 的 `isfinite` 守卫有效）。

**根因【源码事实】** `diesel_navigation@66c2e5a` `ros/nav_node.cpp`：

- `on_odom`（`:136-144`）只写 `pose_`，**不记录接收时刻**；
- `on_timer`（`:174-194`）的守卫是 `has_pose_`（布尔），一旦置真永不复位；`kPeriod = 0.05` 是**常量**（`:196`），不按实际 odom 到达间隔积分；
- 所以「位姿冻结 + 目标不变 → 同一路径」会一直重规划成功，看起来完全正常。

**对照**：同仓决策侧 `DieselNavigationBackend::poll` 在 `!ready(now_ms)` 时立刻 `Failed` + 清指令（`diesel_decision@63f3560` `src/diesel_navigation_backend.cpp:94-110`）。**同一团队、同一周的两个实现，一个有位姿超时、一个没有。**

**影响**：定位模块崩溃/断连后，导航会以 12 s 甚至更早的位姿继续指挥底盘撞墙；这与「取消/失败都被静默成零速」是同一类问题的两端。

**验收条件**：`nav_node` 记录 `pose_rx_time`，在 `on_timer` 里 `now - pose_rx_time > pose_timeout`（建议 0.2 s，与定位 `lost_timeout_sec: 1.0`、决策 `max_pose_age_ms: 250` 对齐后取 0.25 s）→ 零速 + 清 `has_pose_` + 向 `localization/state` 消费方报告定位不可用；`kPeriod` 改为按实际 `dt` 积分。CI 里加 `odom_stops` 回归：断流后 300 ms 内 `cmd_vel` 必须全零。

---

### F-10 导航层不校验 `goal/odom` 的 frame_id 与 stamp
**【实测】** `logs/nav_experiments_all.log`：`goal_pose.header.frame_id = "odom"` → 60/60 帧非零 cmd_vel（**被跟踪**）；`stamp = 0` → 48/60 非零；`stamp = now-10 s` → 37/60 非零。`odom.header.frame_id = "odom"` 与 `odom.stamp = now+5 s` 同样被接受。
**【源码】** `diesel_navigation@66c2e5a` `ros/nav_node.cpp` 的 `on_goal`/`on_odom` 只读 `pose.pose`。
**风险**：上游一句 remap 错了 frame，地图/位姿就会在错误的系里被当作有效，表现为「车动但方向错」，比 NaN 更难查（NaN 有 `nav_engine.cpp:326-329` 的 `isfinite` 守卫兜底，实测 0 条 NaN/Inf 指令）。
**验收条件**：`on_goal` 拒绝 `frame_id != map`（可配置 `goal_frame`）、拒绝全零/倒退 stamp；`on_odom` 拒绝非 `odom` 帧、拒绝时间倒退，并打印一次 WARN。

### F-11 固件 SYSTEM_STATUS 的 safety/mode 是死值，platform 却按它判 Active
**【源码事实】** `foray_mcu@1ab53a9` `app/pc_link/pc_link.cpp:85`（唯一一处 `set_status`）：
`session_.set_status(robolink::Session::StatusContent{});`——全零，注释「SYSTEM_STATUS 第一版固定值：mode/source/safety/accepted/applied/age 都还没有接仲裁。」
**连带**：platform `robolink_host_link.cpp` 只在 `safety_state == 1` 时把链路推到 Active，Active 期间 `safety_state != 1` 立刻退回 Ready。也就是说**真固件永远进不了 Active，平台的 `queue_control` 永远被 `state==Active` 挡住**（`robolink_host_link.cpp` 的 `queue_control` 前置条件），与控制是否安全无关。
**验收条件**：`set_status` 接 `arbiter` 的 `SafetyState`/`Mode`/`last_rx_control_seq`；platform 侧加「safety_state 恒 0 超过 N 秒 → 报诊断 WARN」而不是无限 Ready。

### F-12 TF 链：实车缺 `base_footprint→body`，`camera_init→map` 靠隐式对齐
**【源码事实】** `diesel_localization@7f4d81a` `plan.md:217-230`：point_lio 硬编码 `body` 帧、只广播 `camera_init→aft_mapped`；仿真 launch 只发 `base_footprint→front_mid360`，靠补一条 `base_footprint→body` 恒等静态 TF 才对上；**实车链同样缺这条父级**。
另：`navigation_sim.launch.py:8-10` 明说 `odom→base_footprint` 只能靠 `loam_interface`/`sensor_scan_generation` 补——**实车若不是同一份 Nav2 栈，就没人发这条 TF**。
**验收条件**：`diesel_robot_description`（`diesel_robots@3311fe5` 里**没有任何 launch/config**，只有 6 个 md）必须产出完整 URDF/静态 TF：`base_footprint→body`、`base_footprint→front_mid360`、`base_footprint→camera_optical`；并给出 `odom→base_footprint` 的责任人。

### F-13 frame_id 默认值喂进语义字段
**【源码事实】** `diesel_platform@403f408` `src/hal/config_binder.cpp`：`camera.frame_id` 默认 `"camera"`（`:460-463`）、`lidar.frame_id` 默认 `"lidar"`（`:591-594`）。HAL 的 `ImageFrame::frame_id` / `PointCloudFrame::frame_id` 是裸 `std::string_view`（`hal/frame.hpp:12-70`），下游直接拿来发消息。
**风险**：`"camera"` 不是 `_optical` 光学系（视觉 `Observation.frame_id` 契约要求以 `_frame` 结尾的光学系、`GimbalCommand.frame_id` 恒 `gimbal`），`"lidar"` 也不是 `front_mid360`；默认值一旦漏配，TF 查不到但不报错。
**验收条件**：默认值改为空串并在绑定时强制非空；或由 robots 仓提供 `frame_id` 白名单。

### F-14 RoboLink 帧层两处上位机侧偏离
- `diesel_platform@403f408` `robolink_host_link.cpp`：只有 HELLO 用 `slot.sequence = hello_seq_`，其余帧 `slot.sequence = 0`；robolink.md §3 要求每帧 Slot Seq 单调递增用于丢帧检测。**影响**：固件端丢帧统计恒 0，链路质量不可测。
- `kHostCapabilities` = {0x01,0x02,0x03,0x04,0x05,0x10,0x30}，**不含 0x20**；固件 `session.cpp` 的 `handle_hello` 要求 capabilities 有交集才放行——现在靠 0x01/0x02 交集侥幸通过，但语义是「上位机不能收 CONTROL_SNAPSHOT 回显」。
- `encode_hello_payload` 要求 `max_frame_bytes ∈ [96,512]`（`robolink_codec.cpp:443-466`），固件 `MAX_FRAME_SIZE=512`，一致。
**验收条件**：slot.sequence 全帧递增；capabilities 补齐；双端对 §3 帧层做一次十六进制逐字节对照（当前只有我方单向阅读，**没有**固件侧帧层实现的自动对拍）。

### F-15 固件仓分裂
`foray_mcu_controller@a2cfd16`（私有，2026-10-22 最后一次提交）目录 `Application/{Entry,Imu,Module,Task}`、`Libraries/{dji,sbus}`，**`Libraries/Protocol` 下没有 robolink**；robolink 的真实实现在 `foray_mcu@1ab53a9` 的 `src/middleware/robolink/`。
`protocol/robolink.md` §9 写的「MCU 协议栈已实现于 controller_code/Libraries/Protocol/robolink/」**在当前两个仓里都不成立**（【源码事实】）。
**验收条件**：指定唯一真源仓（建议 `foray_mcu`），`foray_mcu_controller` 要么归档、要么把 robolink 作为 submodule 引入；robolink.md 的 §9 更正。

---

## 4. 低优先级

### F-16 视觉后端与契约的字段/校验差
- `confidence` 不过滤：`fusion` 不校验 [0,1]，实测 `confidence=7.5` 仍被接受（`logs/exp_backend_pipeline.log` 的 `pipeline_confidence_range`）。
- `Observation` 缺 `corners[8]`、`yaw`、`frame_id`；`SnapshotTrack` 缺 `id`/`target_class`/`age_s`/`missed_frames`/`frame_id`（见 F-03）。
- 缺 stamp 时后端把 `frame_stamp_s` 记为 0 并判 `FRAME_TOO_OLD`——**结论正确但语义是「用 0 冒充」**（`logs/exp_backend_pipeline.log` 的 `pipeline_missing_stamp`）。
- 未标定形态（xyz 全 0 / `normal_valid=false`）→ `valid=0`，**没有被静默当作有效解**（`pipeline_uncalibrated_not_silently_accepted` PASS）——这一条是本工作流里少见的「两端口径一致且安全」的例子。
- `.msg` 里枚举类型名非法（见 F-04）。

### F-17 lower_link 生成物是空表
`generated/lower_link.hpp` 的 `MsgId` 空枚举、`expected_payload_size()` 恒 0；`message_table.md` 只有表头。生成器本身是正确的（重生成无差异），**缺的是内容**。**验收条件**：算法组与电控组填写 `protocol/lower_link.yaml` 并为每个 ID 给出 golden bytes 测试。

---

## 5. `diesel_decision/integration.md` 逐条判定

> 文件：`diesel_decision@63f3560` `integration.md`（135 行，sha256 前 12 位 `ffbcd59be56a`）。
> 注意：`baseline_dev/diesel_interfaces/decision.md` 是**同名不同物**（架构决策日志），`foray_mcu/decision.md` 也是决策日志——三个仓各自的 `decision.md` 互不相同。

| # | integration.md 条目（原意） | 判定 | 证据 |
|---|---|---|---|
| 1 | **P0 给 navigation：任务句柄/目标 UUID 与终态契约**，「取消必须有终态反馈」「必须用目标句柄/UUID 隔离旧目标的迟到反馈」 | **未实现** | 决策侧只有 `MockNavigation` 的 `NavigationStatus` 五态（`include/diesel/decision/navigation.hpp:20-26`），`DieselNavigationBackend::poll` 的 `if (!ready(now_ms)) Failed`（`src/diesel_navigation_backend.cpp:94-118`）没有 UUID 概念；导航侧 `ros/nav_node.cpp` 根本没有 Action（F-01） |
| 2 | **P0 给 navigation：平滑换目标 / 动态障碍 / 隧道开关** | **未实现**（决策侧有接口，导航侧无） | 决策侧 `pursuit_replan_distance_m` 已在 `SkillExecutor::tick` 里实现「达阈值 → `p.stop()` + 起新目标」；但这是进程内；导航侧 `goal_pose` 只处理「新目标覆盖旧目标」 |
| 3 | **P1 给 navigation：隧道净高核验** | **未见落地** | `diesel_navigation@66c2e5a` `config/rmul_2027.yaml:10` 仍是 `robot_radius: 0.32`（注释：车体 593×593×243 mm，隧道净高 250 mm，只剩 7 mm）；无隧道相关参数 |
| 4 | **P1 给 localization：隧道退化处理与变速陀螺** | **文档滞后 / 部分实现** | `localization/state` 已有 `STATE_DEGRADED`、`max_unobservable_dofs`、`pose_valid`；但「隧道」这一具体场景在两个仓里都没有名字 |
| 5 | **P0 给 vision_backend：坐标系 / 时钟域 / 多目标适配** | **未实现** | 后端 `stamp_s` 是单调秒（F-06）、无 `frame_id`（F-03）、`SnapshotTrack` 无 `id` |
| 6 | **P0 给 platform：裁判串口解析器** | **未实现** | `diesel_platform` 全树无裁判/UART 相关代码；`diesel_robots` 无 config |
| 7 | **P0 给 platform：RoboLink v0.2 与 safety_state 上报** | **部分实现 / 未验证** | platform 侧编解码完整（F-02/F-11/F-14）；固件侧 `safety_state` 恒 0（F-11）；真链路从未跑过（§9「双端上线：从未上线」） |
| 8 | **P0 给 interfaces：2027 裁判消息升版（HP/热量/经济/控制度）** | **历史快照** | `interfaces@9235f49` 里没有任何 2027 裁判消息；`protocol/*.yaml` 只有 vision 与 lower_link 两份 |
| 9 | **P0 给 interfaces：robolink `ChassisMode`** | **未实现** | `protocol/lower_link.yaml` 的 `messages: []`；mode 枚举只在 robolink.md 的正文里 |
| 10 | **P0 给 interfaces：vision 补 IFF / AimPreference / FirePolicy** | **未实现** | `protocol/vision.yaml` 无 IFF 字段；`GimbalCommand` 只有 yaw/pitch/distance/target_id/valid |
| 11 | **P1 给 interfaces：冻结正式决策接口** | **未实现** | F-01/F-07 |
| 12 | **§当前 dev 基线核实（2026-12-02）**：interfaces 752f8a4 / platform 467e9d1 / 定位 7f4d81a / 导航 66c2e5a / 视觉 b97bed6 / 仿真 33f692b / workspace 71042b6，且称「.repos platform pin 仍是 58e617f」 | **历史快照（已过期）** | 实测 `diesel_ws@6f6f884` 的 `.repos`：interfaces `9235f49`、platform **`403f408`**、simulation `d5f2145`。三个 SHA 全不一样 |
| 13 | **§跨仓接口矩阵（工作稿，未冻结）**：6 行数据流 | **历史快照** | 该矩阵 6 行自上而下是「裁判→platform→决策」「视觉→决策」「定位→决策」「决策→底盘」「X5→决策」，**漏了「决策→导航」与「仿真↔实机」**；本工作流的 24 行矩阵是它的严格超集 |
| 14 | **§共同约定：「ROS 源时间戳和本机 steady 接收时间分别维护，不能跨时钟直接相减」** | **已实现（决策侧）/ 未实现（视觉侧）** | 决策侧：`decision_node.cpp` 的 `age_ms` 用 `get_clock()->now()` 算源时间戳年龄，`steady_ms()` 另记接收时刻 ✅；视觉侧：`stamp_s` 单调秒直接当 ROS 时间（F-06）❌ |

**总体判定**：`integration.md` 是**讨论稿 + 历史快照**（标题就写着「讨论稿」），12 条 P0/P1 诉求里 **0 条完全落地**、2 条部分落地（#4、#7）、1 条已在决策侧落地（#14 半条）、其余 9 条未实现；#8/#12/#13 是已经过期的历史记录。**它不能作为「已对接」的证据**，只能作为「待办清单」——建议在仓内把它重命名为 `integration_TODO.md` 并标注各条的最新状态。

---

## 6. 争议项（交主审复查 · 两端读出的结论不一致）

| # | 争议点 | A 端读到 | B 端读到 | 建议 | 当前判定 |
|---|---|---|---|---|---|
| D-1 | **决策节点能否构建** | 我（接口流）在 `dev_head/diesel_decision` 上开 `-DDIESEL_BUILD_ROS=ON` 失败：`Could not find a package configuration file provided by "behaviortree_cpp"`，`CMakeLists.txt:86` `find_package(behaviortree_cpp REQUIRED)`、`:87-89` 要求 ≥4，宿主只有 `ros-humble-behaviortree_cpp_v3 3.8.7` | 主审在自建前缀装 `ros-humble-behaviortree-cpp 4.11.1` 后构建成功（`evidence/decision_humble_evidence.md`：2 packages finished 48.7s，产出 `diesel_decision_node`；colcon test 17 tests 0 failures；`prototype_status` 19.998 Hz） | **以主审为准**：结论是「Humble 默认不带 BT v4，构建清单缺 `diesel_decision` 与 BT v4 依赖」，**不是**「决策节点不可构建」。我原先的「不可构建」表述已在矩阵中改掉 | 已按主审修正 |
| D-2 | **视觉后端是否已接进 ROS** | `package.xml` 无 `diesel_interfaces` 依赖、`Observation` 自带枚举、`stamp_s` 单调秒 → **未接** | `integration.md` §M1 说「P0 给 vision_backend：坐标系/时钟域/多目标适配」，措辞像「已经接好、只差适配」 | 以源码为准：**未接**（F-03/F-06） | 源码事实 |
| D-3 | **仿真是否代表实机链路** | `simulation.launch.py:433-441` 默认 `mcu_firmware=""`，`sim_mcu_bridge` 自带 mock Session → **默认不代表** | 仓内 `readme`/`decision.md`（D30）把 mock 描述为「等价于固件」的顶层替身 | with F-08/F-11：**默认不代表**；只有 `mcu_firmware:=<firmware_sim>` 且 F-11 修好后才有意义 | 需构建流确认 `firmware_sim` 是否被编出 |
| D-4 | **lower_link 与 robolink 用哪份** | `interfaces/README.md:43`：「两份候选稿并行待收敛」 | 固件仓**只**实现了 robolink（`src/middleware/robolink/`），lower_link 生成物是空表 | **事实上的唯一实现是 robolink v0.2**；lower_link 是纸面候选 | 需 interfaces 组裁决 |
| D-5 | **决策运行在哪个命名空间** | `decision.launch.py` 无 namespace、无 remap → 发到根 `/cmd_vel` | 仿真底盘桥订阅 `/diesel/sentry/cmd_vel`（`mcu_bridge.launch.py` 默认值）；Nav2 整栈在 `/diesel/sentry` | 默认配置下**决策的 `/cmd_vel` 到不了底盘**；要么决策加 namespace，要么桥订阅根 `/cmd_vel` | 需架构流裁决「谁拥有 `/cmd_vel`」 |
| D-6 | **CONTROL_SNAPSHOT 是否必断** | 接口流初版：固件按 56 B 拒收 48 B 快照 → 实车必断 | 复核固件 `messages.cpp:292` 实际按 `CONTROL_SNAPSHOT_CORE_SIZE=48` 判断 → 可连通 | **以复核为准**：F-02 已降级为「中」，真断点是 F-11（safety_state 死值） | 已修正 |

---

## 7. 需要与其他工作流交叉确认的结论

1. **【→ 构建流】`ws_sentry` 的构建清单缺 `diesel_decision` 与 `ros-humble-behaviortree-cpp` v4**：`diesel_ws` `.repos` 里把 decision 钉在 `490fde0`（纯文档），dev 头 `63f3560` 才带 package.xml；且即使钉上，Humble 默认只有 BT v3。请确认构建流最终采用的 decision SHA 与 BT 版本。
2. **【→ 构建流 / → 架构流】谁拥有 `/cmd_vel`、谁拥有 `/map`**：仿真里 map 在根命名空间（D60）、Nav2 在 `/diesel/sentry`、底盘桥订阅 `/diesel/sentry/cmd_vel`；导航 `nav_node` 发根 `/cmd_vel`；决策发根 `/cmd_vel`。三方对 `/cmd_vel` 的归属没有统一。
3. **【→ 架构流】`Integration.MD` 的 12 条 P0/P1 与现有矩阵的差集**：本工作流给出 24 行超集矩阵，架构流如果也维护一份矩阵，两份需要合并（尤其「决策↔导航」「仿真↔实机」两行，`integration.md` 的工作稿里没有）。
4. **【→ 构建流】`firmware_sim`（foray_mcu）是否被构建产出**：`simulation.launch.py` 需要 `mcu_firmware:=<firmware_sim 绝对路径>`，跨仓、不在 `diesel_simulation_bringup` 的 install 里。若无，F-08 的「真固件对照」无法做。
5. **【→ 架构流 / → 电控】robolink vs lower_link 二选一**：事实实现是 robolink v0.2（8 条消息、帧层齐备），lower_link 是空表。请裁决并把 `protocol/lower_link.yaml` 归档或补齐，否则 interfaces 仓的两份 `plan.md` 待办永远挂着。
---

## 8. 本次定稿轮（2026-12-08 13:17–13:5x）的改动与复核记录

本轮所做的工作全部是**只读复核 + 文档收敛**，源码 checkout 零改动（2026-12-08 13:5x 对 `work/baseline_dev/*`、`work/dev_head/*`、`work/iface_firmware/*` 逐个 `git status --porcelain` 均为 **0 行**；本轮未 commit/push）。

| # | 动作 | 结果 |
|---|---|---|
| 1 | 用 `./repro.sh` 一次性重跑全部可执行证据（0a/0b 契约重生成、1 最小 rosidl 包、2 视觉契约 16 例、3 后端管道、4 导航 6 场景 × 7 阶段、5 决策可构建性） | 全部 exit 0；日志时间戳 13:17–13:24；`logs/` 由此覆盖为同一批可对账数据 |
| 2 | 契约重生成一致性（`interfaces@9235f49`） | `python3 scripts/gen_vision.py` 重生成 5 条消息 → `git diff --no-index` **零差异**；`gen_lower_link.py` 重生成 2 文件零差异。即**生成物与 `protocol/*.yaml` 严格同源**（`vision.yaml` sha256 `ba928eb9…`、`Observation.msg` sha256 `9bbfd7b9…`），F-17「空表」因此是**规范自身的内容缺口**，不是生成器 bug |
| 3 | F-09 逐行复核 | **推翻初版**：`odom` 订阅的类型是 `nav_msgs::msg::Odometry`（不是 `OccupancyGrid`），`map` 订阅**有消费者**（`:355-367` 逐格转 `Costmap`）。已改写该条并把「命名空间」「odom 语义应以定位/TF 为准」「代价映射两份实现」列为真正的缺陷 |
| 4 | F-18 数字对账 | 13:19 之前的运行片段（`41 s`、`89/120` 帧）已无法从现 `logs/` 复现；改用可复现的口径：断流后 4 个阶段仍出非零速度（60/60、58/60、48/60、37/60 帧）、**≥13 s 无「定位失效」上报**、断流后约 20 s 才出现一条 `err=5`（`规划错误 ≠ 定位失效`） |
| 5 | F-08 补固件侧枚举证据 | 仿真 `MODE_AUTO_NAV=2` 与固件 `messages.hpp:46-56` 的 `VISION_TRACK=2` 直接冲突；补记 `<prefix>/mcu_link/status` 无消费者 |
| 6 | 新增 F-05b（阻断） | 指出「实车没有 RoboLink 主编排」：唯一 `RoboLinkHostLink` 实例在仿真包，`diesel_robots` 无装配根 |
| 7 | 新增 `interface_matrix.md` §六 | 阻断整机前 5 条断链（跨 F-01 / F-05b / F-11+F-08 / F-07+F-12 / F-03），每条给两端归属与**可执行验收命令 A–E** |
| 8 | 未采纳的上一轮草稿结论 | 上一轮 `experiments/README.md` 的「`pipeline_confidence_range` 无范围检查」**不能作为证据**：该行输出 `valid=0 confidence_out_of_range_accepted=0`，标签与含义同值，等于自证；`confidence` 无范围检查的**真正证据是源码**（`diesel_vision_backend@b97bed6` `src/fusion.cpp:24-62` 只查 stamp/类别/armor_id/xyz/normal 有限性，从不查 `confidence ∈ [0,1]`），本条保留为 F-16 的源码事实，实测口径改写 |

**仍缺的证据（按可获取性排序）**

1. **真固件链路**（`foray_mcu` host_sim + `virtual_cdc` 对拷）：需先确认 `host_sim` 能否在本机交叉编出——未执行，标【现场待确认】。
2. **视觉前后端的真实数据链**：本工作流只有「程序内构造的 Observation」，没有相机驱动的真实帧；端到端精度（重投影/YPR）无证据。
3. **定位 `map→odom` 在仿真里从未出现**（`evidence/build/build_matrix.md` ID 77：`/aft_mapped_to_init` 零发布者、`tf2_echo map odom` → `Invalid frame ID "map"`）：属构建/仿真工作流，F-12 的验收必须等 point_lio 修好后再跑。
4. **`GimbalCommand` 的执行方**：契约有、后端有 `WorldAimResult`、但没有转发节点，也没有云台侧消费者；属接口冻结决策（是否由决策统一转发）。
