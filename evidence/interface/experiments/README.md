# experiments/ — 接口与运行工作流的可复跑实验

所有实验都只读 `/home/ryanz/Projects/audit-20261208/work/baseline_dev` 与 `work/dev_head`
的源码；产物只写本目录与 `../logs`。不修改任何既有 checkout、不安装系统包、不下发真机命令。

| 脚本 | 被测对象（SHA） | 输入 | 判据 | 日志 |
|---|---|---|---|---|
| `run_cpp_vision_consumer.sh` | `diesel_interfaces@9235f49` 的 `generated/msg/*.msg`（经最小 rosidl 包生成）+ `protocol/vision.yaml` 字段语义 | 手工构造的 16 条 `WorldSnapshot` / `GimbalCommand` | 每条样本「接受/拒绝码」与契约期望一致 | `../logs/exp_vision_contract_consumer.log` |
| `run_backend_pipeline.sh` | `diesel_vision_backend@b97bed6`（`aim_pipeline.cpp`、`freshness_policy.hpp`、`world_snapshot.cpp`、`fusion.cpp`，g++ 直编） | 程序内构造的 `Observation` 序列 | 新鲜度/时钟/未标定/置信度各项断言 | `../logs/exp_backend_pipeline.log` |
| `run_nav_experiments.sh` | `diesel_navigation@66c2e5a` 的 `ros/nav_node.cpp`（真实二进制） | `nav_pose_emitter.py`(map+odom) / `nav_goal_producer.py`(goal_pose 7 个阶段) | 是否出现非零 `cmd_vel`、是否出现 NaN/Inf 指令、节点日志 | `../logs/nav_node_*.log`、`../logs/nav_probe_*.log` |
| `run_decision_experiments.sh` | `diesel_decision@63f3560`（dev 头） | CMake 选项与依赖 | 决策节点能否被构建出来 | `../logs/exp_decision_build.log` |

## 复跑前置

1. ROS 2 Humble（`/opt/ros/humble`）与 `python3-rclpy`、`nav_msgs`、`geometry_msgs`。
2. 最小 rosidl 包 `diesel_interfaces`（消息体逐字复制自 `generated/msg/*.msg`）：
   ```bash
   cd /home/ryanz/Projects/audit-20261208/work/iface_msgs
   source /opt/ros/humble/setup.bash
   colcon build --packages-select diesel_interfaces \
     --cmake-args -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS="-I/opt/ros/humble/include"
   ```
   > 为什么需要它：`diesel_interfaces@9235f49` **没有 package.xml/CMakeLists**，
   > 仓里只有 `generated/`（C++ POD 头 + .msg 源文件），不能直接被 ROS 消费。
   > 另外 `TargetClass`/`ObservationSource`/`TrackState` 三个消息里写成枚举类型名，
   > rosidl 不支持，实验包里改为 `uint8`（ABI 等价，接口哈希不同）。详见 `contract_findings.md` F-07。
3. `diesel_navigation` 独立构建（纯 CMake 包，install 里没有 ament index，必须直接执行二进制）：
   ```bash
   cd /home/ryanz/Projects/audit-20261208/work/iface_nav_build_ws
   source /opt/ros/humble/setup.bash
   colcon build --packages-select diesel_navigation
   ```

## 结果摘要（2026-12-08 实测）

### 1) 视觉契约消费者（16/16 PASS）

| 样本 | 结果 | 说明 |
|---|---|---|
| 正常帧 | ACCEPTED | — |
| 后端单调秒直接当 `.stamp` | STALE | 单调秒(≈1.8e3)落到 1970，年龄 1.765e9 s → **两端时间口径不一致是致命错误** |
| stamp 全零 / nanosec≥1e9 | STAMP_MISSING / STAMP_MALFORMED | — |
| frame_id 空串 / 非 map | FRAME_ID_MISSING / FRAME_ID_WRONG | — |
| stamp 在未来 / 超龄 10 s | CLOCK_BACKWARD / STALE | — |
| track.id=255 | TRACK_ID_INVALID | 255 保留无效 |
| confidence=1.5 | CONFIDENCE_RANGE | — |
| xyz_world 全 0 | XYZ_PSEUDO_ORIGIN | 契约禁止用 0 冒充有效 |
| xyz_world 全 NaN | ACCEPTED | 合法的「未解算」 |
| GimbalCommand 正常 / 过期 / frame 错 / valid=false | ACCEPTED / COMMAND_STALE / COMMAND_FRAME / COMMAND_INVALID | — |

