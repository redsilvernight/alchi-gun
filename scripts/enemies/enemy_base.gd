class_name EnemyBase
extends Character

var active: bool = false

@export var currency_reward: int = 5

var carries_ingredient_path: String = ""
var origin_room: Room = null

# Contre-picks (F.5) : -1 = aucun, sinon Ingredient.TypeAlchimie. Ne touche que les degats elementaires (mixtures et explosions de hazards).
@export_enum("Aucun:-1", "Feu:0", "Givre:1", "Poison:2", "Electrique:3", "Explosif:5") var vulnerable_to: int = -1
@export_enum("Aucun:-1", "Feu:0", "Givre:1", "Poison:2", "Electrique:3", "Explosif:5") var resistant_to: int = -1
const VULNERABLE_MULTIPLIER: float = 1.5
const RESISTANT_MULTIPLIER: float = 0.6
const AFFINITY_POPUP_INTERVAL_MS: int = 1000
# Serveur : type -> prochain instant d'envoi, pour qu'un element n'en masque pas un autre.
var _next_affinity_popup_ms: Dictionary[int, int] = {}

# Equilibrage (R.4) : PV des ennemis non boss selon l'etage. Calcule localement par chaque pair
# a partir de RunManager.current_floor (synchronise avant la generation), comme pour les boss.
const FLAT_FLOORS: int = 2
const EARLY_LAST_FLOOR: int = 5
const EARLY_GROWTH_PER_FLOOR: float = 0.7
const LATE_GROWTH_PER_FLOOR: float = 0.05

static func lifepoint_multiplier_for_floor(floor_level: int) -> float:
	var early: int = clampi(floor_level - FLAT_FLOORS, 0, EARLY_LAST_FLOOR - FLAT_FLOORS)
	var late: int = maxi(0, floor_level - EARLY_LAST_FLOOR)
	return 1.0 + EARLY_GROWTH_PER_FLOOR * early + LATE_GROWTH_PER_FLOOR * late

func _floor_lifepoint_multiplier() -> float:
	return lifepoint_multiplier_for_floor(RunManager.current_floor)

const AMBIENT_MIN_INTERVAL: float = 4.0
const AMBIENT_MAX_INTERVAL: float = 10.0
const AMBIENT_RANGE: float = 1400.0
@export var ambient_sfx_key: String = "mob_ambient_1"

const REVEAL_VFX_SCENE: PackedScene = preload("res://scenes/effects/enemy_reveal_vfx.tscn")
const REVEAL_SFX_VOLUME_DB: float = 5.0

const VISIBLE_PATH := ^".:visible"
const DEATH_FREE_DELAY: float = 0.3

var motion: SpriteMotion = null

var _strike: AnnouncedAttack = null

var _ambient_timer: float = 0.0

var nav_agent: NavigationAgent2D

var speed_multiplier: float = 1.0
var _slow_timer: Timer

func _init() -> void:
	visible = false

func _enter_tree() -> void:
	var synchronizer := get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
	if synchronizer == null or synchronizer.replication_config.has_property(VISIBLE_PATH):
		return
	synchronizer.replication_config.add_property(VISIBLE_PATH)
	synchronizer.replication_config.property_set_spawn(VISIBLE_PATH, true)
	synchronizer.replication_config.property_set_replication_mode(VISIBLE_PATH, SceneReplicationConfig.REPLICATION_MODE_NEVER)

func _ready() -> void:
	max_lifepoint *= _floor_lifepoint_multiplier()
	super()
	nav_agent = NavigationAgent2D.new()
	nav_agent.path_desired_distance = 8.0
	nav_agent.target_desired_distance = 8.0
	nav_agent.avoidance_enabled = true
	nav_agent.radius = 28.0
	add_child(nav_agent)
	nav_agent.velocity_computed.connect(_on_nav_velocity_computed)
	add_to_group("Enemies")
	for child in get_children():
		if child is AnnouncedAttack:
			_strike = child
	_reset_ambient_timer()
	_setup_shadow()
	if multiplayer.is_server():
		multiplayer.peer_connected.connect(_send_state)
	var animated_sprite := get_node_or_null("Sprite2D") as AnimatedSprite2D
	if animated_sprite != null:
		motion = SpriteMotion.new(animated_sprite)
		add_child(motion)
		died.connect(motion.die)
	if vulnerable_to >= 0 or resistant_to >= 0:
		var badge := ElementBadge.new(vulnerable_to, resistant_to)
		add_child(badge)
		died.connect(badge.hide)

# Joueur arrivant en cours de partie : vie et maximum (mis a l'echelle de l'etage) du serveur.
func _send_state(peer_id: int) -> void:
	_update_health.rpc_id(peer_id, max_lifepoint, lifepoint)

func affinity_multiplier(type_alchimie: int) -> float:
	if type_alchimie == vulnerable_to:
		return VULNERABLE_MULTIPLIER
	return RESISTANT_MULTIPLIER if type_alchimie == resistant_to else 1.0

func take_typed_damage(amount: float, type_alchimie: int) -> void:
	var multiplier: float = affinity_multiplier(type_alchimie)
	var previous_lifepoint: float = lifepoint
	take_damage(amount * multiplier)
	# Rien a signaler si le coup n'a pas porte (parade, invulnerabilite, client).
	if multiplier == 1.0 or not visible or not multiplayer.is_server() or lifepoint >= previous_lifepoint:
		return
	var now: int = Time.get_ticks_msec()
	if now < _next_affinity_popup_ms.get(type_alchimie, 0):
		return
	_next_affinity_popup_ms[type_alchimie] = now + AFFINITY_POPUP_INTERVAL_MS
	_rpc_show_affinity.rpc(type_alchimie, multiplier > 1.0)

