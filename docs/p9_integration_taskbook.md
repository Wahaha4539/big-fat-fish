# P9 开发集成任务书：第 1 章垂直切片

> **给 Sonnet 的施工图。** 本文件只描述实现任务，不包含代码实现，也不重新讨论已冻结方向。
>
> 目标：第 1 章使用统一风新背景、固定路线、固定槽位、10 座塔、敌人动画、投射物/特效、饭锅和浮动 HUD，完成一章可玩的垂直切片。第 2–6 章本轮不定具体坐标，但数据格式必须能做到“只换背景、路线、槽位、名单”。
>
> 已冻结：单一俯视视角 + 水平翻转；设计分辨率 1920×1080；一屏全图、UI 浮层覆盖；路径宽 150px；塔 115px、普通敌人 78px、Boss 140px；接触阴影由引擎绘制；不显示网格；固定槽位。
>
> 敌人攻击规则来源：`~/workspace/apps/croli/bigfatfish-enemy-attacks.md`。其中塔 HP 分档、禁用 8 秒/30% 成本修复、攻击分类、目标、伤害和冷却是本轮接入依据。

---

## 1. 当前代码基线

以下事实已读取仓库后确认，施工不得把旧 API 的调用方漏掉。

| 文件 | 当前函数/行为 | 需要改造 |
|---|---|---|
| `scenes/Map.gd` | `generate_map()` 随机生成 64px 网格路线；`_build_lanes()`、`_make_h_single()` 等生成折线；`_build_buildable_tiles()` 生成可建格；`get_paths()` 返回格点；`is_buildable(Vector2i)` 查询格子；`_draw()` 绘制网格、装饰、路径、程序饭锅 | 改成静态章数据；保留兼容查询和 `get_paths()`；删除随机路线、随机可建格、网格与程序装饰绘制；新增槽位查询/占用和统一背景层 |
| `scenes/enemies/BaseEnemy.gd` | `setup()` 读 `assets/art/sprites/enemies/<id>.png`；`_load_walk_sets()` 读旧三向 8 帧；`_process()` 沿 `path_points` 移动；`take_damage()`、`_die()`、`_reach_end()` 已接池化和漏怪信号；`_draw()` 自画阴影/emoji fallback | 使用 unified 单向静态图与 `anim.tres`；以 `AnimatedSprite2D` 播放 walk/attack；加入攻击状态机、strike 帧结算、塔目标与饭锅目标；阴影移到共享节点；保持池化、分裂、特殊能力和漏怪信号 |
| `scenes/towers/BaseTower.gd` | `_refresh_body()` 读旧 `sprites/jobs` 正/侧/背 idle/video；`_fire_at_target()` 立即造成效果；`_start_attack_anim()` 仅按旧数组换帧；`_draw()` 画阴影、底圈、等级星 | 使用统一静态图和 5 帧攻击动画；把实际结算延至出手帧 index 3；按 `spawn_px` 放投射物；加入塔 HP、禁用、修复；显示分支徽章；等级 pips 保留 |
| `scenes/Game.gd` | `CHAPTER_BACKGROUNDS` 读旧 `assets/art/bg_chN.png`；`_ready()` 设置背景后调用 `map.generate_map()`；`add_tower()` 只扣米并创建塔；`_on_enemy_leaked()` 直接扣 `Global.bowls`；`_victory()`/`_defeat()` 处理胜负 | 读 unified 背景；由 Map 管饭锅和槽位；`add_tower()` 接受槽位而非任意像素；漏怪伤害饭锅实体并同步 bowls；不破坏现有胜负流程 |
| `scenes/HUD.gd` | `_try_place_tower()` 把点击转 64px `Vector2i`；`_cooker_point()` 从格点取终点；`TOWER_ICONS`、按钮和资源控件使用 emoji；`_fit_to_viewport()` 已按 1920×1080 缩放；教程引用“地砖” | 改为固定槽位命中；图标改 `TextureRect`/按钮 icon；切图九宫格；头像和饭锅状态接入；教程目标改“槽位”；保留信号、冷却和能力逻辑 |
| `scenes/WaveSpawner.gd` | `_spawn_next_enemy()` 取 `map.get_paths()`，按 `lane[0] * 64 + (32,32)` 出生；`_convert_path_to_pixels()` 做同样转换；round-robin 分路 | Map 直接返回设计分辨率像素点；删除二次 64 转换；保留 round-robin 和 `enemy.setup()` |
| `scripts/GameData.gd` | `ROSTERS[1]` 为 9 种普通敌人；最后一波写入 `boss_1`；普通 `ENEMIES` 不含 `boss_1`；塔/能力/天赋图标是 emoji | 增加统一资源映射与 Boss 归一化入口；不改本轮平衡数值；把 UI 图标字段改为资源 key 或由 HUD 映射 |
| `scenes/Game.tscn` | `BackgroundLayer/Background` 是全屏 `TextureRect`；Map、WaveSpawner、EnemyContainer、TowerContainer、ProjectilesContainer、HUD 已存在 | 保留节点名供现有代码使用；确认背景 TextureRect 在 Map 后面、HUD 在最上面；增加饭锅实体/共享阴影所需节点 |
| `scenes/enemies/BaseEnemy.tscn` | 只有 `Sprite` 和 `HealthBar` | `Sprite` 改为 `AnimatedSprite2D`，增加 `ContactShadow`、attack 状态需要的节点/引用 |
| `scenes/towers/BaseTower.tscn` | `Body` 为 Sprite2D，含 RangeCircle、Badge、TargetDetector | Body 改为/包一层 AnimatedSprite2D；增加静态显示回退、`ContactShadow`、禁用覆盖；保留 Badge、RangeCircle、TargetDetector |
| `scenes/projectiles/BaseProjectile.gd`、`RiceBallProjectile.gd`、`BasinProjectile.gd` | 基类和饭团/铁盆投射物均可绘制圆/emoji；PerformanceOptimizer 只池化 rice ball 和 basin | 为 Sprite2D 赋 unified FX 贴图；命中后触发通用 FX；池化释放行为保持 |

**资源根目录固定为：** `res://assets/art/unified/`。共享资源位于 `shared/`；第 1 章资源位于 `ch1/`。跨章节已完成资源按 `anim_manifest.json` 的 `path` 查找，不要把它们复制到 ch1。

---

## 2. 固定路线、槽位和饭锅数据

### 2.1 数据文件与结构

新增 `scripts/ChapterMapData.gd`（`class_name ChapterMapData`，纯数据，不绘制）。统一结构如下；后续章节只新增字典，不改 Map 的消费接口：

