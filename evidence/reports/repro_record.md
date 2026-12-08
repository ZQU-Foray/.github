# 可复跑验证记录

> 目的：给出从干净目录出发、按顺序重跑全部证据的命令序列与判据，以及已知不可复跑项的处理方式。
> 纪律：所有产物写入 `audit-20261208/work/` 与 `audit-20261208/evidence/`，**不写任何既有 checkout**（审计前后 `git -C <repo> status --short` 均为 0 行）；不安装系统包。

## 0. 环境

| 项 | 值（`evidence/build/logs/toolchain.txt`） |
|----|------------------------------------------|
| OS / 内核 | Ubuntu 22.04.5 LTS / 6.8.0-149-generic, 24 核 |
| 编译器 / 构建 | gcc 11.4.0 / cmake 3.22.1 / colcon 0.21.3 |
| ROS | Humble（`ros-humble` 343 包），**BT 只有 `behaviortree_cpp_v3` 3.8.7** |
| 仿真 | `libignition-gazebo6` 6.18.0、`ros-gz*` 0.244.27 |
| 额外前缀 | ONNX Runtime（`/home/ryanz/Projects/.dsh-tmp/onnxruntime`）、BT.CPP 4.11.1（`work/dec_humble/prefix/bt4`） |
| 私有依赖 | `third_party/mvs_sdk`（需 `GH_TOKEN`） |

## 1. 一键重跑顺序

```bash
cd /home/ryanz/Projects/audit-20261208

# ① 工具链快照（约 5 s）
bash evidence/build/repro.sh toolchain                 # → evidence/build/logs/toolchain.txt

# ② .repos 导入（需 GH_TOKEN；约 6 min）
bash evidence/build/repro.sh import                    # → A0_import_repos.log, A1_pkglist_src.txt

# ③ 场景 A：44 包全量构建（约 4 min 11 s）
bash evidence/build/repro.sh a-build                   # → A1_build_all.log

# ④ 场景 A2：定位单仓启动（带地图 fixture）
bash evidence/build/repro.sh a-launch                  # → A2_localization_sentry_mapfixture.log
#    无地图变体（repro.sh 未覆盖，见 §3 G-1）：
ros2 launch diesel_localization_bringup localization.launch.py config_name:=sentry.yaml
#                                                      → 对照 evidence/build/logs/A2_localization_sentry.log

# ⑤ 场景 B/C：步兵 / 重装干净工作区
bash evidence/build/repro.sh b-build                   # → B_build_infantry.log（8/8）
bash evidence/build/repro.sh b-launch                  # → B_launch_infantry.log（50.008 Hz）
bash evidence/build/repro.sh c-launch                  # → C_launch_heavy.log（49.999 Hz）

# ⑥ 场景 D：仿真
bash evidence/build/repro.sh d-build                   # → D_build_sim_standalone.log（5/5，livox 被跳过）
bash evidence/build/repro.sh d-fix                     # → D_build_sim_livox_fixed2.log
bash evidence/build/repro.sh d-launch                  # → D_launch_navsim_fixed.log（livox/ready PASS）

# ⑦ 测试
bash evidence/build/repro.sh test                      # → A3_colcon_test.log（注意 TEST_EXIT=0 的陷阱）

# ⑧ 接口与运行链路（2026-12-08 13:17–13:24 已一次性跑过，exit 0）
bash evidence/interface/repro.sh                       # → evidence/interface/logs/*.log

# ⑨ 重建证据索引
python3 evidence/qa/rebuild_index.py                   # → evidence/qa/evidence_index.json（95 条）
```

## 2. 按报告的判据 → 命令

