class_name LanDiscovery
extends Node

const PORT := 31001
const QUERY_PREFIX := "ALCHI?"
const REPLY_PREFIX := "ALCHI!"
const FIND_TIMEOUT_SEC := 2.0

var session_code: String = ""
var _listener := PacketPeerUDP.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func start_answering(code: String) -> void:
	stop_answering()
	if _listener.bind(PORT) != OK:
		printerr("[LanDiscovery] Port UDP %d indisponible, découverte LAN désactivée." % PORT)
		return
	session_code = code.to_upper()
	set_process(true)


func stop_answering() -> void:
	set_process(false)
	_listener.close()
	session_code = ""


func _process(_delta: float) -> void:
	while _listener.get_available_packet_count() > 0:
		var message := _listener.get_packet().get_string_from_utf8()
		if message != QUERY_PREFIX + session_code:
			continue
		_listener.set_dest_address(_listener.get_packet_ip(), _listener.get_packet_port())
		_listener.put_packet((REPLY_PREFIX + session_code).to_utf8_buffer())


func _exit_tree() -> void:
	stop_answering()


static func find_host(tree: SceneTree, code: String) -> String:
	code = code.to_upper()
	var socket := PacketPeerUDP.new()
	socket.set_broadcast_enabled(true)
	var query := (QUERY_PREFIX + code).to_utf8_buffer()
	for address in ["255.255.255.255", "127.0.0.1"]:
		socket.set_dest_address(address, PORT)
		socket.put_packet(query)
	var elapsed := 0.0
	var found := ""
	while elapsed < FIND_TIMEOUT_SEC and found == "":
		await tree.create_timer(0.1).timeout
		elapsed += 0.1
		while socket.get_available_packet_count() > 0:
			var reply := socket.get_packet().get_string_from_utf8()
			if reply == REPLY_PREFIX + code:
				found = socket.get_packet_ip()
				break
	socket.close()
	return found
