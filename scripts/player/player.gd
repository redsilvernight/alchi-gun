extends Character
signal instance_hud(hud: Node)
signal instance_projectile(data: Dictionary)
@export var speed: float = 330.0
@export var invulnerability_duration: float = 1.0
const DASH_SPEED_MULTIPLIER: float = 2.6
const DASH_DURATION: float = 0.18
const DASH_COOLDOWN: float = 0.65
const DASH_INVULN_DURATION: float = 0.22
const LOW_HEALTH_RATIO: float = 0.3
const HIT_RECOIL_DISTANCE: float = 9.0
const TEAMMATE_SHOT_DB: float = -5.0
@export var hud_scene: PackedScene = preload("res://scenes/HUD/hud.tscn")
@export var inventory_screen_scene: PackedScene = preload("res://scenes/ui/inventory_screen.tscn")
@export var alchemy_crafting_scene: PackedScene = preload("res://scenes/ui/alchemy_crafting.tscn")
@export var weapon_crafting_scene: PackedScene = preload("res://scenes/ui/weapon_crafting.tscn")
@export var pause_menu_scene: PackedScene = preload("res://scenes/ui/pause_menu.tscn")
@onready var player_camera: Camera2D = $Camera2D
@onready var damage_timer: Timer = $DamageTimer
@onready var weapon: Weapon = $Weapon
@onready var inventory: Inventory = $Inventory
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var sprite: AnimatedSprite2D = $Sprite2D
@onready var _motion := HeroMotion.new(sprite)
@onready var _light: PointLight2D = $PlayerLight
@onready var water_fire_indicator: PlayerFireIndicator = $WaterFireIndicator
@onready var mixture_fire_indicator: PlayerFireIndicator = $MixtureFireIndicator
var was_water_pressed: bool = false
var was_mixture_pressed: bool = false
var last_aim_direction: Vector2 = Vector2.RIGHT
var last_stick_activity_time: float = -INF
var last_mouse_activity_time: float = -INF
var last_mouse_screen_position: Vector2 = Vector2.ZERO
var mouse_position_initialized: bool = false
var last_movement_activity_time: float = -INF
var inventory_screen: Node = null
var alchemy_crafting_screen: Node = null
var weapon_crafting_screen: Node = null
var _pending_fire_type: String = ""
var _pending_fire_direction: Vector2 = Vector2.ZERO
var _footstep_last_frame: int = -1
var _death_animation_done: bool = false
var _dungeon_camera_mode: bool = false
var _combat_enabled: bool = true
var _dash_time_left: float = 0.0
var _dash_cooldown_left: float = 0.0
var _dash_direction: Vector2 = Vector2.ZERO
var _shown_fire_type: String = "water"
var shown_animation: StringName:
	get:
		return ($Sprite2D as AnimatedSprite2D).animation
	set(value):
		var body: AnimatedSprite2D = $Sprite2D
		if not is_dead and not value.begins_with("death") and body.animation != value:
			body.play(value)
var _camera_controller: PlayerCameraController
var _spectator: PlayerSpectator
var _last_known_lifepoint: float = 0.0

func _ready() -> void:
	super()
	_last_known_lifepoint = max_lifepoint
	add_to_group("Players")
	add_child(_motion)
	_play_arrival.call_deferred()
	_camera_controller = PlayerCameraController.new(player_camera)
	_spectator = PlayerSpectator.new(self, player_camera)
	_light.visible = Settings.dynamic_lighting
	Settings.dynamic_lighting_changed.connect(func(enabled: bool) -> void: _light.visible = enabled)
	damage_timer.wait_time = invulnerability_duration
	weapon.projectile_requested.connect(_on_projectile_requested)
	died.connect(_on_died)
	health_changed.connect(_on_health_changed)
	healed.connect(_on_healed)
	lifepoint_restored.connect(_on_healed)
	sprite.play()
	sprite.animation_finished.connect(_on_sprite_animation_finished)
	if is_multiplayer_authority():
		player_camera.enabled = true
		get_viewport().size_changed.connect(_on_viewport_size_changed)
		var hud = hud_scene.instantiate()
		var life_bar = hud.get_node("VialPouch/VBoxBar").get_node("LifeBar")
		health_changed.connect(life_bar._on_heal_changed)
		healed.connect(life_bar._on_heal_changed)
		lifepoint_restored.connect(life_bar.show_life)
		var mixture_bar = hud.get_node("VialPouch/VBoxBar").get_node("MixtureBar")
		weapon.ammo_changed.connect(mixture_bar._on_ammo_changed)
		mixture_bar._on_ammo_changed(weapon.mixture_max_capacity, weapon.current_mixture_ammo)
		instance_hud.emit(hud)
		life_bar.show_life(max_lifepoint, lifepoint)
		var inventory_screen_instance = inventory_screen_scene.instantiate()
		add_child(inventory_screen_instance)
		inventory_screen_instance.bind_inventory(inventory)
		inventory_screen_instance.bind_weapon(weapon)
		inventory_screen = inventory_screen_instance
		var alchemy_crafting = alchemy_crafting_scene.instantiate()
		add_child(alchemy_crafting)
		alchemy_crafting.bind_inventory(inventory)
		alchemy_crafting_screen = alchemy_crafting
		var weapon_crafting = weapon_crafting_scene.instantiate()
		add_child(weapon_crafting)
		weapon_crafting.bind_inventory(inventory)
		weapon_crafting_screen = weapon_crafting
		add_child(pause_menu_scene.instantiate())
	else:
		player_camera.enabled = false
		if not multiplayer.is_server() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_request_corpse.rpc_id(1)

