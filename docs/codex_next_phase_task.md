# 任务：P9 后续轮 — 敌人特殊机制 + 饭票方框 + 第 2–6 章地图数据

项目：`~/workspace/big-fat-fish`（Godot 4.7.2 塔防）。第 1 章垂直切片已完成并验收（见 `docs/p9_integration_taskbook.md` 与 `scripts/ChapterMapData.gd` 第 1 章条目，那是你的格式样板）。本轮做三件事，全部做完再汇报。

## 冻结约束（不要改）
- 设计分辨率 1920×1080；路宽 150；塔 115 / 普通敌人 78 / Boss 140；固定槽位（垫 Ø128），不用网格。
- 旧资产、旧路径不要删。不改已冻结的数值与玩法方向。

## 任务 1：敌人特殊机制补完
按设计文档 `~/workspace/apps/croli/bigfatfish-enemy-attacks.md`（只读，在项目外）接入以下上轮未完项：
- 海鸥（comment_spammer_gull）只攻击台灯塔（anglerfish_lamp）的目标筛选
- 魔镜 Boss（boss_1）死亡后分裂出 3 个目标的碎片攻击
- 龙虾（overtime_lobster）破壳后自动切换第二阶段（12 伤害 / 2 秒冷却）
- 攻击目标优先级体系：诱饵碗（bait_rice_bowl）最高优先，其次台灯揭示塔、普通塔、饭锅（按设计文档的排序实现）
- 敌方远程投射物统一视觉与命中特效（用 `assets/art/unified/shared/fx/` 已有贴图，如 projectile_note/projectile_sardine/fx_hit_star/fx_slash，把上轮未接完的命中特效路径补齐）

## 任务 2：顶栏饭票计数方框修复
顶栏饭票计数现在显示成方框"□"。上轮结论：现有 UI 复用了旧 Label 结构、没有独立的统一资源图标节点，当时没敢硬改。本轮请正式处理：用 `assets/art/unified/shared/ui/icons/res_ticket.png` 做图标 + 独立计数 Label（字体用项目已有的 ZCOOL KuaiLe），保持顶栏其余布局与脚本绑定不破。改完截图自检方框消失。

## 任务 3：第 2–6 章地图数据（本轮重点）
`scripts/ChapterMapData.gd` 中第 2–6 章的 lanes/slots/pot/roster 现在是空的。按第 1 章条目的结构补全：
- 背景：`assets/art/unified/ch{N}/bg/bg_ch{N}.webp`，原图 1672×941（background_source_size 如实填），车道数 2/3/4/5/6 章分别为 1/2/2/3/3 条，全部画在背景里。
- **路线必须贴合背景里画好的沙路**。量法建议：写 Python+PIL 脚本分析背景图（沙路是浅沙色、水体是青绿色，按颜色逐列/逐行求沙带中心），或任何可靠方法；每条车道给一条折线（设计坐标，进出屏幕边缘）。
- 槽位：每章 10–14 个，垫心距任何车道折线 ≥ 110px（不得压路），避开顶栏（y<110）和底部塔卡区（y>940）的主区域，pad 类型在 sand/stone/shell 间合理分配。
- 饭锅 pot：放在车道汇合的出口侧（参照第 1 章在右侧出口的做法；若某章车道出口不在右侧，按图实际出口放），hp 与第 1 章一致（20）。
- roster / boss_id：从 `scripts/GameData.gd` 的 ROSTERS 与 Boss 定义读取，不要编造敌人 id。

## 验证（必须做，证据写进汇报）
1. Godot 无头导入零脚本错误：`~/workspace/apps/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --import`
2. 每章生成一张叠加图（背景 + 路线折线 + 槽位圆 + 饭锅点）保存到 `~/workspace/your_files/art-diagnosis/chapter_routes/codex_ch{N}_overlay.png`，供人工核对路线是否压在沙路中央。
3. 数据自检脚本输出：每章每槽位到最近折线的距离（应全部 ≥110px）、每条折线点是否都在画面内。
4. 第 1 章回归：导入后第 1 章数据不得被改动（git diff 应只涉及第 2–6 章条目与本轮相关文件）。

## 汇报
写到 `docs/codex_next_phase_report.md`：三件事逐项完成/未完成与原因、验证输出摘要、每章的车道数/槽位数清单。汇报要短，不要贴大段代码。
