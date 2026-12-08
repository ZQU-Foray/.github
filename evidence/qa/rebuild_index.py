#!/usr/bin/env python3
"""重新生成 evidence/qa/evidence_index.json（t3 证据核对产物）。

用法：
    python3 evidence/qa/rebuild_index.py            # 在工作区根目录 audit-20261208/ 下执行

性质：只读扫描 evidence/ 与 report/ 下的文件，计算 sha256 并记录每项的
      「性质 / 生成命令」，不修改任何被索引的文件。
注意：本脚本会把 evidence_index.json 自身也列入索引；由于写入发生在
      计算之后，文件里登记的自身 SHA256 反映的是**上一版**内容——这是
      自引用索引的固有限制，核对时应以「重新跑一次本脚本 SHA 不变」为准。
"""
import hashlib
import json
import pathlib
import subprocess
import datetime

ROOT = pathlib.Path(__file__).resolve().parents[2]  # audit-20261208/

R_A = ('bash evidence/build/repro.sh a-import && bash evidence/build/repro.sh a-build'
       ' && bash evidence/build/repro.sh a-test')
R_B = 'bash evidence/build/repro.sh b-infantry'
R_C = 'bash evidence/build/repro.sh c-heavy'
R_D = 'bash evidence/build/repro.sh d-build-sim && bash evidence/build/repro.sh d-launch'
R_IF = 'bash evidence/interface/repro.sh'


def ent(path, nature, cmd):
    p = ROOT / path
    e = {'path': path, 'nature': nature, 'generatedBy': cmd, 'sha256': None, 'bytes': None}
    if p.is_dir():
        # 目录：登记当前文件数 + 内容清单摘要（便于确认没有被后续改动）
        files = sorted(x for x in p.rglob('*') if x.is_file())
        h = hashlib.sha256()
        for f in files:
            h.update(str(f.relative_to(p)).encode() + b'\0')
        e['kind'] = 'directory'
        e['fileCount'] = len(files)
        e['sha256'] = h.hexdigest()
        e['bytes'] = None
        e['note'] = '目录形式登记：sha256 = 相对路径清单摘要（不含文件内容）'
        return e
    if p.exists():
        e['sha256'] = hashlib.sha256(p.read_bytes()).hexdigest()
        e['bytes'] = p.stat().st_size
    else:
        e['note'] = '生成索引时该文件不存在'
    return e