| 报告条目 | 命令 | 通过判据 |
|---------|------|---------|
| §3.1 步骤 2 干净构建 | `bash evidence/build/repro.sh a-build` | `Summary: 44 packages finished`，rc=0 |
| §3.1 步骤 3 本仓测试 | `bash evidence/build/repro.sh test` + `colcon test-result --verbose` | `packages had test failures` 为空且 `TEST_EXIT=0`；**现状**：8 包失败、`TEST_EXIT=0` |
| §3.1 步骤 4 整车装配 | `ros2 launch diesel_robots sentry.launch.py` | 失败（仓内无 launch） |
| §3.1 步骤 4c 决策可启动 | `colcon build --packages-select diesel_decision --cmake-args -DDIESEL_BUILD_ROS=ON` | 需 BT ≥4；无前缀时 `CMake Error at CMakeLists.txt:86` |
| §5.3 ① Action 生命周期 | `ros2 action info /navigate_to_goal -t`、`--cancel-after 2` | servers=1；cancel 后 500 ms 内 `cmd_vel` 全零 |
| §5.3 ② 实车主编排 | `grep -rn RoboLinkHostLink src/`；`ros2 topic echo /mcu_link/status --once` | ≥2 处且非仿真；`link_state=Active` |
| §5.3 ③ 上行死值 | `grep -n set_status foray_mcu/app/pc_link/pc_link.cpp`；`host_sim` ↔ `virtual_cdc` 对拷 | `safety_state 0→1`、`last_accepted_seq` 递增 |
| §5.3 ④ 定位契约 | `grep -rn localization/state diesel_navigation diesel_decision`；`tf2_echo map odom` | 两处命中；TF 持续有效 |
| §5.3 ⑤ 视觉契约 | `ros2 topic info /vision/tracked_targets -v`；`run_cpp_vision_consumer.sh` | publisher=1 且 16 例全 PASS |
| §5.4 导航不校验 goal | `evidence/interface/experiments/run_nav_experiments.sh` | `frame_wrong` 阶段非零数应为 0；**现状** 60/60 |
| §5.4 导航不判超时 | 同上（`odom_stops` 场景） | 断流 300 ms 内归零且上报；**现状** ≥13 s 仍非零、无上报 |

## 3. 已知不可复跑 / 需注意项

| 编号 | 缺口 | 处理方式 |
|------|------|---------|
| G-1 | `repro.sh a-launch` 固定带 `map_manifest` fixture，无 `no-map` 变体 | BA-04 的复跑需手工命令（见 §1 ④ 注释），或等 P1-6 补 `a-launch-nomap` |
| G-2 | `do_d_build` / `do_d_fix` 先 `ros_env`（含 `ws_sentry/install`）→ BA-07 跳过分支不可见 | 干净会话只 source `/opt/ros/humble` 后手动 `colcon build --packages-select diesel_sim_livox` |
| G-3 | 无 dev decision overlay 场景 | 参照 `evidence/qa/qa_logs/ba02_build.log` / `ba03_build_ros_on*.log` 的命令手工重跑 |
| G-4 | `do_test` 只跑 `colcon test`，不跑失败断言 | 手工 `grep -c "packages had test failures"` 或 `colcon test-result --verbose` |
| G-5 | `do_import` 依赖 `GH_TOKEN` 与私有 `mvs_sdk` | 无 token 时跳过该第三方位，结论中的 livox/MVS 真 SDK 部分降级为"受阻待验证" |
| E-1 | `work/dec_humble/install/setup.bash` 不生效 | 手工设 `AMENT_PREFIX_PATH` / `LD_LIBRARY_PATH` / `PYTHONPATH`（见 `evidence/qa/qa_logs/dec_node_rerun.log` 头部） |
| E-2 | `work/dec_humble` 的 `colcon test` 不可跑（`install/behaviortree_cpp` 已移走） | 改用 `ctest --test-dir build/diesel_decision`（9/9） |
| R-1 | 决策速率口径 | **一律 20 Hz**（19.996 / 20.002，`evidence/qa/qa_logs/dec_node_rerun.log`）；「5 Hz」作废 |
| R-2 | 包数 | `src/` 45 个 `package.xml`，`colcon` 44 包，差额 = `polled_camera`（上游跟踪的 `COLCON_IGNORE`） |
| R-3 | 仿真 A2 精度数字 | 无出处，按"证据不足"，不得引用 |

## 4. 证据完整性

- 证据索引 95 条全命中路径（`evidence/qa/evidence_index.json`），每条带 SHA256 与生成命令；`evidence_index.json` 自身条目为自引用哈希。
- 接口实验全部日志于 2026-12-08 13:17–13:24 由 `evidence/interface/repro.sh` 一次性重跑覆盖（exit 0），契约重生成零差异（`gen_vision_regen.log` / `gen_lower_link_regen.log`）。
- 审计期间未对任何既有 checkout 做 commit/push。