```gdscript
const CHAPTERS := {
  1: {
    "background": "res://assets/art/unified/ch1/bg/bg_ch1_v2.webp",
    "background_source_size": Vector2(2048, 1152),
    "design_size": Vector2(1920, 1080),
    "lanes": [[Vector2(...), ...]],
    "slots": [
      {"id": "ch1_slot_01", "pos": Vector2(...), "pad": "sand"}
    ],
    "pot": {"pos": Vector2(...), "anchor": "center", "hp": 20},
    "roster": ["mirror_mullet", ...],
    "boss_id": "boss_1"
  }
}
```

坐标全部为**设计分辨率 1920×1080**，运行时不再乘 64。`background_source_size` 仅用于说明源图与设计坐标的换算。ch2–6 继续使用同字段；其背景为 1672×941，显示到 1920×1080 时按 `TextureRect.stretch_mode = STRETCH_KEEP_ASPECT_COVERED` 或统一的 cover 变换处理，路线点和槽位点仍直接写 1920×1080 设计坐标。

### 2.2 ch1 路线折线点

`bg_ch1_v2.webp` 源图 2048×1152，按设计坐标比例 `(1920/2048, 1080/1152) = (0.9375, 0.9375)` 估算。背景中实际可见的中段 S 路约在源图 x=0–2048、y=370–790；以下是贴合已画路线的**初始估算点**，不是重新生成背景的命令，必须在第一次运行截图上微调到背景中心线：

```gdscript
"lanes": [[
  Vector2(0, 570),     # 左中入，源图约 (0, 608)
  Vector2(210, 570),
  Vector2(390, 510),
  Vector2(600, 410),
  Vector2(820, 365),   # 第一弯峰值
  Vector2(1030, 405),
  Vector2(1190, 535),
  Vector2(1390, 590),  # 第二弯谷值
  Vector2(1580, 565),
  Vector2(1760, 455),
  Vector2(1920, 430)   # 右中出
]]
```

实现时按折线连续段移动；不要把路径重新画到 Map 上。路径碰撞/通行判定只使用上述折线和 `path_width = 150.0`。出生点是第一点，饭锅位置是最后一点附近但不要与路线出口标记重叠。

### 2.3 ch1 固定槽位清单

以下约 12 个点避开路线中心和 150px 路宽，落在背景上下留白区/弯道外侧。坐标是按背景目测的初值，需在截图上确认单位不压路、不被 HUD 遮挡：

| id | 设计坐标 | pad | 备注 |
|---|---:|---|---|
| `ch1_slot_01` | (250, 300) | sand | 左上外侧 |
| `ch1_slot_02` | (480, 285) | shell | 第一段上侧 |
| `ch1_slot_03` | (720, 260) | sand | 第一峰上侧 |
| `ch1_slot_04` | (960, 285) | stone | 第一峰右侧 |
| `ch1_slot_05` | (1230, 300) | shell | 中右上侧 |
| `ch1_slot_06` | (1530, 300) | sand | 右上外侧 |
| `ch1_slot_07` | (300, 780) | shell | 左下外侧 |
| `ch1_slot_08` | (570, 820) | sand | 第一谷下侧 |
| `ch1_slot_09` | (850, 790) | stone | 中段下侧 |
| `ch1_slot_10` | (1120, 815) | sand | 第二谷下侧 |
| `ch1_slot_11` | (1450, 790) | shell | 右下外侧 |
| `ch1_slot_12` | (1730, 730) | stone | 出口前下侧 |

槽位判定半径先定 `52px`，塔落点直接使用槽位 `pos`；塔实际宽度约 115px，槽位中心间距不得小于 130px。槽位垫用：

- `res://assets/art/unified/shared/pads/pad_sand.png`
- `res://assets/art/unified/shared/pads/pad_stone.png`
- `res://assets/art/unified/shared/pads/pad_shell.png`

空槽：显示对应垫，透明度约 0.42，叠加暖棕色“+”提示；占用：垫和“+”隐藏，塔节点显示其接触阴影。卖塔：释放槽位，重新显示垫和“+”。同一槽位不可重复占用；点击槽位外、已占用槽位、路径带内均拒绝放置且不扣米。

### 2.4 饭锅位置和实体规则

初始位置：`pot.pos = Vector2(1840, 430)`，这是出口点 `(1920,430)` 的左侧安全位置，**以背景出口和运行截图为准微调**。饭锅不是 Map `_draw()` 的圆形占位，而是独立节点 `scenes/PotTarget.tscn`（新增）或等价的 `Node2D` 实体，挂在 Game 的场景树中。

`Map` 提供：

- `get_paths() -> Array`：返回 `Array[Array[Vector2]]` 的设计像素折线；
- `get_spawn_position(lane_index) -> Vector2`；
- `get_pot_position() -> Vector2`；
- `get_slots() -> Array[Dictionary]`；
- `is_buildable(world_position: Vector2) -> bool`：按槽位半径查询，保留旧名字但参数改为像素坐标；
- `get_slot_at(world_position: Vector2) -> Dictionary`；
- `occupy_slot(slot_id, tower) -> bool`、`release_slot(slot_id) -> void`。

`is_buildable(Vector2i)` 的旧调用必须全部迁移；不要保留一个把像素误当 tile 的隐式兼容分支。

---

## 3. `Map.gd` 改造清单

### 3.1 保留的对外接口

| 接口 | 处理 |
|---|---|
| `generate_map(level)` | 保留名字；清理旧状态后按章节从 `ChapterMapData.CHAPTERS` 载入，不再随机 |
| `clear_map()` | 保留；释放槽位状态、路径和显示节点 |
| `get_paths()` | 保留；返回像素点数组 |
| `get_tile_type()` | 保留兼容但改为根据固定特殊点/章节数据返回；本轮 ch1 没有可建 tile 逻辑依赖 |
| `is_buildable()` | 保留名字，改为 `Vector2` 槽位命中；调用方统一迁移 |
| `tile_to_pixel()` | 删除调用；若外部仍引用，暂留标记 deprecated 并直接返回传入像素，不做 64 转换 |

### 3.2 删除或停用

- 停用 `TILE_SIZE`、`LANE_MIN_TILES`、`LANE_BUILD_TRIES`、`CHAPTER_SPECS`、`CHAPTER_PALETTE` 的路线生成用途。
- 删除/停用 `_build_lanes()`、`_row_band()`、`_col_band()`、`_build_lane_with_length()`、`_make_lane()`、`_make_h_single()`、`_make_h_double()`、`_make_v_single()`、`_make_v_double()`、`_make_fallback_lane()`、`_lane_length()`。
- 删除/停用 `_build_buildable_tiles()`、`_generate_special_tiles()` 和 `_build_decor()`；不再显示网格、随机装饰或程序路径带。
- `_mark_path_tiles()`、`_is_next_to_path()` 只有在仍需要路径距离查询时保留为像素折线计算；不要再生成 tile 字典。
- `_draw_grid()`、`_draw_decor()`、`_draw_lane()`、`_draw_ribbon()`、`_draw_spawn()`、`_draw_lane_end()`、`_draw_cooker()` 停止参与绘制。背景已经画死路线，Map 只绘制槽位层和必要的 debug 层。

