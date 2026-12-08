# 证据索引（人读版）

> 机器可读权威版本：`evidence/qa/evidence_index.json`（95 条，含 `path` / `nature` / `generatedBy` / `sha256` / `bytes`，由 `evidence/qa/rebuild_index.py` 于 2026-12-08 13:29 重建；唯 `evidence_index.json` 自身条目为自引用哈希，属已知限制）。
> 本文件只做分组导览与"每个结论该看哪份证据"的映射；哈希与条目数以 JSON 为准。

## 1. 分组与规模

| 组 | 条数 | 内容 |
|----|-----:|------|
| baseline | 3 | 工具链指纹、`.repos` 导入日志、44 包清单 |
| build | 7 | 构建矩阵主表、结构化发现 `findings.json`、`repro.sh`、40 个日志 |
| vehicles | 13 | 三兵种 + 仿真的启动/构建/探针日志 |
| gap | 4 | 171 条差距表、发布缺口、文档漂移、交叉核对 |
| arch | 1 | 架构取证 A1–A20 / B / C |
| interface | 39 | 接口矩阵、契约缺陷、24 个实验日志、6 个实验脚本、`repro.sh` |
| decision | 6 | 决策 Humble 构建/冒烟证据 + 3 个运行日志 |
| qa | 4 | QA 复核日志、交叉冲突裁定、索引生成脚本与索引本身 |
| qa_own | 13 | QA 自取证日志（BA-01…BA-11 复核） |
| work | 3 | CI 运行记录、CI 集成日志、决策接口实验工作区 |
| reports | 2 | `report/BRIEF.md`、`report/outline.md` |

## 2. 结论 → 证据映射

| 报告结论 | 主证据 | 辅助证据 |
|---------|--------|---------|
| Q1 设计已变更 / 文档滞后 | `evidence/arch/arch_findings.md` B 节 | `evidence/gap/doc_drift.md` §1–§2 |
| Q1 只实现一部分 | `evidence/gap/gap_matrix.md`（171 行） | `evidence/gap/release_gap.md` 逐仓节 |
| Q1 明显偏差（固件死值 / 时钟域 / 无地图 / 门控口径） | `evidence/interface/contract_findings.md` F-06/F-11；`evidence/arch/arch_findings.md` A14/A20 | `evidence/qa/cross_conflicts.md` C-2/C-4；`evidence/interface/logs/exp_vision_contract_consumer.log` |
| Q2 装配缺口 | `evidence/build/findings.json` BA-06；`evidence/build/logs/A0_import_repos.log` | `evidence/qa/verification_log.md` BA-06 |
| Q2 版本治理 | `evidence/arch/arch_findings.md` A16/A17；`evidence/build/logs/A0_import_repos.log` | `evidence/gap/release_gap.md` diesel_ws 节 |
| Q3 哨兵构建矩阵 | `evidence/build/build_matrix.md` §3；`evidence/build/logs/A1_build_all.log`、`A3_colcon_test.log` | `evidence/qa/verification_log.md` BA-11 |
| Q3 三集合差集 | `evidence/build/build_matrix.md` §2.4；`evidence/build/logs/D_launch_navsim_fixed.log` | `evidence/arch/arch_findings.md` A2 |
| Q3 步兵 / 重装 | `evidence/build/logs/B_build_infantry.log`、`B_launch_infantry.log`、`C_launch_heavy.log` | `evidence/qa/cross_conflicts.md` C-9 |
| Q4 接口分布 0/5/8/11/0 | `evidence/interface/interface_matrix.md` §一 | `evidence/interface/repro.sh` |
| Q4 前 5 阻断断链 | `evidence/interface/interface_matrix.md` §六 | `evidence/interface/contract_findings.md` F-01/F-05b/F-11+F-08/F-07+F-12/F-03 |
| Q4 运行时错读（不校验 goal / 不判超时） | `evidence/interface/logs/nav_experiments_all.log` | `evidence/interface/logs/nav_node_odom_stops.log`、`emitter_odom_stops.log` |
| Q5 四里程碑 | `evidence/build/build_matrix.md` §1 | `evidence/gap/release_gap.md` 结论段 |
| Q5 P0/P1/P2 | 本报告 §6.3 | `evidence/arch/arch_findings.md` C 节；`evidence/interface/interface_matrix.md` §六 验收命令 |
| Q5 环境可见性（setup.bash 不生效、colcon test 不可跑） | `evidence/qa/qa_logs/dec_node_rerun.log` | `evidence/decision_humble_evidence.md` §3（已同步更正为 20 Hz） |
| 可复跑性缺口 G-1..G-5 | `evidence/qa/cross_conflicts.md` C-11 | `evidence/build/repro.sh`、`evidence/interface/repro.sh` |