S = {}
S['baseline'] = [
    ent('evidence/build/logs/toolchain.txt',
        '三基线同一工具链指纹（OS/内核/gcc/CMake/colcon/rosdep/ROS）', 'bash work/setup_baseline.sh'),
    ent('evidence/build/logs/A0_import_repos.log',
        '`.repos` 8+34 仓 import（19/19 pin 命中、7 submodule、src 下 45 个 package.xml）', R_A),
    ent('evidence/build/logs/A1_pkglist_src.txt',
        '`colcon list --base-paths src` 44 包清单', R_A),
]
S['build'] = [
    ent('evidence/build/build_matrix.md',
        '构建装配矩阵主表（装配矩阵 / 阻断汇总 / 风险）', 'agent 依每日志汇总；逐条复核命令见 repro.sh'),
    ent('evidence/build/findings.json',
        '结构化发现（id / severity / evidence / minimal_next_check）；t3 的核对输入',
        'agent 依每日志汇总'),
    ent('evidence/build/repro.sh',
        '可复跑脚本：a-import / a-build / a-test / b-infantry / c-heavy / d-build-sim / d-launch / d-fix / d-probe',
        '—'),
    ent('evidence/build/logs/BC_packages_up_to.txt',
        '构建包级闭包（回答「能构建到哪一步」的判据）', R_B),
    ent('evidence/build/logs/A3_colcon_test.log',
        '`colcon test` 全量（2432 tests / 644 failures / 8 包失败 / TEST_EXIT=0）', R_A),
    ent('evidence/build/logs/A2_decision_overlay_build.log',
        'dev overlay 决策节点 colcon build（BT.CPP 缺失告警）', 'bash work/exp_a2_decision_overlay.sh'),
    ent('evidence/build/logs/A2_decision_overlay_build_ros_on.log',
        '`-DDIESEL_BUILD_ROS=ON` 失败：Could not find "behaviortree_cpp"',
        'bash work/exp_a2_decision_overlay.sh ros_on'),
]
S['vehicles'] = [
    ent('evidence/build/logs/A2_localization_sentry.log',
        '哨兵本地化无地图：50 Hz、pose_valid=false、state=LOST',
        'bash work/exp_a2_localization_sentry.sh'),
    ent('evidence/build/logs/A2_localization_sentry_mapfixture.log',
        '哨兵本地化带地图 fixture', 'bash work/exp_a2_localization_sentry.sh mapfixture'),
    ent('evidence/build/logs/A2_probe.log',
        '哨兵定位节点话题/帧探针', 'bash work/exp_a2_localization_sentry.sh probe'),
    ent('evidence/build/logs/B_launch_infantry.log',
        '步兵 8/8 构建 + 参数层实起（2 节点 50.008 Hz）', R_B),
    ent('evidence/build/logs/C_launch_heavy.log',
        '重装参数层实起（49.999 Hz）', R_C),
    ent('evidence/build/logs/D_build_sim_standalone.log',
        '仿真 5 包构建（livox gz 插件被跳过的现场）', R_D),
    ent('evidence/build/logs/D_build_sim_livox_fixed2.log',
        '补 livox_ros_driver2 前缀后重构建插件', R_D + ' 的 d-fix 段'),
    ent('evidence/build/logs/D_launch_navsim.log',
        'navsim 首启：`[Err] Failed to load system plugin [LivoxMid360System]`', R_D),
    ent('evidence/build/logs/D_launch_navsim_fixed.log',
        'navsim 修复后：map→odom 缺失、controller_server 超时', R_D),
    ent('evidence/build/logs/D_topiclist.log', '话题清单 + QoS + 发布者矩阵', R_D),
    ent('evidence/build/logs/D_probe.log', '修复后探针（旧版，留档）', R_D),
    ent('evidence/build/logs/D_probe_final.log',
        '修复后探针：/clock 418–421 msg/s、/livox/lidar 8.17–8.32 Hz', R_D),
    ent('evidence/build/logs/D_accept.log',
        '**修复前**那轮 accept.py 留档：ready 段仅 rclpy traceback，livox frames=0 FAIL',
        'bash evidence/build/repro.sh d-launch（修复前）'),
]
S['gap'] = [
    ent('evidence/gap/gap_matrix.md', '171 条差距表（L/D/W/R/S/X 编号，含证据路径与判定）',
        'agent 依 gap_matrix 编号规则汇总'),
    ent('evidence/gap/cross_check.md', '跨仓口径交叉核对（X-1..X-n）', 'agent 汇总'),
    ent('evidence/gap/release_gap.md', '发布缺口（R 编号）', 'agent 汇总'),
    ent('evidence/gap/doc_drift.md', '文档漂移（D 编号）', 'agent 汇总'),
]
S['arch'] = [
    ent('evidence/arch/arch_findings.md', '架构取证（分层 / 装配入口 / 依赖方向）', 'agent 架构分析'),
]
S['interface'] = [
    ent('evidence/interface/interface_matrix.md', '跨模块接口一致性矩阵（Q4 主证）', 'agent 汇总 + ' + R_IF),
    ent('evidence/interface/contract_findings.md', '接口契约缺陷清单', 'agent 汇总'),
    ent('evidence/interface/repro.sh', '接口实验复跑脚本', '—'),
    ent('evidence/interface/logs/build_iface_msgs.log', 'msgs 隔离构建', R_IF),
    ent('evidence/interface/logs/gen_lower_link_regen.log', 'lower_link 生成物一致性（IDL vs 头文件回环）', R_IF),
    ent('evidence/interface/logs/gen_vision_regen.log', 'vision 前后端生成物一致性', R_IF),
    ent('evidence/interface/logs/gen_vision_diff.log', 'vision 生成物 diff 结果', R_IF),
    ent('evidence/interface/logs/exp_decision_build.log', '决策层接口消费实验构建', R_IF),
    ent('evidence/interface/logs/exp_backend_pipeline.log', '后端流水线 C++ 消费实验', R_IF),
    ent('evidence/interface/logs/exp_vision_contract_consumer.log', '视觉契约 C++ 消费者实验结果', R_IF),
    ent('evidence/interface/logs/nav_experiments_all.log', '导航接口 6 场景全量实验', R_IF),
    ent('evidence/interface/logs/nav_experiments_summary.log', '导航接口 6 场景汇总判定', R_IF),
]
for k in ('healthy', 'nan_yaw', 'no_odom', 'odom_stamp_ahead', 'odom_stops', 'odom_wrong_frame'):
    S['interface'].append(ent(f'evidence/interface/logs/emitter_{k}.log',
                              f'接口场景 `{k}`：伪造 odom 发射器', f'{R_IF}（场景 {k}）'))
    S['interface'].append(ent(f'evidence/interface/logs/nav_node_{k}.log',
                              f'接口场景 `{k}`：被测导航节点日志', f'{R_IF}（场景 {k}）'))
    S['interface'].append(ent(f'evidence/interface/logs/nav_probe_{k}.log',
                              f'接口场景 `{k}`：话题探针（QoS/帧/时间戳）', f'{R_IF}（场景 {k}）'))