### 3.3 重写/新增

- `generate_map(level)`：读取 `Global.get_level_chapter(level)`；载入数据；初始化 `paths`、`slot_state`、`pot_position`；调用 `_rebuild_slot_visuals()`。
- `_draw()`：只绘制 debug 开关打开时的路线中心线/槽位半径；正式模式绘制槽位 `Sprite2D`，不画路线和网格。
- `_rebuild_slot_visuals()`：按 `pad` 加载三种 pad 图，建立空槽提示；节点应放在路径单位之下、HUD 之上。
- `get_slot_at()`：在 52px 半径内取最近且未占用槽；点击路径上的点返回空。
- `occupy_slot()` / `release_slot()`：维护 `slot_state[slot_id]`；节点删除/卖塔时必须释放。
- `get_path_width()` 返回 `150.0`，供敌人攻击/放置校验使用。

背景显示：`Game.tscn` 的 `$BackgroundLayer/Background` 保留全屏 TextureRect；`Game.gd` 按章节设置统一背景。ch1 2048×1152 与 1920×1080 同比例，直接 `expand_mode=IGNORE_SIZE`、`stretch_mode=KEEP_ASPECT_COVERED` 即可；ch2–6 1672×941 也必须使用同一显示策略，不允许让 Map 再缩放路线点。

---

## 4. `BaseEnemy` 改造

### 4.1 ch1 资源映射

资源路径以 `res://assets/art/unified/` 为根。普通敌人的 `enemy_type` 是 GameData id，映射如下：

| `enemy_type` | 静态图 | walk 动画 | attack 动画 | 资源章节 |
|---|---|---|---|---|
| `rice_thief_crab` | `ch1/enemies/enemy_crab.png` | `ch1/anim/crab_walk/anim.tres` | `ch1/anim/enemy_crab_attack/anim.tres` | ch1 |
| `token_nibbler_sardine` | `ch1/enemies/enemy_sardine.png` | `ch1/anim/enemy_sardine_walk/anim.tres` | `ch1/anim/enemy_sardine_attack/anim.tres` | ch1 |
| `mirror_mullet` | `ch1/enemies/enemy_mullet.png` | `ch1/anim/enemy_mullet_walk/anim.tres` | `ch1/anim/enemy_mullet_attack/anim.tres` | ch1 |
| `mold_blob` | `ch1/enemies/enemy_mold.png` | `ch1/anim/enemy_mold_walk/anim.tres` | `ch1/anim/enemy_mold_attack/anim.tres` | ch1 |
| `rate_limit_snail` | `ch1/enemies/enemy_snail.png` | `ch1/anim/enemy_snail_walk/anim.tres` | `ch1/anim/enemy_snail_attack/anim.tres` | ch1 |
| `persona_loader_squid` | `ch1/enemies/enemy_squid.png` | `ch1/anim/enemy_squid_walk/anim.tres` | `ch1/anim/enemy_squid_attack/anim.tres` | ch1 |
| `clock_out_clam` | `ch4/enemies/enemy_clam.png` | `ch4/anim/enemy_clam_walk/anim.tres` | `ch4/anim/enemy_clam_attack/anim.tres` | ch4 |
| `comment_spammer_gull` | `ch4/enemies/enemy_seagull.png` | `ch4/anim/enemy_seagull_walk/anim.tres` | `ch4/anim/enemy_seagull_attack/anim.tres` | ch4 |
| `clone_flood` | `ch5/enemies/enemy_clone.png` | `ch5/anim/enemy_clone_walk/anim.tres` | 无（仅堵路） | ch5 |
| `overtime_lobster` | `ch5/enemies/enemy_lobster.png` | `ch5/anim/enemy_lobster_walk/anim.tres` | `ch5/anim/enemy_lobster_attack/anim.tres` | ch5 |
| `boss_1` | `ch1/enemies/enemy_mirror.png` | `ch1/anim/enemy_boss_mirror_walk/anim.tres` | `ch1/anim/enemy_boss_mirror_attack/anim.tres` | ch1 |

`assets/art/unified/anim_manifest.json` 是索引和核对依据；运行时建议把上述表集中为 `GameData.UNIFIED_ENEMY_ASSETS`，不要在 BaseEnemy 内散落路径字符串。克隆洪流按单鱼贴图和单个行走循环接入，本轮不处理群体同步/变体问题。

### 4.2 节点、动画和朝向

1. `BaseEnemy.tscn` 的 `Sprite` 改为 `AnimatedSprite2D`，动画库从对应 `anim.tres` 赋值；静态图作为初始化/无动画回退。
2. `setup()` 根据 `enemy_type` 设置静态图、walk/attack SpriteFrames、普通敌人显示高度 78px；Boss `boss_1` 高度 140px。所有帧使用 `anim.json.anchor_px` 转成统一底脚锚点，不能按首帧尺寸独立缩放。
3. `_process()` 移动仍沿 `path_points`，但 `path_points` 已是像素点。每帧根据移动方向播放 `walk`。单一俯视图只设置 `animated_sprite.flip_h = (_facing_dir.x < 0.0)`；不要再判断 front/back/side。
4. 行走时 `play("walk")`；攻击时停止 walk，播放 `attack`，动画结束回到 walk。攻击动画每套 5 帧、7fps、不循环，`anim.json.strike_frame = 3`，所以出手时间约为攻击开始后 `3/7` 秒。
5. 每次状态切换和对象池重新取出时重置 `frame = 0`、`flip_h`、`visible`、`attack_target`、冷却与受击闪烁状态，避免池对象继承上一只怪的动画。
6. 在 `_update_facing()` 或同等位置只依据移动方向 x 分量翻转；原 `_load_walk_sets()`、`walk_view`、三向后缀读取和按 y 选视图逻辑删除。

### 4.3 敌人攻击接口与 ch1 行为

新增的攻击状态机至少需要这些内部接口（命名可调整，但职责不能省略）：