func enable_dungeon_camera_mode() -> void:
	_dungeon_camera_mode = true
	if not is_inside_tree():
		call_deferred("enable_dungeon_camera_mode")
		return
	if not is_multiplayer_authority():
		return
	_camera_controller.update_zoom(get_viewport_rect().size)
	_camera_controller.update_room_limits(global_position)

func disable_combat() -> void:
	_combat_enabled = false
	if not is_inside_tree():
		call_deferred("disable_combat")
		return
	water_fire_indicator.visible = false
	mixture_fire_indicator.visible = false

func _on_viewport_size_changed() -> void:
	if _dungeon_camera_mode:
		_camera_controller.update_zoom(get_viewport_rect().size)

func _play_arrival() -> void:
	while RunManager.is_loading():
		await get_tree().process_frame
	if not is_dead:
		_motion.reveal()

func _process(_delta: float) -> void:
	if is_dead:
		return
	if _combat_enabled:
		water_fire_indicator.set_fill_ratio(weapon.get_water_cooldown_ratio())
		mixture_fire_indicator.set_fill_ratio(weapon.get_mixture_cooldown_ratio())
	if not sprite.animation.begins_with("walk-"):
		_footstep_last_frame = -1
		return
	var current_frame: int = sprite.frame
	if current_frame == _footstep_last_frame:
		return
	_footstep_last_frame = current_frame
	var frame_count: int = sprite.sprite_frames.get_frame_count(sprite.animation)
	if current_frame == 0 or current_frame == frame_count / 2:
		AudioManager.play_sfx(RunManager.footstep_key_for_floor(RunManager.current_floor))

func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	if is_dead:
		if _death_animation_done:
			_spectator.process(_dungeon_camera_mode, _camera_controller.update_room_limits)
		return
	if _dash_cooldown_left > 0.0:
		_dash_cooldown_left -= delta
	var aim_direction: Vector2 = _get_aim_direction()
	var input_direction: Vector2 = Vector2.ZERO if _is_ui_open() else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var facing_direction: Vector2 = _get_facing_direction(aim_direction, input_direction)
	_update_facing(facing_direction, input_direction.length() > 0.0)
	if _dash_time_left <= 0.0 and _dash_cooldown_left <= 0.0 and _combat_enabled and not _is_ui_open() and Input.is_action_just_pressed("dash"):
		_start_dash(input_direction, facing_direction)
	var water_pressed: bool = _combat_enabled and Input.is_action_pressed("fire_water") and weapon.is_water_fire_rate_ready()
	var mixture_pressed: bool = _combat_enabled and Input.is_action_pressed("fire_mixture") and weapon.is_mixture_fire_rate_ready()
	var fire_type := ""
	if not _is_ui_open():
		if water_pressed and not mixture_pressed:
			fire_type = "water"
		elif mixture_pressed and not water_pressed:
			fire_type = "mixture"
		elif water_pressed and mixture_pressed:
			if was_water_pressed:
				fire_type = "water"
			elif was_mixture_pressed:
				fire_type = "mixture"
			else:
				fire_type = "water"
	_try_play_attack_animation(aim_direction, fire_type)
	was_water_pressed = water_pressed
	was_mixture_pressed = mixture_pressed
	if _dash_time_left > 0.0:
		_dash_time_left -= delta
		move(_dash_direction, speed * DASH_SPEED_MULTIPLIER * weapon.dash_speed_modifier)
	else:
		move(input_direction, speed)
	if _dungeon_camera_mode:
		_camera_controller.follow(global_position)