@rpc("authority", "call_local", "unreliable")
func _rpc_show_affinity(type_alchimie: int, is_weak: bool) -> void:
	ElementBadge.popup(get_parent(), global_position, type_alchimie, is_weak)

const DEFAULT_SHADOW_CAPSULE_RADIUS: float = 32.0

func _setup_shadow() -> void:
	var sprite: CanvasItem = get_node_or_null("Sprite2D")
	if sprite != null:
		sprite.light_mask = 2
	var capsule_radius: float = DEFAULT_SHADOW_CAPSULE_RADIUS
	var collision: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if collision != null and collision.shape is CapsuleShape2D:
		capsule_radius = (collision.shape as CapsuleShape2D).radius
	var radius_x: float = capsule_radius * 0.55
	var radius_y: float = capsule_radius * 0.32
	var points := PackedVector2Array()
	const POINT_COUNT: int = 8
	for i in POINT_COUNT:
		var angle: float = TAU * i / POINT_COUNT
		points.append(Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	var occluder_polygon := OccluderPolygon2D.new()
	occluder_polygon.polygon = points
	var occluder := LightOccluder2D.new()
	occluder.occluder = occluder_polygon
	occluder.position = Vector2(0, radius_y * 1.4)
	add_child(occluder)

func move(direction: Vector2, speed: float) -> void:
	super(direction, speed * speed_multiplier)

func move_toward_position(target_position: Vector2, speed: float) -> void:
	nav_agent.target_position = target_position
	if nav_agent.is_navigation_finished():
		move(Vector2.ZERO, 0.0)
		return
	var next_point: Vector2 = nav_agent.get_next_path_position()
	nav_agent.set_velocity(global_position.direction_to(next_point) * speed * speed_multiplier)

func apply_slow(multiplier: float, duration: float) -> void:
	speed_multiplier = multiplier
	if _slow_timer == null:
		_slow_timer = Timer.new()
		_slow_timer.one_shot = true
		add_child(_slow_timer)
		_slow_timer.timeout.connect(func() -> void: speed_multiplier = 1.0)
	_slow_timer.start(duration)

var _pull_target_position: Vector2 = Vector2.ZERO
var _pull_strength: float = 0.0
var _pull_timer: Timer

func apply_pull(target_position: Vector2, strength: float, duration: float) -> void:
	_pull_target_position = target_position
	_pull_strength = strength
	if _pull_timer == null:
		_pull_timer = Timer.new()
		_pull_timer.one_shot = true
		add_child(_pull_timer)
	_pull_timer.start(duration)

func is_being_pulled() -> bool:
	return _pull_timer != null and _pull_timer.time_left > 0.0

func _process_pull(_delta: float) -> bool:
	if not is_being_pulled():
		return false
	velocity = global_position.direction_to(_pull_target_position) * _pull_strength
	move_and_slide()
	return true

func _is_striking() -> bool:
	return _strike != null and _strike.is_striking()

func _is_busy() -> bool:
	return _strike != null and _strike.is_busy()

func _on_nav_velocity_computed(safe_velocity: Vector2) -> void:
	if _is_busy():
		return
	velocity = safe_velocity
	move_and_slide()

func _process(delta: float) -> void:
	if is_dead:
		return
	_ambient_timer -= delta
	if _ambient_timer <= 0.0:
		_reset_ambient_timer()
		_maybe_play_ambient_sound()

func _reset_ambient_timer() -> void:
	_ambient_timer = randf_range(AMBIENT_MIN_INTERVAL, AMBIENT_MAX_INTERVAL)

func _maybe_play_ambient_sound() -> void:
	var player: Node2D = _closest_living_player()
	if player == null:
		return
	if global_position.distance_to(player.global_position) > AMBIENT_RANGE:
		return
	AudioManager.play_sfx_at(ambient_sfx_key, global_position)

func _get_hit_sfx_key() -> String:
	return "hit_enemy"

static func has_sfx(key: String) -> bool:
	return key != "" and [".ogg", ".wav"].any(func(extension: String) -> bool: return ResourceLoader.exists(AudioManager.SFX_DIR + key + extension))

func _get_death_sfx_key() -> String:
	return "creature_shatter" if motion != null and has_sfx("creature_shatter") else super()

@rpc("any_peer", "call_local", "reliable")
func _rpc_reveal() -> void:
	visible = true
	if motion != null:
		motion.reveal()
	else:
		add_child(REVEAL_VFX_SCENE.instantiate())
	AudioManager.play_sfx_at(ambient_sfx_key, global_position, REVEAL_SFX_VOLUME_DB)

func _flash_hit() -> void:
	if motion == null:
		super()
		return
	var player := _closest_living_player()
	motion.hit(player.global_position.direction_to(global_position) if player != null else Vector2.ZERO)

func _die_and_free() -> void:
	if motion == null:
		super()
		return
	set_deferred("process_mode", PROCESS_MODE_DISABLED)
	await get_tree().create_timer(DEATH_FREE_DELAY, false).timeout
	queue_free()

func _on_death() -> void:
	var game: Node = get_tree().get_first_node_in_group("Game")
	if game == null:
		return
	game.request_currency_drop(global_position, currency_reward)
	if carries_ingredient_path != "":
		game.request_enemy_drop(global_position, carries_ingredient_path)

func kill() -> void:
	if multiplayer.is_server():
		_on_death()
	super()

func _closest_living_player() -> Node2D:
	var closest: Node2D = null
	var closest_distance: float = INF
	for player in get_tree().get_nodes_in_group("Players"):
		if player.is_dead:
			continue
		var distance: float = global_position.distance_squared_to(player.global_position)
		if distance < closest_distance:
			closest_distance = distance
			closest = player
	return closest
