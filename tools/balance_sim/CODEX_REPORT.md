# CODEX_REPORT — 大肥鱼塔防无头平衡仿真

## 做了什么
- 新建 `sim/run.py`：`python -m sim.run --level L1 --seed 42 --runs 100 --out out/` 输出 `out/runs.csv`（100 行，含结局/波次/白饭/时长/漏怪/每塔伤害与占比/击杀/眩晕 uptime/最低移速/每波经济）和 `out/report.md`。
- 补全 `sim/engine.py`：结果、每塔统计、控制指标、经济序列；默认塔位读取 `levels.json`，所有塔/敌人/波次数值仍来自 CSV。
- 性能优化（未改规则）：位置缓存、每塔射程路径区间 `[s_lo,s_hi]`、无事件 tick 批量推进。`SimOptions(batch_movement=False, range_span=False)` 可关闭对照；100 组配置开启/关闭结果逐项一致。
- 更新 `ASSUMPTIONS.md`：补充跑批 seed、伤害/击杀结算、波次语义、统计口径与优化等价性。

产物：`sim/run.py`、`sim/engine.py`、`out/runs.csv`、`out/report.md`、`ASSUMPTIONS.md`、本报告。

## DoD 验证（实际命令与输出摘要）

**1. 退出码 0 + 两次输出逐字节一致**
```
$ python3 -m sim.run --level L1 --seed 42 --runs 100 --out out/
wrote out/runs.csv and out/report.md (100 runs)      # exit 0
$ python3 -m sim.run --level L1 --seed 42 --runs 100 --out /tmp/bf_sim_dod1.YAzM85
$ diff -q out/runs.csv  /tmp/.../runs.csv      # exit 0
$ diff -q out/report.md /tmp/.../report.md     # exit 0
ebbaec6e...48568b34  out/runs.csv   == 副本 runs.csv
a7cf7fcd...2dd13512  out/report.md  == 副本 report.md
```
report.md 无时间戳或墙钟内容，两次调用 SHA256 相同。

**2. report.md 含 6 类指标**
```
$ grep '^## ' out/report.md
## 通关率
## 结束时波次分布
## 剩余白饭            # 均值/p10/p50/p90/min/max
## 每塔伤害占比        # 每塔平均伤害、占比、平均击杀
## 控制指标            # 峰值眩晕 uptime、最低移速比例
## 经济序列（每波开始/结束白饭均值）
```

**3. 4 条不变式 self-test 回归**
```
$ python3 -m sim.asserts --self-test
self-test permastun: correctly rejected -> [stun_uptime] ... 80.6% (cap 60%)
self-test slow_stacking_mult: correctly rejected -> [slow_no_stack] ... 1490 ticks
self-test chef_mutual_copy: correctly rejected -> [chef_no_mutual_copy] ...
self-test exponential_economy: correctly rejected -> [economy_not_exponential] ...
SELF-TEST PASSED: all 4 broken scenarios were rejected     # exit 0
$ python3 -m sim.asserts
all invariants hold for L1 default config (outcome=win, peak stun uptime=2.8%, min speed ratio=0.60)
```

**4. 4 种塔的全部数值被读取；副本删 `cost_rice` 启动报错**
```
OK: 4 towers, 13 numeric fields each read from towers.csv
  chef:    cost=150 dmg=10 interval=1   range=170 slow=0  stun=0   copy=0.8x2
  fridge:  cost=70  dmg=2  interval=1   range=140 slow=40 stun=0   copy=0x0
  gong:    cost=80  dmg=0  interval=3   range=150 slow=0  stun=0.8 copy=0x0
  pitcher: cost=50  dmg=12 interval=0.8 range=180 slow=0  stun=0   copy=0x0
temp copy without cost_rice: exit 2
stderr: data error: towers.csv: missing columns ['cost_rice']
OK: original data/towers.csv unchanged 2c25d3029cb55b3e
```
只改 `/tmp` 副本；原文 SHA256 前后一致。

**5. 单次战斗 < 50 ms**
```
L1 single battle x50: min=30.77 ms median=31.52 ms p90=32.59 ms max=35.41 ms
all_under_50ms=True
```
（仅计时 `simulate()`，不含数据加载；50 次均达标。）

## report.md 全文
```markdown
# L1 平衡仿真报告

## 运行配置
- 关卡: L1
- 塔位: S1=饭团投手鱼, S2=冰箱鱼, S3=铁盆锣鱼, S4=饭团投手鱼, S5=主厨鱼, S6=饭团投手鱼
- seed: 42 (第 i 次运行使用 seed+i-1, i=1..100)
- 运行次数: 100
- 起始白饭: 500.0; 建塔花费: 450.0

## 通关率
- 通关 100/100 = 100.00%
- 结局分布: win=100

## 结束时波次分布
| 波次 | 次数 | 占比 |
| --- | --- | --- |
| 10 | 100 | 100.00% |

## 剩余白饭
| 均值 | p10 | p50 | p90 | 最小 | 最大 |
| --- | --- | --- | --- | --- | --- |
| 912.00 | 912.00 | 912.00 | 912.00 | 912.00 | 912.00 |

## 每塔伤害占比
| 塔位 | 塔 | 平均伤害 | 伤害占比 | 平均击杀 |
| --- | --- | --- | --- | --- |
| S1 | 饭团投手鱼 | 2374.20 | 68.90% | 84.00 |
| S2 | 冰箱鱼 | 435.60 | 12.64% | 8.00 |
| S3 | 铁盆锣鱼 | 0.00 | 0.00% | 0.00 |
| S4 | 饭团投手鱼 | 0.00 | 0.00% | 0.00 |
| S5 | 主厨鱼 | 636.20 | 18.46% | 21.00 |
| S6 | 饭团投手鱼 | 0.00 | 0.00% | 0.00 |

## 控制指标
| 指标 | 均值 | 最小 | p50 | 最大 | 说明 |
| --- | --- | --- | --- | --- | --- |
| 峰值眩晕 uptime | 2.83% | 2.83% | 2.83% | 2.83% | 不变式上限 60% |
| 最低移速比例 | 0.6000 | 0.6000 | 0.6000 | 0.6000 | 越快越强；减速下限 0.35 |

## 经济序列（每波开始/结束白饭均值）
| 波次 | 开始 | 结束 | 净增 |
| --- | --- | --- | --- |
| 1 | 50.00 | 90.00 | 40.00 |
| 2 | 90.00 | 146.00 | 56.00 |
| 3 | 146.00 | 186.00 | 40.00 |
| 4 | 186.00 | 258.00 | 72.00 |
| 5 | 258.00 | 336.00 | 78.00 |
| 6 | 336.00 | 424.00 | 88.00 |
| 7 | 424.00 | 526.00 | 102.00 |
| 8 | 526.00 | 630.00 | 104.00 |
| 9 | 630.00 | 746.00 | 116.00 |
| 10 | 746.00 | 912.00 | 166.00 |
```

## 最影响结果的 3 个假设
1. **主厨鱼「最强」判定**：DPS 优先、纯控制塔用控制分排序；复制系数 0.8、最多 2 层、不复制主厨。默认 S5 因此复制 S4 投手鱼，直接决定 18.46% 的伤害占比。
2. **眩晕递减抗性**：1 秒内连锁再晕按 ×0.5 递减、下限 25%，配合 60% uptime 不变式。它决定控制强度与峰值眩晕指标。
3. **漏怪与饭锅生命**：漏 1 怪扣 1 点、`pot_hp=10`，用于判定 fail；默认 L1 无漏怪，但这是通关/失败边界的关键假设。