- `_can_attack() -> bool`：检查攻击冷却、眩晕/禁用、当前目标和攻击范围；
- `_select_attack_target() -> Node2D`：按攻击稿目标优先级找塔、诱饵碗、饭锅或经济目标；
- `_start_enemy_attack(target)`：记录目标、进入 wind-up、播放 attack；
- `_on_enemy_attack_frame(frame_index)`：只在 index 3 且本次攻击尚未结算时调用 `_resolve_enemy_attack()`；
- `_resolve_enemy_attack()`：按攻击稿的攻击类型和数值调用塔/饭锅接口，并触发对应 FX；
- `_finish_enemy_attack()`：清目标、恢复 walk、重设冷却；
- `apply_stun(duration)`：取消 wind-up，重置 attack cooldown；已有调用方必须继续有效。

第 1 章普通怪按攻击稿接入：

| enemy id | 行为 | 接入数值/目标 |
|---|---|---|
| `rice_thief_crab` | 蟹爪扫击，路径旁塔近战 | 4 dmg/2.0s/1 格，引用攻击稿 ORIGINAL 1 |
| `token_nibbler_sardine` | 不打塔，仅到终点造成饭锅咬伤 | 1 bowl，引用 ORIGINAL 2 |
| `mirror_mullet` | 分心头撞，近战并保留 mirror 分身机制 | 5 dmg/2.5s/1 格，引用 ORIGINAL 3 |
| `mold_blob` | 粘滑撞击，死亡分裂逻辑保留 | 6 dmg/3.0s/1 格，引用 ORIGINAL 4 |
| `rate_limit_snail` | 仅缩壳放减速光环，不造成 HP 伤害 | 0 dmg、2 格光环、塔 fire rate -30%，引用 ORIGINAL 5 |
| `persona_loader_squid` | 3 格墨汁远程 | 3 dmg/4.0s/3 格，保留 damage_swap 特殊机制 |
| `clock_out_clam` | 壳钳夹击 | 8 dmg/3.5s/1 格，保留 silence 特殊机制 |
| `comment_spammer_gull` | 啄击，优先最近的台灯已揭示塔 | 4 dmg/1.8s/4 格，飞行单位方向仍只 flip_h |
| `clone_flood` | 无攻击，仅堵路 | 不播放 attack；只保留走路和阻挡碰撞 |
| `overtime_lobster` | 碎壳钳，两阶段 | 破壳前 5/3.0s，破壳后 12/2.0s；保留 armored 0.70 incoming factor |

`BaseEnemy._reach_end()` 仍发 `Global.enemy_leaked`，但把漏怪扣血交给饭锅接口，避免同时扣两次。Boss `boss_1` 的 `GameData` 适配必须在本批完成：要么在 WaveSpawner 把 `boss_1` 映射到 Boss 专用 setup，要么让 `get_enemy_data("boss_1")` 返回魔镜的兼容字典；不能让普通敌人 setup 读到空字典后出现 HP 0。魔镜攻击用攻击稿 ORIGINAL CHAPTER BOSS 1：反射打击 10/3.0s，反射死亡后碎片飞射 3 个随机塔、8/4.0s。

### 4.4 接触阴影

删除 BaseEnemy `_draw()` 中以全局 position 为中心的阴影绘制。统一改为共享 `scenes/shared/ContactShadow.tscn` + `scenes/shared/ContactShadow.gd`（若项目已有同职责节点则复用，不再复制三份逻辑）。节点作为单位子节点，位置为 `Vector2(0, 0)` 的脚底锚点下方，单位 Sprite 不参与阴影绘制。

参数：普通敌人椭圆 `Vector2(24, 9)`、塔 `Vector2(38, 13)`、Boss `Vector2(58, 18)`、饭锅 `Vector2(55, 20)`；颜色 `Color(0.12, 0.08, 0.06, 0.22)`，软边由渐变纹理或 shader 实现；低画质仍保留简单椭圆。阴影在 Sprite 下、路径和槽位垫上、HUD 下。影子不得写入统一贴图。

---

## 5. `BaseTower` 改造

### 5.1 10 座塔资源映射

统一塔静态图均在 `res://assets/art/unified/ch1/towers/`；攻击动画均在 `res://assets/art/unified/ch1/anim/`，5 帧、7fps、不循环、出手帧 index 3。

| tower_type | 静态图 | attack `anim.tres` |
|---|---|---|
| `rice_ball_launcher` | `tower_pitcher.png` | `pitcher_attack/anim.tres` |
| `iron_basin_gong` | `tower_gong.png` | `tower_gong_attack/anim.tres` |
| `rice_cooker_turret` | `tower_cooker.png` | `tower_cooker_attack/anim.tres` |
| `pufferfish_mine` | `tower_mine.png` | `tower_mine_attack/anim.tres` |
| `jellyfish_coil` | `tower_jellyfish.png` | `tower_jellyfish_attack/anim.tres` |
| `leftover_fridge` | `tower_fridge.png` | `tower_fridge_attack/anim.tres` |
| `outsource_fish_office` | `tower_office.png` | `tower_office_attack/anim.tres` |
| `anglerfish_lamp` | `tower_lamp.png` | `tower_lamp_attack/anim.tres` |
| `bait_rice_bowl` | `tower_bait.png` | `tower_bait_attack/anim.tres` |
| `distillation_tower` | `tower_chef.png` | `tower_chef_attack/anim.tres` |

### 5.2 逐函数改造

- `_load_view_frames()`：删除旧 `sprites/jobs` 路径和 front/side/back 参数；新增静态资源和 `attack` SpriteFrames 读取。统一静态图先显示，攻击时切 AnimatedSprite2D 的 attack 库。
- `_refresh_body()`：不再按三向计算 `_frames_by_view`；设置静态图高度 115px，使用资源本身 anchor。`body.flip_h` 由目标方向 x 设置；塔本身位置就是槽位中心。
- `_update_facing()`：仅 `body.flip_h = target.global_position.x < global_position.x`；不改 y 视图。
- `_start_attack_anim()`：设置 `attack_active=true`、`strike_resolved=false`、attack frame 0，并播放 attack；不要在此处生成投射物或造成伤害。
- `_update_attack_anim(delta)`：按 `anim.json.fps`/AnimatedSprite2D 播放；收到 frame 3 信号时只触发一次 `_resolve_attack_effect()`；动画结束恢复静态图/idle。
- `_fire_at_target()`：保留目标校验、冷却和 `_hop`；改为只锁定目标并启动动画，实际原有 `match tower_type` 内容拆到 `_resolve_attack_effect()`。
- `_spawn_rice_ball()`：起点由 `spawn_px` 从塔动画元数据转换到塔的局部坐标；若没有专用点，统一回退到 `Vector2(0,-48)`。必须以 `global_position + local_spawn` 为起点，不能再写死 `(0,-10)`。
- `_fire_chain()`、`_strongest_adjacent_tower_damage()`、被动效果和升级数值保持语义不变；链电的每一跳在目标命中时触发 `fx_arc`。
- `_draw()`：移除塔阴影和底部黑圈的重复绘制，改由 ContactShadow；保留等级 pip 的绘制和分支徽章定位。

