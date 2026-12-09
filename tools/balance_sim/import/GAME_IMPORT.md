# 游戏本体数据导入说明（data_game/）

数据源：用 Godot 4.7.2 无头模式运行 `qa/dump_scene.tscn`，直接调用游戏本体
`GameData` / `ChapterMapData` 导出 `import/game_data.json`（塔 10、敌人 10、
Boss 6、关卡 48、章节地图 6），再由 `import/import_game_data.py` 转换成本
目录的四件套。波次编成是游戏内 `generate_wave_composition` 的原样输出
（含其确定性 RNG 结果），不是仿真器自编的。

## 单位与规则映射（均已对照游戏代码核实）

- 1 格 = 64px：塔射程/半径 = 格数 × 64（BaseTower TILE_SIZE）。
- 敌人速度 px/s = 本体 speed × 64；章节速度倍率 1.03^(章-1) 存入
  levels.json 的 `speed_mult`，不烘焙进 enemies.csv。
- 敌人血量 = 基础 × 1.35^(章-1) × 关内倍率（每关 +6%、每波 +2%）：
  合并为 levels.json 的 `hp_mult_by_wave`。
- 击杀奖励章节倍率 1 + 0.2×(章-1) → `reward_mult`（游戏在结算时取整，
  仿真保留小数）。
- 出怪间隔全关统一 0.8s（Game.tscn SpawnTimer），首只立即出；
  编成顺序 = 名册顺序；多车道按全局轮询光标分配（WaveSpawner
  lane_cursor 跨波不清零）——引擎已按此实现多车道。
- 每波守住奖励 30 + 5×波次（Game.gd）→ `wave_income_base/per_wave`。
- 漏怪伤害 = 敌人 leak 值（Boss 5–10）→ enemies.csv 新增 `leak` 列；
  饭锅 HP = 20（ChapterMapData），竖路副锅共享同一 HP。
- 主厨邻接按游戏本体规则：塔间距离 ≤ 96px（BaseTower
  _strongest_adjacent_tower_damage）。

## 近似与未建模（重要）

- **开局一次性建塔**：仿真沿用原模型，建塔只在开局用起始白饭完成；
  游戏实战中可波次间续建、升级、选分支、用技能/天赋、剩饭回收
  （每波 30% 结转）。因此通关率是**下限估计**，不是实战难度。
- 默认阵容由转换器贪心生成：按伤害优先序
  投手→水母→投手→埋雷→守锅→办公室→锣→冰箱→投手→主厨→诱饵碗，
  每座塔放进「以其自身射程计覆盖路径最长」的空槽；射程够不到任何
  车道的塔不建；主厨仅当能复制到已建塔时才建。（原控制优先序在
  槽位几何修复后打出过 0/48：起始白饭先买 0 伤害的锣会饿死输出，
  故改序并在此留档。）
- 槽位几何已于 2026-12-09 修复（ChapterMapData.gd 六章 72 槽重做，
  距路径中心线 140–222px 分层、间距 ≥150px、垫边不压路），本数据集
  为修复后版本。
- 2026-12-09 三项决定（Sato 授权 Muse 定）：冰箱 slow_radius/range
  本体改 2.5 格（仿真 range/splash 均为 160）；主厨邻接本体与仿真
  同步改 280px、复制系数定 0.8（本体 copy_ratio 已改）；levels.json
  新增 `build_plan`（完整购买序列：优先级 + 伤害填充轮换），引擎
  开局买可负担前缀、每波收入后按序续购，主厨在每次续购后按当前
  全场阵容重新解析（与本体逐发动态复制一致）。
  run.py 的报表已改为统计全部建成塔位（此前只统计开局塔）。
- 2026-12-09 平衡调优轮（详见 out_game/REPORT.md）：引擎新增波次中
  购买（每 2 秒）、购买延后语义（买不起的延后、不再队头阻塞）、
  升级建模（levels.json 的 upgrades 表 = GameBalance 成长表，主厨
  复制升级后数值）；规划器改为按车道均衡覆盖 + 短车道加权，组合
  阵容顺序改为控制前置；levels.json 每关含 damage/spam 两种对照
  打法（plans 字段），`verify_balance.py` 用三打法断言「无脑不能
  通关、组合才能通关」。本体数值多处调整（章节血量成长 1.10、
  投手 9 伤/65 价、龙虾 200 血、起始白饭 100/章等）与槽位距离带
  收紧到 144–202px，均已同步回游戏代码，转换器 CHAPTER_HP_GROWTH
  默认值随之为 1.10（与 GameBalance 保持一致）。