func _start_dash(input_direction: Vector2, facing_direction: Vector2) -> void:
	var direction: Vector2 = input_direction if input_direction.length() > 0.0 else facing_direction
	if direction.length() < 0.001:
		return
	_dash_direction = direction.normalized()
	_dash_time_left = DASH_DURATION * weapon.dash_duration_modifier
	_dash_cooldown_left = DASH_COOLDOWN * weapon.dash_cooldown_modifier
	_motion.dash(_dash_direction, _dash_time_left)
	_camera_controller.shake(4.0, 0.12)
	AudioManager.play_sfx("dash")
	_rpc_start_dash_trail.rpc(_dash_direction)
	request_dash.rpc_id(1)

@rpc("authority", "call_remote", "reliable")
func _rpc_start_dash_trail(direction: Vector2) -> void:
	_motion.dash(direction, DASH_DURATION * weapon.dash_duration_modifier)
	AudioManager.play_sfx_at("dash", global_position)

@rpc("any_peer", "call_local", "reliable")
func request_dash() -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id != int(name):
		return
	if is_dead:
		return
	can_take_damage = false
	await get_tree().create_timer(DASH_INVULN_DURATION).timeout
	if is_instance_valid(self) and not is_dead:
		can_take_damage = true

@rpc("any_peer", "call_local", "reliable")
func request_fire(fire_type: String, direction: Vector2) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id != int(name):
		return
	if fire_type == "water":
		weapon.try_fire_water(direction)
	else:
		weapon.try_fire_mixture(direction)

func _get_aim_direction() -> Vector2:
	var now: float = Time.get_ticks_msec() / 1000.0
	var stick_input: Vector2 = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick_input.length() > 0.0:
		last_stick_activity_time = now
	var current_mouse_screen_position: Vector2 = get_viewport().get_mouse_position()
	if not mouse_position_initialized:
		last_mouse_screen_position = current_mouse_screen_position
		mouse_position_initialized = true
	elif current_mouse_screen_position != last_mouse_screen_position:
		last_mouse_activity_time = now
		last_mouse_screen_position = current_mouse_screen_position
	if last_stick_activity_time > last_mouse_activity_time:
		if stick_input.length() > 0.0:
			last_aim_direction = stick_input.normalized()
	else:
		var mouse_delta: Vector2 = get_global_mouse_position() - global_position
		if mouse_delta.length() > 0.0:
			last_aim_direction = mouse_delta.normalized()
	return last_aim_direction

func _get_facing_direction(aim_direction: Vector2, input_direction: Vector2) -> Vector2:
	var now: float = Time.get_ticks_msec() / 1000.0
	if input_direction.length() > 0.0:
		last_movement_activity_time = now
	var aim_activity_time: float = max(last_stick_activity_time, last_mouse_activity_time)
	if last_movement_activity_time >= aim_activity_time and input_direction.length() > 0.0:
		return input_direction.normalized()
	return aim_direction

func _update_facing(direction: Vector2, is_moving: bool) -> void:
	if sprite.is_playing() and (sprite.animation.begins_with("attack") or (sprite.animation.begins_with("recoil") and not is_moving)):
		return
	if direction.length() < 0.001:
		return
	var prefix := "walk-" if is_moving else "idle-"
	var anim_name := StringName(prefix + FacingDirection.label_for(direction))
	if sprite.animation != anim_name:
		sprite.play(anim_name)

func _is_ui_open() -> bool:
	if inventory_screen and inventory_screen.is_open():
		return true
	if alchemy_crafting_screen and alchemy_crafting_screen.is_open():
		return true
	if weapon_crafting_screen and weapon_crafting_screen.is_open():
		return true
	return false

func _is_other_ui_open(exclude: Node) -> bool:
	if inventory_screen and inventory_screen != exclude and inventory_screen.is_open():
		return true
	if alchemy_crafting_screen and alchemy_crafting_screen != exclude and alchemy_crafting_screen.is_open():
		return true
	if weapon_crafting_screen and weapon_crafting_screen != exclude and weapon_crafting_screen.is_open():
		return true
	return false

func _try_play_attack_animation(direction: Vector2, fire_type: String) -> void:
	if fire_type == "" or direction.length() < 0.001:
		return
	if sprite.animation.begins_with("attack") and sprite.is_playing():
		return
	_pending_fire_type = fire_type
	_pending_fire_direction = direction
	var anim_name := "attack-" + FacingDirection.label_for(direction)
	_play_attack_animation(anim_name, fire_type)
	_rpc_play_attack_animation.rpc(anim_name, fire_type)