**等级 pips 结论：保留。** 等级星是等级 1–4 的即时反馈，不能被分支徽章替代。等级 pip 继续在塔上方显示；分支徽章在塔右上角，64×64 源图按约 22px 实机显示，避免遮住脸和手持道具。无分支时隐藏徽章；选择 `a`/`b` 后显示对应 `badge_<tower_type>_a|b.png`。

### 5.3 HP、禁用和修复

BaseTower 新增 `max_hp`、`current_hp`、`disabled_remaining`、`is_disabled`。由 `get_cost()` 分档初始化：成本 30–50 为 60 HP，60–100 为 100 HP，120–200 为 150 HP，直接引用攻击稿。

- `take_damage(amount)`：若未禁用则扣 HP，显示短暂受击闪白和通用 `fx_hit_star`；HP ≤ 0 调 `_disable_tower()`。
- `_disable_tower()`：停止攻击、清 target、停止 attack 动画，灰化 shader，显示通用禁用覆盖；持续 8 秒后以 50% HP 恢复并解除灰化。
- `repair_immediately()`：检查米是否足够 `ceil(original_cost * 0.30)`，成功扣米、恢复 100% HP、清禁用计时；由塔详情/点击禁用塔的交互调用。销毁/移除塔时按攻击稿退还原价 50%，与现有 `Game.sell_tower()` 的 70% 规则冲突，需把本轮塔被敌人禁用和玩家主动出售分别处理：敌方击破不调用主动出售退款，玩家出售仍保留 70%。
- `Game.gd` 或 HUD 必须提供修复入口；至少在禁用塔上显示“修复（30%）”按钮/提示，否则规则无法操作。

---

## 6. 投射物和特效映射

将旧 `draw_circle`/emoji 逐项换成 `assets/art/unified/shared/fx/`。资源使用 Sprite2D；需要拉伸或旋转的效果在节点上变换，不把透明渐变重新画进贴图。

| 现有行为/新增用途 | 资源 | 改动位置与触发 |
|---|---|---|
| 饭团投射物（默认塔、办公室、主厨复制） | `fx/projectile_rice.png` | `RiceBallProjectile.gd` `_draw()` 删除，`Sprite.texture` 设置；命中时 `fx_hit_star` |
| 铁盆往返投射物 | `fx/projectile_note.png` | `BasinProjectile.gd` 初始化 Sprite；保留往返、眩晕和池化 |
| 锣声波 | `fx/fx_ring.png` | `iron_basin_gong` 出手帧 index 3 与 BasinProjectile 同步，或在目标点触发一次环形 FX |
| 饭团命中星 | `fx/fx_hit_star.png` | `BaseProjectile._hit_target()` 在有效命中后 acquire/播放一次，结束回池 |
| 埋雷 | `fx/projectile_puffer_mine.png` + `fx/fx_splash.png` | `pufferfish_mine` 出手帧生成埋伏态；爆发结算时播放 splash |
| 水母电弧 | `fx/fx_arc.png` | `_fire_chain()` 每次链跳使用，首尾点由塔/目标位置决定 |
| 守锅蒸汽 | `fx/fx_steam.png` | 守锅出手帧/灼烧开始播放，持续伤害结束后释放 |
| 冰箱冷气 | `fx/fx_frost.png` | 冰箱被动光环 tick 或敌人进入范围时触发短循环；不要每帧新建节点 |
| 台灯光束 | `fx/projectile_light_beam.png` | 台灯揭示/光环生效时，从灯到范围方向显示；透明度由引擎控制 |
| 蜗牛光环 | `fx/fx_snail_halo.png` | 蜗牛特殊能力触发时以蜗牛为中心显示；无伤害 |
| 刷屏/鱿鱼远程弹 | `fx/projectile_sardine.png` 或对应 `fx/projectile_paper.png` | 按 enemy attack type 配置；ch1 可先复用 `projectile_paper` 表示墨汁/评论纸弹，资源 key 集中在映射表 |
| 敌人近战命中 | `fx/fx_slash.png` | 蟹、鲻鱼、霉菌、蛤、龙虾等 strike 帧在塔受击点触发 |

`fx_arc`、`projectile_light_beam`、`fx_ring` 需要按端点/范围旋转或缩放；统一 FX 基类需有 `play_at(position, rotation, scale, duration)` 和回池机制。不要在每个攻击脚本里复制计时器。PerformanceOptimizer 本轮可先给 FX 一个通用小池；若来不及，至少限制同时存在数并确保节点不泄漏。

---

## 7. 饭锅实体与胜负衔接

新增 `scenes/PotTarget.tscn` 与脚本（或在 `Game.tscn` 中建立等价节点），包含 Sprite2D、ContactShadow、受击反馈和可选 HP/状态 Label。三张图：

- `shared/ui/pot/pot_full.png`：剩余 HP 比例 `> 0.50`；
- `pot_half.png`：`0.25 < ratio <= 0.50`；
- `pot_low.png`：`0 < ratio <= 0.25`；
- `ratio <= 0`：不再切图，调用现有 Game `_defeat()`。

初始 HP 使用 `Global.bowls` / `level_data["bowls"]`，第 1 章默认 20。实体提供 `take_leak_damage(amount)`：先扣自身 HP，再 `Global.set_bowls()` 同步 HUD；不能让 `Game._on_enemy_leaked()` 再扣一次。推荐衔接：

1. `BaseEnemy._reach_end()` 发已有 `Global.enemy_leaked`，payload 保持 `{type, leak}`；
2. `Game._on_enemy_leaked()` 调 `pot.take_leak_damage(leak)`；
3. Pot 发 `hp_changed`，HUD 更新饭锅图/进度；
4. HP ≤ 0 时由 Game 调 `_defeat()`，其他胜负逻辑不变。

饭锅受击：播放 0.15 秒白闪/轻微缩放、`fx_hit_star`，并在漏怪音效后恢复。饭锅位置和图像脚底锚点必须不挡在第 1 章出口上。

---

## 8. HUD 浮动化与图标

### 8.1 `HUD.tscn` 结构

保持 `HUD` 根 Control 和现有节点名，避免 `HUD.gd` 大面积重写；改变 Panel 的 anchors/offset，使其成为覆盖层：