- 2026-12-09 第二轮（Sato：裸组合也要全通）：规划器改为全局贪心
  （按边际收益逐对选塔位）且覆盖只计伤害塔——旧口径下 0 伤害的
  冰箱/锣在纸面上与水母同等「覆盖」，会把伤害塔挤出黄金槽（第 6
  章水母曾被流放到地图东缘、竖车道漏 18/19）；控制塔按自身窗口
  打折计分。data_game 的最终阵容由 import/merge_bestof.py 生成：
  两代规划器（旧逐塔顺序版在转换器备份中）逐关逐打法模拟取优
  （本轮实际只换了 G40 的 combo/damage 布局）。本体同步改动：
  第 6 章 4 个槽位移位修复竖车道防线（slot_02/03/09/10，≤74px）；
  锣眩晕 2.4→1.8s（2.4 时升 2 级间隔 2.25s<眩晕时长造成永控、
  眩晕抗性永不触发——本体同样有此 bug）；冰箱减速 0.45→0.55。
  定稿验证：combo 48/48、damage 48/48（裸模打平，原因见
  verify_balance.py 文件头）、spam 21/48 且 Boss 关全灭。
- 2026-12-09 第三轮（根治敌人打塔）：BaseEnemy 近战攻击范围
  64→170px（原范围下塔位离路 140–222px、敌人永远打不到塔，
  整套打塔/禁用/诱饵仇恨系统等于不存在）；仿真引擎新增打塔
  建模——enemies.csv 新增 atk_dmg/atk_interval/atk_range/
  lamps_only 四列（dump 的 ENEMY_ATTACKS 表镜像 BaseEnemy.
  _configure_attack_stats，改一处同步另一处），引擎按本体规则
  结算：蓄力 26 tick 落点、眩晕取消蓄力、仇恨优先级诱饵>台灯>
  最近、塔血量按造价 60/100/150、禁用 480 tick 后半血返回、
  塔伤害跨波持久（tstate 由 simulate 持有）。占位数据无 atk 列
  时默认 0（不打塔），L1 基线逐字节不变。经典规划器保留在
  tuning/converter_classic.py（其组合阵容带诱饵坦克位变体），
  merge_bestof 照常逐关取优（本轮取了 G37/G40 的 combo 与
  G40 的 damage）。定稿：combo 48、damage 48、spam 21；纯伤害
  未被拉开的原因（禁用反馈环）见 REPORT.md 第三轮。
- 守锅 DoT 按瞬时伤害计；埋雷按瞬发范围伤害计；水母链电以 64px
  溅射代替；办公室 3 名帮手伤害合并为单体；冰箱常驻光环以每秒刷新
  计、剩饭储存未建模；诱饵碗引诱以眩晕 3 秒/30 秒一次近似；
  台灯鱼的伤害光环 +10% 与显形**未建模**（数据行保留，仿真中为
  纯功能位、不产生伤害，默认阵容不选）。
- 敌人特殊机制（镜面、分裂、沉默、飞行等 traits）只记录在
  enemies.csv 的 traits 列，引擎未实现其战斗效果。
- 主厨复制系数取游戏本体 **0.5**（GameData copy_ratio），与仿真器
  原任务书规格 0.8 不一致——按本体为准，待 Sato 确认。
- 已知本体差异：游戏里一波在「最后一只怪刷出」时即结算奖励并发
  下一波（怪可跨波叠场），仿真按原规格等本波怪全部解决才进下一波。

## 引擎改动（向后兼容，data/ 的 L1 结果逐字节不变，已回归验证）

- 多车道：levels.json 可选 `paths`；敌人带 lane 属性；塔的射程跨度
  按车道分别计算；出怪轮询光标跨波持久。
- enemies.csv 新增必填列 `leak`（data/ 占位数据已补 1）。
- Level 新增可选字段：`hp_mult_by_wave`、`speed_mult`、`reward_mult`、
  `wave_income_base`、`wave_income_per_wave`，缺省即旧行为。
- chef.py：复制者判定改为数据驱动（copy_max_layers > 0），不再写死
  塔 id —— data_game 中主厨 id 为 distillation_tower。

## 经济重构（2026-12-09）

转换器常量已与新 GameBalance 对齐：wave_income 24+4/波、升级价格倍率
[1.25, 1.75, 2.25]；起始白饭直接读 dump 的新公式。引擎新增剩饭账本与
修理决策（SimOptions.repair_mode / storage），SimResult 带 econ_* 账本
字段与 total_* 经济指标；verify_balance.py 含经济不变量断言。

## 2026-12-10 敌人打塔补全轮

ENEMY_ATTACKS 镜像表补齐 boss_2–6（200 射程；boss_5 为 9999 全场）。引擎新增：蜗牛光环（冷却重置时按活蜗牛 128px 距离缩放）、Boss 分阶段（boss_1 碎片走 seed RNG，碎片瘫痪不触发即时修理；boss_5 二阶段 20/5.0，混乱未建模）、鳝鱼咬中吃饭成长、吞金兽每秒扣 3 饭、霉王每 20s 腐坏清剩饭（计入 expired）。外包商拐走、霉王刷霉团未建模。L1 基线逐字节不变，自检全过。

## 2026-12-10 G40 修复轮

GameData 对 level 40、wave ≤ 4 加编成 ×0.8（dump 已反映：第 1–3 波 23 只、第 4 波 24 只）。merge_bestof 判定口径与 verify 对齐（combo/damage 修理=key），并新增有界局部搜索回退：两规划器都过不了的关（spam 除外）对候选阵容做移动/交换重排，保留过关者；本轮仅 G40:combo 触发并命中（经典候选的建造槽位交换：办公室 S10→S11、S10 改投手）。
