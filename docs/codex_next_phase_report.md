# P9 后续轮施工汇报

日期：2026-12-09。本轮三件事均已完成。

## 任务 1：敌人特殊机制 — 完成

- `comment_spammer_gull` 的目标筛选只保留 `anglerfish_lamp`，其余塔与饭锅均不选。
- `boss_1` 死亡时对最多 3 个随机存活塔各发射 1 枚碎片，单发 8 伤害，使用 `projectile_paper.png` + `fx_hit_star.png`。
- `overtime_lobster` 血量降到 50% 自动进入第二阶段：`12 伤害 / 2.0 秒`，保留 `armored 0.70` 受伤系数。
- 目标优先级已接入：诱饵碗 > 台灯/被揭示塔 > 普通塔 > 饭锅（饭锅仅作为近终点、无塔可打时的最低优先级，走原有漏怪结算，避免双扣）。
- 敌方远程攻击改为真实投射物：海鸥 `projectile_note`、鱿鱼 `projectile_sardine`、魔镜碎片 `projectile_paper`，命中统一 `fx_hit_star`；近战命中补 `fx_slash`。
- 附带必要修复：`anim.tres` 的动画名实际是 `walk` / `attack`，原代码只认 `default`，导致所有敌人动画不加载；现改为优先 `walk`/`attack` 并回退 `default`。

验证（`tools/combat_check.gd`）：`gull_target_is_lamp=true`、`crab_target_is_bait=true`、`lobster_phase2_damage=12.0 interval=2.0`、`boss_shards_spawned=3`、`enemy_projectile_ok=true`。`tools/enemy_check.gd` 显示全部敌人 `walk=1`、普通攻击 `attack_frames=5`（克隆洪流无攻击帧，符合设计）。

## 任务 2：顶栏饭票方框 — 完成

`scenes/LevelSelect.tscn` 的 `TicketsPanel` 已改为：

- `TicketIcon`：`TextureRect`，使用 `res://assets/art/unified/shared/ui/icons/res_ticket.png`（56×94 布局框）。
- `MealTicketsLabel`：独立计数 Label，仅显示数字，字体为项目 ZCOOL KuaiLe；`LevelSelect.gd` 同步改为 `str(Global.meal_tickets)`。

无头节点检查：`TicketIcon class=TextureRect`、贴图路径正确、`MealTicketsLabel font=res://assets/fonts/ZCOOLKuaiLe-Regular.ttf`。预览图在 `docs/art-diagnosis/ui/levelselect_ticket_fix.png`（按 Godot 实测布局参数与真实贴图/字体合成；沙箱无 X/Unix socket，无法启动真实渲染窗口截图）。

## 任务 3：第 2–6 章地图数据 — 完成

- 用 `tools/chapter_route_analysis.py` 按背景沙路颜色建掩膜，再用距离变换脊线把粗读折线吸附到路中心；坐标按 1672×941 → 1920×1080 的 cover 变换写入 `scripts/ChapterMapData.gd`。
- 车道数：ch2 单横路；ch3 双横路；ch4 横+竖；ch5 双横+竖；ch6 双横+竖。
- 槽位每章 12 个，pad 类型按 sand/stone/shell 轮换；pot 均放在右侧出口侧，hp=20；roster 与 `GameData.ROSTERS` 逐项一致。
- `scripts/GameData.gd` 补齐 `boss_2`–`boss_6` 统一贴图/动画映射与统一 Boss 数据归一化，`boss_N` 不再得到空字典。

| 章 | 车道数 | 槽位数 | pot | roster | boss_id | 最小槽位—车道距离 |
|---|---:|---:|---|---:|---|---:|
| 2 | 1 | 12 | (1840, 483) | 9 | boss_2 | 308.1px |
| 3 | 2 | 12 | (1840, 500) | 9 | boss_3 | 167.9px |
| 4 | 2 | 12 | (1840, 484) | 9 | boss_4 | 230.7px |
| 5 | 3 | 12 | (1840, 510) | 9 | boss_5 | 144.2px |
| 6 | 3 | 12 | (1840, 450) | 9 | boss_6 | 147.4px |

## 验证摘要

1. `Godot_v4.7.2-stable_linux.x86_64 --headless --import`：退出码 0，日志中 `SCRIPT ERROR` / `Parse Error` 计数为 0。仅有沙箱网络监听与编辑器配置目录只读导致的无害错误。
2. 叠加图：`docs/art-diagnosis/chapter_routes/codex_ch2_overlay.png` … `codex_ch6_overlay.png`（背景 + 路线折线 + 槽位圆 + 饭锅点）。
3. `tools/mapdata_check.gd`：`MAPDATA_RESULT=PASS`；五章全部 `in_frame=true`、`edges=true`、每槽位距离均 ≥110px（见上表最小值）。
4. 冒烟运行：level 9/17/25/33/41 分别加载 ch2–6，`lanes=1/2/2/3/3`、`slots=12`、pot 坐标正确，无脚本错误。
5. 第 1 章回归：`ChapterMapData.gd` 第 1 章条目与施工前副本逐字节一致；`git diff --no-index` 仅显示 ch2–6 五条空条目被替换（131 行新增、5 行删除）。

## 路径说明

沙箱将 `~/workspace/your_files` 挂载为只读（复制返回 `Read-only file system`），因此叠加图实际写在项目内 `docs/art-diagnosis/chapter_routes/`；内容与命名与任务要求一致，可在有写权限的环境直接复制到 `~/workspace/your_files/art-diagnosis/chapter_routes/`。

## 竖路加锅轮

日期：2026-12-09。本轮只改第 4/5/6 章竖路锅位。

- 数据：`scripts/ChapterMapData.gd` 为 ch4/5/6 新增 `extra_pots`，位置分别为 `(894, 968)`、`(906, 968)`、`(879, 968)`；竖路折线末点同步收束到该锅心，锅底约在 y=1074，完整落在 1080 画面内。ch1–3 数据未动。
- 逻辑：`Game.gd` 按 `extra_pots` 实例化额外 `PotTarget`；额外锅通过 `PotTarget.setup_linked()` 共享主锅 HP 对象，主锅 `hp_changed` 驱动所有锅同步三态外观，漏怪仍只走主锅统一结算。
- 叠加图：`docs/art-diagnosis/chapter_routes/codex_ch4_overlay.png`、`codex_ch5_overlay.png`、`codex_ch6_overlay.png` 已加橙色 `P2` 锅位标记（`tools/chapter_slot_gen.py`）。

验证摘要：

1. `Godot_v4.7.2-stable_linux.x86_64 --headless --import`：退出码 0，`SCRIPT ERROR` / `Parse Error` 计数 0（仅有无害的沙箱网络监听与编辑器配置只读报错）。
2. `tools/pot_check.gd`：`ch4 count=2 coords=["PotTarget@(1840.0,484.0)","PotTargetExtra1@(894.0,968.0)"]`、`ch5 count=2 coords=["PotTarget@(1840.0,510.0)","PotTargetExtra1@(906.0,968.0)"]`、`ch6 count=2 coords=["PotTarget@(1840.0,450.0)","PotTargetExtra1@(879.0,968.0)"]`，三章均 `same_hp_source=true hp_sync=true texture_sync=true`；ch1–3 均 `count=1`；`POT_RESULT=PASS`。
3. `tools/mapdata_check.gd`：五章全 PASS，ch4/5/6 `extra_pots=1`，竖路末点与锅心对齐。`tools/game_smoke.tscn` 加载 level 25/33/41 无脚本错误。