- `TopPanel`：顶部覆盖，高度约 88px，使用 `shared/ui/hud/top_panel.png` 九宫格；透明奶油色，`mouse_filter` 只在控件本身接收输入。
- `TowerPanel`：底部左侧浮动，宽约 740px、高约 178px，使用 `tower_card.png`/`panel.png`；不再依赖底部留白。
- `AbilitiesPanel`：底部右侧浮动，使用 `ability_button.png`；避免覆盖路线出口、饭锅和最下排槽位，必要时向上偏移到 y≈850。
- `DialoguePanel`：左上/上中浮动，使用 `dialogue_panel.png`；头像使用 `assets/art/unified/mascot/avatar_*`。
- Tutorial/Victory/Defeat 继续在最上层 CanvasLayer；教程遮罩只在教程中阻挡点击。

九宫格切图的中心区域可拉伸，边角和粗描边不拉伸；按钮状态使用 `button_normal.png`、`button_hover.png`、`button_pressed.png`、`button_disabled.png`。

### 8.2 `HUD.gd` 逐处改动

- 常量 `DESIGN_SIZE` 保持 `(1920,1080)`；删除/废弃 `PLAYFIELD_TOP=80`、`PLAYFIELD_BOTTOM=924` 对放置的硬限制，因为 UI 是浮层，放置由槽位命中决定。
- 删除 `TOWER_ICONS` emoji 字典，改为 `TOWER_ICON_TEXTURES`（塔按钮可使用对应塔静态图的裁切，或明确的资源 key）；不把 emoji 作为回退美术。
- `ABILITY_BUTTON_NAMES` 保持；新增 `ABILITY_ICON_TEXTURES`：`basin_bonk→skill_gong.png`、`big_bite→skill_bite.png`、`deep_sea_think→skill_think.png`、`im_going_to_eat→skill_eat.png`。
- `_ready()` 初始化按钮时给 `Button.icon`/子 TextureRect 赋图，并保留文字、费用和 tooltip。
- `_configure_big_button()` 的 `StyleBoxFlat` 改为由 HUD 切图 StyleBoxTexture/九宫格样式提供；保留文字颜色和字号。
- `_on_rice_changed()` 同时更新 `res_rice.png` 图标旁的数值；`_on_bowls_changed()` 更新饭锅/进度并允许 Pot 的三态图覆盖原 emoji。
- 新增饭票 `res_ticket.png` 和结算星 `star_lit.png`/`star_dim.png` 的显示入口；不再使用资源 emoji。
- `_try_place_tower(world_position)` 改为 `map.get_slot_at(world_position)`；成功后将槽位 id 传给 Game，失败不扣米。保留教程推进，但 target 文案从“地砖”改为“槽位”。
- `_find_tutorial_tile_rect()` 改为 `_find_tutorial_slot_rect()`，从 `map.get_slots()` 找第一个空槽，返回槽位垫的矩形；`_tutorial_target_rect("tile")` 改成 `"slot"`，`_render_tutorial_step()` 的说明文字同步为“槽位”。
- `_tutorial_road_rect()` 不再把格点乘 64，直接遍历 `Vector2` 像素路径；`_cooker_point()` 改读 `map.get_pot_position()`。
- 保留 `_on_tower_pressed()`、`_on_ability_pressed()`、技能冷却、暂停、教程信号和 `get_parent().add_tower()` 连接；只改变坐标转换和视觉资源。
- 对话面板头像按文本/状态选择 `avatar_idle.png`、`avatar_happy.png`、`avatar_worried.png`；找不到表情时回退 `avatar_idle.png`，不回退旧 `mascot_avatar.png`。

主菜单：`scenes/MainMenu.tscn`/对应脚本把背景资源从旧 `assets/art/menu_keyart.png` 换成 `res://assets/art/unified/shared/menu_keyart.webp`，保持按钮和存档逻辑不变。

---

## 9. 施工顺序：Sonnet 可独立提交的小步

每一步完成后单独提交，提交前运行 Godot 无头语法检查或项目启动检查；不要在一个提交中同时重写所有战斗系统。

### S1：建立章节数据和资源索引

- **文件：** 新增 `scripts/ChapterMapData.gd`；修改 `scripts/GameData.gd`。
- **内容：** 写入 ch1 路线、12 个槽位、饭锅点、背景路径；增加统一塔/敌资源映射和 Boss 归一化映射；增加 ch2–6 同形状的空数据/待填接口，不填坐标。
- **完成判据：** 可从脚本取得 ch1 的 1 条路线、12 个槽位、饭锅位置；所有 ch1 roster id 都能解析到静态/动画资源路径；`boss_1` 不再得到空普通敌人数据。

### S2：Map 固定数据和槽位层

- **文件：** `scenes/Map.gd`，必要时新增槽位垫节点场景/脚本。
- **内容：** 重写 `generate_map()`、`clear_map()`、`get_paths()`、`is_buildable()`，新增 `get_slot_at()`、`occupy_slot()`、`release_slot()`；停用随机生成与 `_draw_grid()`/路径绘制。
- **完成判据：** 运行第 1 关只看到背景自带路线；12 个空槽垫显示，点击槽位外被拒绝；无随机网格线、程序路线或随机装饰。

### S3：背景和 Game 场景接线

- **文件：** `scenes/Game.gd`、`scenes/Game.tscn`。
- **内容：** `CHAPTER_BACKGROUNDS` 改 unified 路径；保持 TextureRect 全屏 cover；`_ready()` 先设置背景再生成 Map；确认 Map 层级在背景上、HUD 在所有游戏对象上。
- **完成判据：** 第 1 章显示 `bg_ch1_v2.webp`，1920×1080 和窗口缩放后不拉伸变形；路线与代码折线重合到可接受范围。

### S4：WaveSpawner 像素路径迁移

- **文件：** `scenes/WaveSpawner.gd`。
- **内容：** `_spawn_next_enemy()` 直接使用 `map.get_spawn_position()`；`_convert_path_to_pixels()` 删除或改为直接复制像素数组；不再出现 `* 64 + Vector2(32,32)`。
- **完成判据：** 敌人从左中出生，沿背景 S 路中心线走到右中；单路/未来多路接口仍为 Array。

### S5：共享接触阴影

- **文件：** 新增 `scenes/shared/ContactShadow.tscn`、`scenes/shared/ContactShadow.gd`；修改 `BaseEnemy.tscn`、`BaseTower.tscn`。
- **内容：** 按 §4.4 的四档尺寸生成软椭圆；从两个 Base 脚本移除重复阴影绘制。
- **完成判据：** 塔、敌、Boss 的影子均在脚底、没有贴图内置影子；暂停/对象池重用后影子不残留。

### S6：BaseEnemy 统一动画（先不接敌人攻击）

