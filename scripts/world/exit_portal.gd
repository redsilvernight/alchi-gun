extends Node2D
## Portail de fin d'etage : apparait a la mort du boss. Chaque joueur confirme avec "interact" ;
## le serveur fait partir le groupe quand tous les joueurs vivants sont prets a cote du portail.

signal departed

const LIGHT_COLOR: Color = Color(0.35, 0.85, 0.8)
const LIGHT_OFFSET: Vector2 = Vector2(0, -52)
const LIGHT_SCALE: float = 0.65
const LEAVE_RADIUS: float = 170.0

@onready var _interactable: Interactable = $Interactable
@onready var _status: Label = $Overlay/Status

var ready_count: int = 0
var living_count: int = 0
var _ready_ids: Dictionary = {}
var _departed: bool = false


func _ready() -> void:
	add_to_group("ExitPortals")
	var glow: WallLight = WallLight.new()
	glow.set_color(LIGHT_COLOR)
	glow.scale = Vector2.ONE * LIGHT_SCALE
	glow.position = LIGHT_OFFSET
	add_child(glow)
	_interactable.interacted.connect(_on_interacted)
	_status.visible = false


# E sert aussi dans l'inventaire et les ateliers : il ne doit pas faire partir en laissant le butin.
func _on_interacted(player: Node2D) -> void:
	if not player._is_ui_open():
		request_toggle_ready.rpc_id(1)


func _physics_process(_delta: float) -> void:
	if not multiplayer.is_server() or _departed:
		return
	var living: Dictionary = {}
	for player in get_tree().get_nodes_in_group("Players"):
		if not player.is_dead and not player.is_queued_for_deletion():
			living[int(player.name)] = player
	for id in _ready_ids.keys():
		if not living.has(id) or not _is_close(living[id]):
			_ready_ids.erase(id)
	if _ready_ids.size() != ready_count or living.size() != living_count:
		_rpc_set_state.rpc(_ready_ids.size(), living.size())
	if not living.is_empty() and _ready_ids.size() == living.size():
		_departed = true
		departed.emit()


@rpc("any_peer", "call_local", "reliable")
func request_toggle_ready() -> void:
	if not multiplayer.is_server() or _departed:
		return
	var id: int = multiplayer.get_remote_sender_id()
	if id == 0:
		id = multiplayer.get_unique_id()
	if _ready_ids.erase(id):
		return
	for player in get_tree().get_nodes_in_group("Players"):
		if int(player.name) == id and not player.is_dead and _is_close(player):
			_ready_ids[id] = true


func _is_close(player: Node2D) -> bool:
	return player.global_position.distance_to(global_position) <= LEAVE_RADIUS


@rpc("authority", "call_local", "reliable")
func _rpc_set_state(p_ready: int, p_living: int) -> void:
	ready_count = p_ready
	living_count = p_living
	# En solo le depart est immediat : le compteur n'aurait rien a dire.
	_status.visible = living_count > 1
	_status.text = "Portail ouvert : %d/%d joueurs prêts" % [ready_count, living_count]
	_interactable.prompt_label.text = _interactable.prompt_text if living_count <= 1 else "E : prêt à partir / annuler"