for f in ('nav_goal_producer.py', 'nav_pose_emitter.py', 'probe_qos.py', 'run_backend_pipeline.cpp',
          'run_backend_pipeline.sh', 'run_cpp_vision_consumer.sh', 'run_decision_experiments.sh',
          'run_nav_experiments.sh', 'vision_contract_consumer.cpp'):
    S['interface'].append(ent(f'evidence/interface/experiments/{f}',
                              '接口实验源码（实验即代码，随 repro.sh 执行）', '—'))
S['decision'] = [
    ent('evidence/decision_humble_evidence.md',
        '主审亲验：Humble 下补 BT.CPP 4.11.1 构建决策节点 + 冒烟', '见文件内命令（work/dec_humble_*）'),
    ent('evidence/dec_humble_build.log',
        '决策节点 colcon build（Summary: 2 packages finished [48.7s]）', '见 decision_humble_evidence.md'),
    ent('evidence/dec_humble_launch.log',
        '`diesel_decision_node` 冒烟（/decision/prototype_status 5 Hz）', '见 decision_humble_evidence.md'),
    ent('evidence/dec_humble_launch2.log', '决策节点二次冒烟', '见 decision_humble_evidence.md'),
    ent('evidence/dec_node_only.log', '仅决策节点 RUNPATH/依赖探测', '见 decision_humble_evidence.md'),
    ent('evidence/dec_mock_only.log', 'mock 后端探测（空输出）', '见 decision_humble_evidence.md'),
]
S['qa'] = [
    ent('evidence/qa/verification_log.md',
        'evidence 可重跑性核对：findings.json 全部 13 条 high 均有「重跑成功 / 无法重跑 / 结论不成立」结论',
        'python3 evidence/qa/rebuild_index.py（本文件由核对员手写，脚本只索引）'),
    ent('evidence/qa/cross_conflicts.md',
        'gap / build / arch / BRIEF 交叉冲突与裁定（C-1..C-12）', '同上'),
    ent('evidence/qa/rebuild_index.py', '本索引的生成脚本', '—'),
    ent('evidence/qa/evidence_index.json', '本索引（路径 / 性质 / 生成命令 / SHA256）',
        'python3 evidence/qa/rebuild_index.py'),
]
QA_OWN = [
    ('ba01_pkglist_repos.txt',
     '`git archive 490fde0 / 3311fe5` 后按 `<name>` 统计 package.xml（11 个，其中 diesel_decision/diesel_robots 为 0）',
     'git -C work/ws_sentry/src/diesel_decision archive 490fde0 | tar -x -C <tmp>; 同 robots@3311fe5;'
     ' 逐包读取 <name> 后 `colcon list`'),
    ('ba02_build.log', 'dev_head 主仓 colcon build（diesel_decision 无 overlay）',
     'bash -c "source /opt/ros/humble/setup.bash; cd work/dev_head/diesel_decision;'
     ' colcon build --build-base …/ba02/build --install-base …/ba02/install"'),
    ('ba03_build_ros_on.log', '决策 overlay `-DDIESEL_BUILD_ROS=ON`（无 BT4 前缀）→ CMake Error at CMakeLists.txt:86',
     'bash -c "colcon build --cmake-args -DDIESEL_BUILD_ROS=ON"（关键片段存档）'),
    ('ba03_build_ros_on_bt4.log', '决策 overlay + BT.CPP 4.11.1 前缀 → Summary: 1 package finished [27.2s]（rc=0）',
     'colcon build --cmake-args -DDIESEL_BUILD_ROS=ON'
     ' -DCMAKE_PREFIX_PATH=work/dec_humble/prefix/bt4 -Dbehaviortree_cpp_DIR=…/lib/cmake/behaviortree_cpp'),
    ('ba03_ctest_env_matrix.log',
     'dec_humble 的 ctest 在 LD_LIBRARY_PATH 三种情形下的结果（A: 5 failed / B: 9 全过 / C: 5 failed）',
     'cd work/dec_humble/build/diesel_decision; env -u LD_LIBRARY_PATH ctest | LD_LIBRARY_PATH=<native> ctest'
     ' | LD_LIBRARY_PATH=<bt4> ctest'),
    ('ba03_ctest_dec_humble.log', '早先一版 ctest 尾部输出（已被 env_matrix 覆盖，留作过程痕迹）',
     'ctest | tail -4'),
    ('ba04_hz.log', '`ros2 topic hz /localization/state`：average rate 49.989–49.998',
     'ros2 run diesel_localization_ros localization_node + map_server_node（无 map_manifest）; ros2 topic hz'),
    ('ba04_launch.log', '无地图本地化 launch 输出（map 服务不可用、参数打印）',
     '同上（launch 端）'),
    ('ba04_echo_head.txt', '`ros2 topic echo /localization/state` 前三帧（pose_valid=false / state=3 / reason=map unavailable）',
     'ros2 topic echo /localization/state | head -c 3000'),
    ('ba04_tf.log', '`tf2_echo map odom` 输出（0 字节 = 无变换）',
     'ros2 run tf2_ros tf2_echo map odom（15 s 超时）'),
    ('ba07_fatal_stderr.log', 'diesel_sim_livox 改为 FATAL_ERROR 后的 stderr（CMake Error at CMakeLists.txt:41）',
     '把副本里 `message(STATUS "未找到 ${_pkg}，跳过 …")` 改为 message(FATAL_ERROR …) 后 colcon build'),
    ('ba11b.log', '`colcon test --packages-select diesel_vision_backend`：`[ with test failures ]` 但 exit 0',
     'source /opt/ros/humble/setup.bash; cd work/ws_sentry; colcon test --packages-select diesel_vision_backend'),
    ('dec_node_rerun.log',
     '决策节点独立复跑两轮：`/decision/prototype_status` 19.996 / 20.002 Hz，首帧 skill=Hold reason=InvalidWorld',
     'source /opt/ros/humble/setup.bash; export LD_LIBRARY_PATH=$R/prefix/bt4/lib:$R/install/diesel_decision/lib:…;'
     ' export AMENT_PREFIX_PATH=$R/install/diesel_decision:$R/install/diesel_navigation:…;'
     ' ros2 run diesel_decision diesel_decision_node & ros2 topic hz /decision/prototype_status'),
]
S['qa_own'] = [ent(f'evidence/qa/qa_logs/{f}', n, c) for f, n, c in QA_OWN]
S['work'] = [
    ent('evidence/work/ci_runs_diesel_ws.txt', 'diesel_ws 远端 CI 运行记录', 'gh run list（见 report/BRIEF.md）'),
    ent('evidence/work/log_integration_47776246112.txt', 'CI job 47776246112 集成日志',
        'gh run view --log 47776246112'),
    ent('evidence/work/iface_decision_ws', '决策接口实验工作区（本索引只登记目录，不深入 build/install）',
        'bash evidence/interface/repro.sh'),
]
S['reports'] = [
    ent('report/BRIEF.md', '写作要求与「主审已复现并确认的关键事实」', '—'),
    ent('report/outline.md', '报告大纲', '—'),
]