@rpc("authority", "call_remote", "reliable")
func _rpc_play_attack_animation(anim_name: String, fire_type: String) -> void:
	if is_dead:
		return
	_play_attack_animation(anim_name, fire_type)
	if anim_name.begins_with("recoil"):
		weapon.play_fire_sfx_at(fire_type, global_position, TEAMMATE_SHOT_DB)

func _play_attack_animation(anim_name: String, fire_type: String) -> void:
	_shown_fire_type = fire_type
	sprite.play(StringName(anim_name))
	if anim_name.begins_with("recoil"):
		_motion.shoot(_facing_label(), _fire_palette())
	else:
		_motion.aim(_facing_label(), _fire_palette())

func _facing_label() -> String:
	return sprite.animation.substr(sprite.animation.find("-") + 1)

func _fire_palette() -> PackedColorArray:
	if _shown_fire_type == "water":
		return HeroVfx.WATER_PALETTE
	return HeroVfx.mixture_palette(weapon.mixture_impact_effect)

func _on_sprite_animation_finished() -> void:
	if not sprite.animation.begins_with("attack"):
		return
	if _pending_fire_type == "":
		return
	if _pending_fire_type == "mixture" and not weapon.can_fire_mixture_locally():
		AudioManager.play_sfx("weapon_empty")
	else:
		if _pending_fire_type == "water":
			AudioManager.play_sfx("fire_water")
		else:
			weapon.play_mixture_fire_sfx()
		if is_multiplayer_authority():
			_camera_controller.shake(2.5, 0.08)
		var recoil_name := "recoil-" + _facing_label()
		_play_attack_animation(recoil_name, _pending_fire_type)
		_rpc_play_attack_animation.rpc(recoil_name, _pending_fire_type)
	request_fire.rpc_id(1, _pending_fire_type, _pending_fire_direction)
	_pending_fire_type = ""

@rpc("any_peer", "call_remote", "reliable")
func _request_corpse() -> void:
	if multiplayer.is_server() and is_dead:
		_rpc_lie_dead.rpc_id(multiplayer.get_remote_sender_id(), sprite.global_position, String(sprite.animation))

@rpc("any_peer", "call_remote", "reliable")
func _rpc_lie_dead(at: Vector2, anim_name: String) -> void:
	if multiplayer.get_remote_sender_id() != 1 or is_dead:
		return
	is_dead = true
	sprite.play(StringName(anim_name))
	_fall()
	sprite.global_position = at
	_motion.lie_dead()
	_death_animation_done = true

func open_alchemy_crafting() -> void:
	if alchemy_crafting_screen == null:
		return
	if not alchemy_crafting_screen.is_open() and _is_other_ui_open(alchemy_crafting_screen):
		return
	alchemy_crafting_screen.toggle()

func close_alchemy_crafting() -> void:
	if alchemy_crafting_screen:
		alchemy_crafting_screen.close()

func open_weapon_crafting() -> void:
	if weapon_crafting_screen == null:
		return
	if not weapon_crafting_screen.is_open() and _is_other_ui_open(weapon_crafting_screen):
		return
	weapon_crafting_screen.toggle()

func close_weapon_crafting() -> void:
	if weapon_crafting_screen:
		weapon_crafting_screen.close()

func can_open_inventory() -> bool:
	return not _is_other_ui_open(inventory_screen)