### 2) 视觉后端管道（0 项失败，若干 info 揭示缺口）

- 时间倒退（含 equal stamp）→ `CLOCK_BACKWARD`：**后端拒绝**。
- 帧超龄 → `FRAME_TOO_OLD`：**后端拒绝**。
- 缺 stamp（`stamp_s<=0`）→ 后端把 `frame_stamp` 记为 0，判 `FRAME_TOO_OLD`（碰巧安全，但语义是「用 0 冒充」）。
- 未标定形态（xyz 全 0 / normal_valid=false）→ `valid=0, fused_count=0`，**没有被静默当作有效解**。
- `confidence=7.5` → **被接受**（fusion 不过滤 confidence 范围，见 `contract_findings.md` F-06）。

### 3) 导航适配层（`nav_node@66c2e5a`，4 个场景 × 7 个目标阶段）

| 目标阶段 | healthy | no_odom | odom.frame=odom | odom stamp 超前 5 s |
|---|---|---|---|---|
| normal (map, now) | 接受，非零 cmd_vel | 零速（"还缺位姿，先记下目标"） | 接受 | 接受 |
| frame_wrong (odom) | **接受并跟踪（未拒绝）** | 零速 | **接受** | **接受** |
| stamp_zero | **接受** | 零速 | 接受 | 接受 |
| stamp_backward(-10 s) | **接受** | 零速 | 接受 | 接受 |
| nan_goal (x=NaN) | 拒绝（`NavError::kInvalidInput`） | 零速 | 拒绝 | 拒绝 |
| far_goal (50 m) | 拒绝（`kStartOutsideMap/kNoPath`） | 零速 | 拒绝 | 拒绝 |
| odom yaw=NaN（发射器注入） | 全零速（引擎拒绝，`nav_engine.cpp:326`） | 零速 | 零速 | 零速 |

结论（源码事实 + 实测）：
- `nav_node` 对 `goal_pose.header.frame_id` / `header.stamp` **完全不校验**，`odom.header.frame_id` /
  `odom.header.stamp` 也**完全不校验**（`ros/nav_node.cpp` 的 `on_odom`/`on_goal` 只读
  `pose.pose`）。上面三个「接受」列就是证据。
- NaN 目标与 NaN 位姿最终会被 `NavEngine::step` 的 `isfinite` 守卫挡住（`nav_engine.cpp:326-329`），
  所以不会输出 NaN 速度——这一点是安全的。
- `no_odom` 场景：节点每帧打印「还缺位姿，先记下目标」，一路零速，**没有向任何上游报告「定位不可用」**。
- **`odom_stops` 场景（`--stop-after 12`，模拟「定位先好后挂」）**：odom 于 t=12 s 停发，导航节点在之后 41 s 内
  仍打出 130 次「规划成功」并持续输出非零速度（`stamp_backward` 89/120、`nan_yaw_pose` 116/120 帧非零）。
  → `nav_node` 的 `has_pose_` 一旦为真永不复位，**定位失效后不停车**（`contract_findings.md` F-18）。
- 到达/失败只在日志里出现，`cmd_vel` 归零之后下游无法区分「到达」「失败」和「空闲」
  （`ros/nav_node.cpp` 的 `on_timer` 三条路径发同一种零速 Twist）。

### 4) 决策节点可构建性（`diesel_decision@63f3560`）

- 默认选项构建成功，但产物里**只有 `libdiesel_decision_core.a`，没有 `diesel_decision_node`**
  （`CMakeLists.txt:5` `option(DIESEL_BUILD_ROS ... OFF)`）。
- 打开 `-DDIESEL_BUILD_ROS=ON` 后失败：
  `CMake Error at CMakeLists.txt:86 (find_package): By not providing "Findbehaviortree_cpp.cmake" ...`
  宿主机只有 `ros-humble-behaviortree_cpp_v3 3.8.7`，而 `CMakeLists.txt:87-89` 要求 v4；
  `skill_executor.cpp` 用的是 v4 才有的 `BT::NodeConfig`（v3 里是 `NodeConfiguration`）。
- 结论：**决策节点在当前 SHA 组合下不可构建、不可运行**，「决策 → 导航」链路无法做在线验证。