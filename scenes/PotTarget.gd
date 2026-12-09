extends Node2D
class_name PotTarget

signal hp_changed(current: int, maximum: int)
signal defeated

var max_hp: int = 20
var current_hp: int = 20
var shared_pot: PotTarget = null
@onready var sprite: Sprite2D = $Sprite

func setup(hp: int) -> void:
	max_hp = max(hp, 1)
	current_hp = max_hp
	_update_visual()

func setup_linked(source: PotTarget) -> void:
	shared_pot = source
	if not source.hp_changed.is_connected(_on_shared_hp_changed):
		source.hp_changed.connect(_on_shared_hp_changed)
	max_hp = source.max_hp
	current_hp = source.current_hp
	_update_visual()

func get_hp_source() -> PotTarget:
	return shared_pot if shared_pot != null else self

func _on_shared_hp_changed(current: int, maximum: int) -> void:
	if shared_pot == null:
		return
	current_hp = current
	max_hp = maximum
	_update_visual()

func take_leak_damage(amount: int) -> void:
	if shared_pot != null:
		shared_pot.take_leak_damage(amount)
		return
	if current_hp <= 0:
		return
	current_hp = max(0, current_hp - max(amount, 0))
	Global.set_bowls(current_hp)
	_update_visual()
	hp_changed.emit(current_hp, max_hp)
	if current_hp <= 0:
		defeated.emit()

func _update_visual() -> void:
	if sprite == null:
		return
	var ratio := float(current_hp) / float(max(max_hp, 1))
	var path := "res://assets/art/unified/shared/ui/pot/pot_full.png"
	if ratio <= 0.25:
		path = "res://assets/art/unified/shared/ui/pot/pot_low.png"
	elif ratio <= 0.5:
		path = "res://assets/art/unified/shared/ui/pot/pot_half.png"
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
