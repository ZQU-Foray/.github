# decision dev@63f3560 在 Humble 上构建与冒烟（主审亲验）

## 1. 构建（隔离工作区 work/dec_humble）
```
Finished <<< diesel_navigation [0.24s]
[Processing: diesel_decision]
Finished <<< diesel_decision [48.3s]

Summary: 2 packages finished [48.7s]
```

- 第一次尝试（仅有 apt 的 `ros-humble-behaviortree-cpp-v3` 3.8.7）失败：
  ```
  CMake Error at CMakeLists.txt:86 (find_package): Could not find a package configuration file provided by "behaviortree_cpp"
  Failed <<< diesel_decision [3.37s, exited with code 1]
  ```
- 补 `ros-humble-behaviortree-cpp`（BT.CPP **4.11.1**）到自建前缀 `work/dec_humble/prefix/bt4` 后：`Summary: 2 packages finished [48.7s]`，产出 `diesel_decision_node`、`diesel_mock_world`、`diesel_patrol_demo`。
- 结论：决策仓的 ROS 层与技能层**可以在 Humble 上构建**，前提是安装 BT.CPP v4（Humble 默认只带 v3 3.8.7，其 CMake 包名是 `behaviortree_cpp_v3`，决策 CMake 只认 `behaviortree_cpp` 且要求 ≥4）。

## 2. 测试（colcon test）
- 首次：`Summary: 17 tests, 0 errors, 5 failures`，5 个失败全部是 `error while loading shared libraries: libbehaviortree_cpp.so: cannot open shared object file`（测试运行期缺 LD_LIBRARY_PATH，不是用例失败）。
- 把 `prefix/bt4/lib` 加入 LD_LIBRARY_PATH 后重跑：`Summary: 17 tests, 0 errors, 0 failures, 0 skipped`。

## 3. 运行冒烟（ros2 run + 模拟世界）
```
/decision/prototype_status 示例（**20 Hz**，周期 50 ms——2026-12-08 QA 更正：早期记的「5 Hz」不成立）：
skill: Retreat / effective_skill: Retreat / reason: LowHp / chassis_mode: FastMove / aim_policy: Scan360 / fire_policy: HoldFire / retreat_active: true
```
- 速率观测命令（QA 复跑，`evidence/qa/qa_logs/dec_node_rerun.log`）：
  ```
  ros2 topic hz /decision/prototype_status    # → average rate: 19.996 / 20.002（period 50 ms）
  ros2 topic echo /decision/prototype_status --once
  ```
- 环境可见性缺口（2026-12-08 更正）：`work/dec_humble/install/setup.bash` 不生效（`ros2 pkg prefix diesel_decision` → Package not found），因此另一个终端只看到 `/rosout` 的确定性原因是 **overlay 未安装到 ROS 环境**，不是 DDS 发现抖动；同一 shell 内（手工设 `AMENT_PREFIX_PATH`/`LD_LIBRARY_PATH`/`PYTHONPATH`）`ros2 topic hz` 读到 19.998–20.002 Hz。另：`work/dec_humble` 的 `colcon test` 现状不可跑（`install/behaviortree_cpp` 已被移走），只能 `ctest --test-dir build/diesel_decision`。
- 采样显示：低血量 → Retreat/低血回血退避、HoldFire（安全门闭合）在 Humble 上真实生效。