HEADS = [
    ('diesel_decision', 'work/dev_head/diesel_decision'),
    ('diesel_robots', 'work/dev_head/diesel_robots'),
    ('diesel_localization', 'work/dev_head/diesel_localization'),
    ('diesel_simulation', 'work/dev_head/diesel_simulation'),
    ('diesel_ws', 'work/dev_head/diesel_ws'),
    ('diesel_decision@.repos', 'work/ws_sentry/src/diesel_decision'),
    ('diesel_robots@.repos', 'work/ws_sentry/src/diesel_robots'),
    ('diesel_localization@.repos', 'work/ws_sentry/src/diesel_localization'),
    ('pb2025_sentry_nav', 'work/ws_sentry/src/pb2025_sentry_nav'),
    ('image_common', 'work/ws_sentry/src/image_common'),
    ('pr8', 'work/cand_pr8'),
]


def heads():
    out = {}
    for name, rel in HEADS:
        r = subprocess.run(['git', '-C', str(ROOT / rel), 'rev-parse', 'HEAD'],
                           capture_output=True, text=True)
        out[name] = r.stdout.strip() or 'N/A'
    return out


def main():
    idx = {
        'generatedAt': datetime.datetime.now().astimezone().isoformat(timespec='seconds'),
        'generatedBy': 'python3 evidence/qa/rebuild_index.py',
        'team': 'diesel-audit / t3（证据可重跑性与冲突裁定）',
        'scope': '审计证据索引：路径 / 性质 / 生成命令 / SHA256。只读他人证据，不含任何改写。',
        'hashAlgorithm': 'sha256',
        'repoHeads': heads(),
        'counts': {k: len(v) for k, v in S.items()},
        'totalEntries': sum(len(v) for v in S.values()),
        'sections': S,
        '_selfNote': '本文件自身那一条的 SHA256 反映上一版内容（自引用限制），以重跑本脚本后 SHA 稳定为准。',
    }
    out = ROOT / 'evidence/qa/evidence_index.json'
    out.write_text(json.dumps(idx, ensure_ascii=False, indent=2) + '\n')
    print(f'wrote {out}  entries={idx["totalEntries"]}')
    for k, v in S.items():
        print(f'  {k:10s} {len(v)}')


if __name__ == '__main__':
    main()