- **文件：** `scenes/enemies/BaseEnemy.tscn`、`scenes/enemies/BaseEnemy.gd`。
- **内容：** 替换 AnimatedSprite2D；接静态图、walk `anim.tres`；普通 78px、Boss 140px；使用 anchor 元数据；单向 `flip_h`；池重置。
- **完成判据：** ch1 所有普通敌人、魔镜均显示对应统一贴图，沿路径 8fps 行走，转向只水平翻转；无旧三向文件访问。

### S7：BaseEnemy 攻击和敌方伤害

- **文件：** `BaseEnemy.gd`、`Game.gd`；必要时新增通用 FX 节点。
- **内容：** 加入 `attack` SpriteFrames、strike index 3、攻击稿 ch1 规则、塔目标选择、`apply_stun` 取消 wind-up；魔镜 Boss；克隆洪流无攻击。
- **完成判据：** 用第 1 章波次能观察到蟹/鲻鱼/霉菌/蛤等攻击塔，攻击只在出手帧结算；蜗牛只有光环；沙丁鱼只造成饭锅漏怪伤害；伤害冷却与攻击稿一致。

### S8：BaseTower 静态和攻击动画

- **文件：** `scenes/towers/BaseTower.tscn`、`scenes/towers/BaseTower.gd`。
- **内容：** 10 座塔统一静态图；接 10 套 attack `anim.tres`；`_fire_at_target()` 延迟到 index 3；读取 `anim.json.spawn_px`；水平翻转。
- **完成判据：** 10 座塔都显示新图；每次攻击完整播放 5 帧；投射物/技能结算与第 4 帧对齐，不提前伤害；无旧 `sprites/jobs` 访问。

### S9：槽位放塔、占用和出售

- **文件：** `scenes/Game.gd`、`scenes/HUD.gd`、`Map.gd`。
- **内容：** `add_tower(tower_type, slot_id)` 校验槽位、米和占用后扣费；位置取槽位数据；出售释放槽位；教程目标改槽位。
- **完成判据：** 只能放在 12 个槽位；同槽不能重复放；出售后槽位恢复空态；失败尝试不扣米。

### S10：投射物和 FX

- **文件：** `scenes/projectiles/BaseProjectile.gd`、`RiceBallProjectile.gd`、`BasinProjectile.gd`、对应 `.tscn`；新增通用 FX 场景/脚本；必要时 `scripts/PerformanceOptimizer.gd`。
- **内容：** 按 §6 映射贴图；命中星、锣环、蒸汽、冷气、电弧、光束、近战 slash；FX 播放后回池/释放。
- **完成判据：** 不再出现投射物圆/emoji；每种塔的发射和命中特效可见；连续波次没有 FX 节点数量无限增长。

### S11：饭锅实体和三态

- **文件：** 新增 `scenes/PotTarget.tscn`、`scenes/PotTarget.gd`；修改 `scenes/Game.tscn`、`scenes/Game.gd`、`scenes/HUD.gd`。
- **内容：** 放置饭锅到 §2.4 坐标；接 `pot_full/half/low.png`；`take_leak_damage()` 统一扣 HP、同步 `Global.bowls`、触发反馈和失败；删除 Map 程序饭锅。
- **完成判据：** 20→10 以下切半态，5 以下切 low，0 触发 defeat；每次漏怪只扣一次；饭锅在出口可见且不遮路。

### S12：塔 HP、禁用和修复

- **文件：** `BaseTower.gd`、`BaseTower.tscn`、`Game.gd`、`HUD.gd`；必要时新增通用灰化 shader/覆盖节点。
- **内容：** 接 §5.3 的 60/100/150 HP 分档、8 秒禁用、30% 成本即时修复；保留玩家出售 70% 退款，区分敌方击破。
- **完成判据：** 攻击稿定义的敌人能打掉塔；塔变灰且停止攻击；8 秒自动 50% 恢复；修复正确扣米并恢复 100%；无重复伤害或重复退款。

### S13：HUD 浮层和资源图标

- **文件：** `scenes/HUD.tscn`、`scenes/HUD.gd`、`scenes/MainMenu.tscn`/对应脚本。
- **内容：** 用 `shared/ui/hud/` 九宫格；四技能、米、饭票、星星、头像替换 emoji；顶部、底部塔栏、技能栏覆盖在背景上；菜单换 `shared/menu_keyart.webp`。
- **完成判据：** 1920×1080 和缩放窗口下布局稳定；UI 面板不挡路线的关键段、出生点、饭锅和可用槽位；四技能按钮仍可点、冷却仍显示；菜单主视觉正确。

### S14：第 1 章垂直切片联调

- **文件：** 只修改联调中发现的上述文件；不得顺手重构不相关系统。
- **内容：** 用第 1 章 1–8 关/至少一场完整波次验证所有名单、Boss、塔、FX、饭锅、教程、暂停、胜负；检查对象池复用。
- **完成判据：** 通过 §11 清单；`git diff` 只包含本任务范围；记录运行截图和错误日志。

---

## 10. ch2–6 后续推广步骤（本轮不定坐标）

每章只需在 `ChapterMapData.CHAPTERS` 补数据，不改 Map/WaveSpawner/BaseEnemy 的消费方式：

1. 为 ch2–6 填 `background`：`chN/bg/bg_chN.webp`，按 1672×941 → 1920×1080 的 cover 结果截图校准。
2. 按背景中线量出每条固定路线的折线点，写入 `lanes`；路线宽统一 150px。
3. 测量槽位点，写入唯一 id、pad 类型和设计坐标；检查塔 115px 不压路、不重叠。
4. 写 `pot.pos`、`roster`、`boss_id`；Boss 资源沿 `anim_manifest.json` 的 chapter/path 解析。
5. 在本章无 HUD 遮挡截图中核验出生、路线、槽位、终点；再启用该章关卡。
6. 用同一套 Enemy/Tower/FX/Pot/HUD 代码跑一场普通关和 Boss 关；只处理数据或资源映射差异，不为每章复制脚本。

---

## 11. 第 1 章验收清单

### 进入和地图

- [ ] 从关卡入口进入第 1 章，不崩溃、不出现旧 `bg_ch1.png`。
- [ ] 显示 `bg_ch1_v2.webp`，路径视觉上与代码折线一致；路线宽约 150px。
- [ ] 左中出生、右中出场；敌人不穿出路径，不被 HUD 坐标变换带偏。
- [ ] 12 个固定槽位垫可见；没有网格线、随机路径、随机装饰和程序画饭锅。
- [ ] 空槽淡显“+”，占用后垫/加号隐藏，出售后恢复；槽位不会重复占用。

### 敌人和战斗