@rpc("any_peer", "call_local", "reliable")
func request_equip_weapon_part(part_path: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id != int(name):
		return

	var owned_part: Resource = null
	for part in inventory.weapon_parts:
		if part.resource_path == part_path:
			owned_part = part
			break
	if owned_part == null:
		return

	var new_piece: Resource = load(part_path)
	var old_piece: Resource = weapon.get_socket_occupant(new_piece)

	inventory.remove_weapon_part(owned_part)
	weapon.equip_networked(new_piece)

	if old_piece != null and old_piece.resource_path != "":
		inventory.add_weapon_part(old_piece)

const MAX_INGREDIENTS_PER_CRAFT: int = 3

@rpc("any_peer", "call_local", "reliable")
func request_craft_mixture(ingredient_paths: Array[String]) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id != int(name):
		return
	if ingredient_paths.is_empty():
		return
	if ingredient_paths.size() > MAX_INGREDIENTS_PER_CRAFT:
		return
	if RunManager.has_used_alchemy(sender_id):
		return

	var required_counts: Dictionary = {}
	for path in ingredient_paths:
		required_counts[path] = required_counts.get(path, 0) + 1

	for path in required_counts.keys():
		var ingredient: Ingredient = load(path) as Ingredient
		if ingredient == null:
			push_error("request_craft_mixture: ingrédient introuvable: %s" % path)
			return
		if inventory.get_ingredient_count(ingredient) < required_counts[path]:
			return

	for path in required_counts.keys():
		inventory.remove_ingredient(load(path) as Ingredient, required_counts[path])

	var combined_ingredient_paths: Array[String] = weapon.mixture_ingredient_paths.duplicate()
	combined_ingredient_paths.append_array(ingredient_paths)

	var full_recipe: Array[Ingredient] = []
	for path in combined_ingredient_paths:
		full_recipe.append(load(path) as Ingredient)

	var mixture: Mixture = AlchemyResolver.resoudre(full_recipe)
	var effect: ImpactEffect = MixtureToEffect.convertir(mixture)
	weapon.mixture_impact_effect = effect
	var barrel_bounce_count: int = weapon.barrel_mixture.bounce_count if weapon.barrel_mixture else 0
	weapon.mixture_bounce_count = barrel_bounce_count + MixtureToEffect.extraire_bounce_count(mixture)
	weapon.set_mixture_ingredients_networked(combined_ingredient_paths)
	RunManager.mark_alchemy_used(sender_id)
	print("Mixture appliquée pour %s: %s" % [name, effect])

func _on_projectile_requested(data: Dictionary) -> void:
	instance_projectile.emit(data)

func _on_damage_timer_timeout() -> void:
	can_take_damage = true

func _start_invulnerability() -> void:
	can_take_damage = false
	damage_timer.start()

@rpc("any_peer", "call_local", "reliable")
func teleport(new_position: Vector2) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	position = new_position

func kill() -> void:
	pass

func _on_died() -> void:
	_fall()
	if is_multiplayer_authority():
		_camera_controller.shake(9.0, 0.3)
	sprite.play(StringName("death-" + _facing_label()))
	await sprite.animation_finished
	_death_animation_done = true
	if is_multiplayer_authority():
		_spectator.show_label(self)
		_spectator.pick_target()
		player_camera.position_smoothing_enabled = true
		player_camera.position_smoothing_speed = 2.5

func _fall() -> void:
	collision_shape.set_deferred("disabled", true)
	water_fire_indicator.visible = false
	mixture_fire_indicator.visible = false
	_motion.collapse(HeroVfx.mixture_palette(weapon.mixture_impact_effect))

func _on_health_changed(_max_lifepoint: float, lifepoint: float) -> void:
	var previous_lifepoint: float = _last_known_lifepoint
	var damage_taken: float = maxf(previous_lifepoint - lifepoint, 0.0)
	_last_known_lifepoint = lifepoint
	if lifepoint <= 0:
		return
	if is_multiplayer_authority():
		_camera_controller.shake_for_damage(damage_taken)
		HitStop.trigger_for_damage(damage_taken, max_lifepoint)
		_maybe_warn_low_health(previous_lifepoint, lifepoint)

func _flash_hit() -> void:
	var push := Vector2.ZERO
	var closest_distance := INF
	for enemy: Node2D in get_tree().get_nodes_in_group("Enemies"):
		var distance := global_position.distance_squared_to(enemy.global_position)
		if not enemy.is_dead and distance < closest_distance:
			closest_distance = distance
			push = enemy.global_position.direction_to(global_position)
	if push == Vector2.ZERO:
		push = -HeroMotion.direction_of(_facing_label())
	_motion.hit(push, HIT_RECOIL_DISTANCE)

func _maybe_warn_low_health(previous_lifepoint: float, lifepoint: float) -> void:
	if max_lifepoint <= 0.0:
		return
	var previous_ratio: float = previous_lifepoint / max_lifepoint
	var current_ratio: float = lifepoint / max_lifepoint
	if current_ratio <= LOW_HEALTH_RATIO and previous_ratio > LOW_HEALTH_RATIO:
		AudioManager.play_sfx("low_health")

func shake_camera(amount: float, duration: float) -> void:
	_camera_controller.shake(amount, duration)

func on_hit_dealt(damage: float, target_max_lifepoint: float) -> void:
	_camera_controller.shake_for_damage(damage)
	HitStop.trigger_for_damage(damage, target_max_lifepoint)

func _on_healed(_max_lifepoint: float, lifepoint: float) -> void:
	_last_known_lifepoint = lifepoint
