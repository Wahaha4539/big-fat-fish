# 任务：完成大肥鱼塔防无头战斗仿真器（在已有代码上继续）

工作目录：`~/workspace/big-fat-fish/tools/balance_sim/`（Godot 工程内的独立 Python 工具，已有 `.gdignore`）。

## 现状（已完成，不要重写）
- `data/`：towers.csv（4 塔）、enemies.csv（3 敌人）、waves.csv（L1 共 10 波）、levels.json（6 槽位+邻接+S 路径）已就绪，loader 严格校验（缺字段/缺行启动报错）。
- `sim/`：loader.py、model.py、chef.py（建造时复制解析：不抄主厨、上限 2 层）、engine.py（1/60 固定步长最小可用版）、asserts.py（4 条不变式 + --self-test 已全部通过）、metrics.py 已存在。
- `ASSUMPTIONS.md` 已有初版。

## 设计意图（必须遵守，不得自行"优化"）
- 减速取最强、不叠加，下限 35% 基础移速。
- 眩晕递减抗性，任意单位累计眩晕 uptime ≤ 60%。
- 主厨鱼复制系数 0.8；不复制主厨鱼；最多叠 2 层。
- 白饭经济不得呈指数增长。
- 所有数值外置 CSV，代码内不得硬编码塔/敌人/波次数值。
- 确定性：同 seed + 同配置结果逐位一致；禁止 time/系统随机源；固定优先级遍历。
- Python 3.11，仅标准库（可选 numpy/pandas 但无它们时必须能降级运行）。无图形/音频/联网依赖。

## 你要补完的交付物
### A. 仿真内核补全（sim/engine.py 等）
输入「关卡 + 塔位配置」，输出一次战斗结果，必须包含：
- 结果：通关/失败、结束时波次、剩余白饭、总时长、漏怪数
- 每塔：总伤害、伤害占比、击杀数
- 控制指标：峰值眩晕 uptime、最低移速比例
- 经济序列：每波开始/结束的白饭数

### B. CLI 与报告（新建 sim/run.py）
```
python -m sim.run --level L1 --seed 42 --runs 100 --out out/
```
- 输出 `out/runs.csv`（每行一次运行的全部指标）与 `out/report.md`
- report.md 至少包含：通关率、结束时波次分布、剩余白饭均值/分位数、每塔伤害占比、峰值眩晕 uptime、最低移速比例

### C. 完成定义验证（逐条跑并留证据）
1. `python -m sim.run --level L1 --seed 42 --runs 100` 退出码 0；连跑两次（输出到不同目录）后 `diff` 逐字节一致（report.md 若含时间戳须去掉，保证可复现）
2. report.md 包含上述 6 类指标
3. `python -m sim.asserts --self-test` 4 个违规场景全部报错（现状已通过，回归确认）
4. towers.csv 4 种塔数值全部被代码读取（删 cost_rice 应启动报错——用副本验证，不要动原文件）
5. 单次战斗仿真耗时 < 50 ms（实测并报告）

### D. ASSUMPTIONS.md 补全
把本轮你新做的假设补进去，并在最终汇报里列出「最影响结果的 3 个假设」。

## 边界
- 不改玩法规则、不新增塔/敌人品种、不做平衡调优、不做 UI/渲染、不接引擎。
- 先跑通第一章 L1 这一关、一套默认塔位配置即可（塔位配置放 data 或 levels.json，不要硬编码在代码里）。

## 交付方式
全部做完后，把汇报写到 `tools/balance_sim/CODEX_REPORT.md`：做了什么、每条 DoD 的实际命令输出摘要、report.md 全文、最影响结果的 3 个假设。汇报要短。
