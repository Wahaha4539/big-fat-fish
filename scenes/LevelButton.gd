extends Button

signal level_selected(level: int)

const CHAPTER_COLORS: Array[Color] = [
	Color(0.6, 0.8, 1.0),
	Color(0.5, 0.9, 0.7),
	Color(0.8, 0.7, 1.0),
	Color(1.0, 0.8, 0.6),
	Color(0.9, 0.6, 0.8),
	Color(0.7, 0.9, 0.9)
]

const STAR_ON_COLOR := "#F2A633"
const STAR_OFF_COLOR := "#9EB3C2"

@export var level: int = 1

@onready var level_label: Label = $LevelContainer/LevelLabel
@onready var stars_label: RichTextLabel = $LevelContainer/StarsLabel
@onready var locked_label: Label = $LevelContainer/LockedLabel
@onready var accent: ColorRect = $Accent

func _ready() -> void:
	level_label.text = str(level)
	update_display()
	connect("pressed", Callable(self, "_on_pressed"))

func update_display() -> void:
	var is_unlocked: bool = Global.unlocked_levels.get(level, false)
	var star_count: int = Global.stars.get(level, 0)
	var chapter: int = Global.get_level_chapter(level)
	var chapter_color: Color = CHAPTER_COLORS[clampi(chapter - 1, 0, CHAPTER_COLORS.size() - 1)]

	locked_label.visible = not is_unlocked
	level_label.visible = is_unlocked
	stars_label.visible = is_unlocked
	disabled = not is_unlocked

	stars_label.text = _star_text(star_count)

	# 三态：锁定 / 未通关 / 已通关（亮色系：靠禁用卡面、顶条与星星区分）
	if not is_unlocked:
		accent.color = Color(0.62, 0.7, 0.76, 1.0)
		modulate = Color(1, 1, 1, 0.92)
	elif star_count >= 1:
		accent.color = chapter_color
		modulate = Color(1, 1, 1, 1)
	else:
		accent.color = chapter_color
		modulate = Color(0.97, 0.98, 0.99, 1)

func _star_text(count: int) -> String:
	var out: String = "[center]"
	for i in range(3):
		if i < count:
			out += "[color=%s]★[/color]" % STAR_ON_COLOR
		else:
			out += "[color=%s]☆[/color]" % STAR_OFF_COLOR
	out += "[/center]"
	return out

func _on_pressed() -> void:
	emit_signal("level_selected", level)