- [ ] 第 1 章 roster 的 9 种普通敌人均能解析：蟹、沙丁鱼、鲻鱼、霉菌团、蜗牛、鱿鱼、下班蛤、刷屏海鸥、克隆洪流；魔镜 Boss 可在 Boss 波出现。
- [ ] 普通敌人实机高约 78px，魔镜约 140px；所有动画脚底稳定，转向只水平翻转。
- [ ] 行走使用 8fps walk；攻击使用 7fps、5 帧 attack；敌人攻击仅在 index 3 结算。
- [ ] 蜗牛无伤害只有光环；沙丁鱼只在到终点时造成漏怪伤害；克隆洪流不播放攻击。
- [ ] 蟹、鲻鱼、霉菌、蛤、海鸥、鱿鱼、龙虾的塔攻击目标、伤害和冷却与攻击稿一致。
- [ ] 塔受击有 HP、禁用 8 秒、灰化、修复入口；眩晕能打断 wind-up。

### 塔、投射物和同步

- [ ] 10 座塔静态图都来自 `unified/ch1/towers/`，实机高度约 115px。
- [ ] 10 套塔攻击均播放完整 5 帧，出手帧 index 3 才生成投射物/结算。
- [ ] `spawn_px` 起点与塔手持道具位置相符，左右朝向翻转后不跑到塔身另一侧。
- [ ] 饭团、铁盆、河豚雷、电弧、蒸汽、冷气、光束、命中星等不再是代码圆或 emoji。
- [ ] 影子只由共享 ContactShadow 绘制，塔、敌、Boss、饭锅均有软椭圆影。
- [ ] 等级 pips 保留；选分支后对应 `badge_<tower_id>_a|b.png` 在右上角显示，不遮挡主体。

### 饭锅、HUD 和稳定性

- [ ] 饭锅位于路线终点；满/半/low 三态阈值正确；漏怪不重复扣血。
- [ ] 饭锅 HP 为 0 进入 defeat，守住最终波进入 victory，原有星级和饭票结算不回归。
- [ ] HUD 是半透明奶油浮层，九宫格边角不变形；顶部/底部不需要预留黑边。
- [ ] 四技能、米、饭票、星星、头像使用 unified 图标/立绘，不显示 emoji 占位。
- [ ] 教程可以选塔、点固定槽位、开第一波；教程高亮不会把路线或槽位坐标算错。
- [ ] 暂停、速度、下一波、技能冷却、剩饭显示继续工作。
- [ ] 至少跑完一场普通关和一场 Boss 关；无红色报错、无 invalid access、无 missing resource、无 FX/敌人/投射物对象池泄漏。

---

## 12. 风险与回滚

### 风险

| 风险 | 可能表现 | 缓解 |
|---|---|---|
| 1920 坐标与背景 cover 偏移 | 路线点错位、槽位压路 | 先做 S3 截图；记录 cover 偏移和比例；只改 `ChapterMapData` 坐标，不在各脚本写补偿 |
| 旧 `Vector2i` API 残留 | 点击槽位无效或位置乘 64 | S4/S9 后全局搜索 `* 64`、`Vector2i`、`tile_to_pixel` 调用；只允许 Map 内兼容注释存在 |
| 统一动画资源路径/帧库缺失 | Sprite 空白、`anim.tres` 加载失败 | 以 `anim_manifest.json` 和本任务映射表逐项核对；资源不存在时启动阶段输出明确错误，不静默回旧图 |
| pooled 节点状态污染 | 下一只敌人沿用 attack、flip、灰化 | 在 acquire/setup/释放三处重置；S6 后连续生成 20 只做复用测试 |
| `boss_1` 不是普通 ENEMIES key | Boss HP 为 0 或被当成未知怪 | S1 完成 Boss 归一化；Boss 专用数据不得依赖普通 `hp` 字段 |
| attack 动画与伤害不同步 | 看见未出手就掉血或出手不伤害 | 只允许 strike frame 回调结算；增加一次性 `strike_resolved` guard |
| BaseEnemy 与 BaseTower 互相调用形成重复扣血 | 一次攻击扣两次 | 统一“攻击者调用目标 `take_damage`”职责；FX 不做伤害；日志暂时打印攻击 id/时间/目标 |
| UI 浮层遮挡槽位 | 点击被 GUI 吃掉或玩家看不见槽位 | 在 S13 截图检查 mouse_filter、底栏矩形与槽位矩形的交集；必要时只调布局数据 |
| 饭锅旧逻辑和新 Pot 双扣 | 一只漏怪扣两碗 | 只允许 `Game._on_enemy_leaked()` 调 Pot；Map 不再处理 bowls |
| 旧资产被误删导致回退失败 | 旧可玩版本无法启动 | 旧 `assets/art/sprites/`、旧 `assets/art/bg_*.png`、旧 Base `.tscn` 保留，不覆盖删除；统一资源只新增引用 |

### 回滚策略

1. 每个 S 步骤独立提交，建议提交名：`p9-s01 chapter data`、`p9-s02 fixed map` 等；不要 squash 到当前基线之前。
2. 每一步提交前记录 `godot --headless --path . --editor --quit` 的输出和一次运行截图；发生问题先回退最后一个 S 提交，不删除资源。
3. 若 S6 之后统一动画阻塞玩法，可暂时把 BaseEnemy/BaseTower 的资源解析开关设为单一配置项，关闭时恢复旧路径读取；这是临时回退开关，不得改变新数据格式。
4. Map 改造出问题时，优先恢复 `Map.gd` 和 `WaveSpawner.gd` 的同一提交，避免一个像素路径、一个 tile 路径混用。
5. 只有第 1 章验收清单全部通过后，才开始 ch2–6 数据填充；不要在垂直切片未稳定时改全章 roster 或平衡。

**交付终点：**第 1 章可以从菜单进入、完成教程/放塔/开波、看到新敌人沿背景路线行走并攻击、塔在出手帧发射新特效、饭锅经历三态并正确胜负，HUD 浮层可操作，运行日志零报错。`
---

## 附：Muse 审校注记（2026-12-09，施工前必读）
1. §6 铁盆往返投射物映射 `projectile_note.png` 存疑：铁盆锣扔的是盆本身，评论纸条是敌方（海鸥）弹药。施工时改为：盆投射物用塔静态图里的盆部裁切或直接用 `fx_ring.png` 的小尺寸版本占位，并在提交说明里标注此偏离；`projectile_note` 留给海鸥/评论类敌人弹。
2. §2.2/2.3 的路线与槽位坐标为目测估算值：S2/S3 完成后必须先跑一遍游戏截屏，把折线与背景 S 路中心线、槽位与留白区的偏差修正回 ChapterMapData，再继续 S4 以后步骤。
3. 其余映射（§4.1、§5.1）已与磁盘资产逐项核对无误。
