extends Node

# Runtime limits and pooled resources. This node is autoloaded so gameplay objects
# can return themselves without depending on a particular scene hierarchy.
const SETTINGS := {
	"low": {"msaa": 0, "max_enemies": 50, "max_projectiles": 30, "particle_quality": 0.5, "shadow_quality": 0},
	"medium": {"msaa": 1, "max_enemies": 100, "max_projectiles": 60, "particle_quality": 0.8, "shadow_quality": 1},
	"high": {"msaa": 2, "max_enemies": 200, "max_projectiles": 120, "particle_quality": 1.0, "shadow_quality": 2}
}

const ENEMY_SCENE := preload("res://scenes/enemies/BaseEnemy.tscn")
const RICE_BALL_SCENE := preload("res://scenes/projectiles/RiceBallProjectile.tscn")
const BASIN_SCENE := preload("res://scenes/projectiles/BasinProjectile.tscn")

var current_settings: String = "medium"
var enemy_count: int = 0
var projectile_count: int = 0

var _enemy_pool: Array[Node2D] = []
var _rice_ball_pool: Array[Node2D] = []
var _basin_pool: Array[Node2D] = []
var _active_enemies: Array[Node2D] = []
var _active_towers: Array[Node2D] = []
var _active_projectiles: Array[Node2D] = []

func _ready() -> void:
	detect_performance_level()
	apply_settings(current_settings)

func detect_performance_level() -> void:
	# Use the startup frame rate only to select rendering defaults. Pooling itself
	# never applies a gameplay limit.
	var fps: int = Engine.get_frames_per_second()
	if fps < 30:
		current_settings = "low"
	elif fps < 60:
		current_settings = "medium"
	else:
		current_settings = "high"

func apply_settings(level: String) -> void:
	var settings: Dictionary = SETTINGS.get(level, SETTINGS["medium"])
	if get_viewport() != null:
		get_viewport().msaa_2d = int(settings.msaa)
	ProjectSettings.set_setting("performance/max_enemies", settings.max_enemies)
	ProjectSettings.set_setting("performance/max_projectiles", settings.max_projectiles)

func acquire_enemy(parent: Node) -> Node2D:
	var enemy: Node2D = _take_from_pool(_enemy_pool)
	if enemy == null:
		enemy = ENEMY_SCENE.instantiate() as Node2D
	if enemy.get_parent() != parent:
		parent.add_child(enemy)
	enemy.process_mode = Node.PROCESS_MODE_INHERIT
	enemy.visible = true
	register_enemy(enemy)
	_add_to_game_array("enemies", enemy)
	return enemy

func release_enemy(enemy: Node2D) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	unregister_enemy(enemy)
	_remove_from_game_array("enemies", enemy)
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	enemy.visible = false
	if not _enemy_pool.has(enemy):
		_enemy_pool.append(enemy)

func acquire_rice_ball(parent: Node) -> Node2D:
	return _acquire_projectile(_rice_ball_pool, RICE_BALL_SCENE, parent, "rice_ball")

func acquire_basin(parent: Node) -> Node2D:
	return _acquire_projectile(_basin_pool, BASIN_SCENE, parent, "basin")

func _acquire_projectile(pool: Array[Node2D], scene: PackedScene, parent: Node, kind: String) -> Node2D:
	var projectile: Node2D = _take_from_pool(pool)
	if projectile == null:
		projectile = scene.instantiate() as Node2D
	if projectile.get_parent() != parent:
		parent.add_child(projectile)
	projectile.process_mode = Node.PROCESS_MODE_INHERIT
	projectile.visible = true
	projectile.set_meta("pool_kind", kind)
	if not _active_projectiles.has(projectile):
		_active_projectiles.append(projectile)
	projectile_count = _active_projectiles.size()
	return projectile

func release_projectile(projectile: Node2D) -> void:
	if projectile == null or not is_instance_valid(projectile):
		return
	_active_projectiles.erase(projectile)
	_remove_from_game_array("projectiles", projectile)
	projectile.process_mode = Node.PROCESS_MODE_DISABLED
	projectile.visible = false
	var kind: String = str(projectile.get_meta("pool_kind", ""))
	var pool: Array[Node2D] = _rice_ball_pool if kind == "rice_ball" else _basin_pool
	if not pool.has(projectile):
		pool.append(projectile)
	projectile_count = _active_projectiles.size()

func register_enemy(enemy: Node2D) -> void:
	if enemy != null and is_instance_valid(enemy) and not _active_enemies.has(enemy):
		_active_enemies.append(enemy)
	enemy_count = _active_enemies.size()

func unregister_enemy(enemy: Node2D) -> void:
	_active_enemies.erase(enemy)
	enemy_count = _active_enemies.size()

func register_tower(tower: Node2D) -> void:
	if tower != null and is_instance_valid(tower) and not _active_towers.has(tower):
		_active_towers.append(tower)

func unregister_tower(tower: Node2D) -> void:
	_active_towers.erase(tower)

func get_active_enemies() -> Array[Node2D]:
	_prune_registry(_active_enemies)
	return _active_enemies

func get_active_towers() -> Array[Node2D]:
	_prune_registry(_active_towers)
	return _active_towers

func get_active_projectiles() -> Array[Node2D]:
	_prune_registry(_active_projectiles)
	return _active_projectiles

func check_enemy_limit() -> bool:
	return enemy_count < int(ProjectSettings.get_setting("performance/max_enemies", 100))

func check_projectile_limit() -> bool:
	return projectile_count < int(ProjectSettings.get_setting("performance/max_projectiles", 60))

func increment_enemy_count() -> void:
	enemy_count += 1

func decrement_enemy_count() -> void:
	enemy_count = max(0, enemy_count - 1)

func increment_projectile_count() -> void:
	projectile_count += 1

func decrement_projectile_count() -> void:
	projectile_count = max(0, projectile_count - 1)

func cleanup_old_objects() -> void:
	_prune_registry(_active_enemies)
	_prune_registry(_active_towers)
	_prune_registry(_active_projectiles)
	enemy_count = _active_enemies.size()
	projectile_count = _active_projectiles.size()

func _take_from_pool(pool: Array[Node2D]) -> Node2D:
	while not pool.is_empty():
		var candidate: Node2D = pool.pop_back() as Node2D
		if candidate != null and is_instance_valid(candidate):
			return candidate
	return null

func _prune_registry(registry: Array[Node2D]) -> void:
	for i in range(registry.size() - 1, -1, -1):
		if not is_instance_valid(registry[i]):
			registry.remove_at(i)

func _add_to_game_array(property_name: String, object: Node2D) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var objects_variant: Variant = scene.get(property_name)
	if objects_variant is Array and not objects_variant.has(object):
		objects_variant.append(object)

func _remove_from_game_array(property_name: String, object: Node2D) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var objects_variant: Variant = scene.get(property_name)
	if objects_variant is Array:
		objects_variant.erase(object)
