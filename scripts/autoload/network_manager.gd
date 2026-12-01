extends Node

signal connection_state_changed(status_text: String)

const DEFAULT_PORT := 7000
const MAX_PLAYERS := 4
const COOP_AVATAR_SCRIPT := preload("res://scripts/actors/coop_avatar.gd")

var is_connected_session: bool = false
var status_message: String = "Offline"
var avatars_root: Node2D
var _smoke_quit_seconds: float = -1.0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

	var args: PackedStringArray = OS.get_cmdline_user_args()
	var port: int = DEFAULT_PORT
	if "--port" in args:
		var p_idx: int = args.find("--port")
		if p_idx + 1 < args.size():
			port = clampi(int(args[p_idx + 1]), 1024, 65535)
	if "--smoke-quit-after" in args:
		var q_idx: int = args.find("--smoke-quit-after")
		if q_idx + 1 < args.size():
			_smoke_quit_seconds = maxf(0.5, float(args[q_idx + 1]))

	if "--host" in args:
		host(port)
	elif "--join" in args:
		var idx: int = args.find("--join")
		var addr: String = args[idx + 1] if idx + 1 < args.size() else "127.0.0.1"
		join(addr, port)

	if _smoke_quit_seconds > 0.0:
		get_tree().create_timer(_smoke_quit_seconds, true, false, true).timeout.connect(func() -> void:
			get_tree().quit(0)
		)


func host(port: int = DEFAULT_PORT) -> bool:
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		status_message = "Host failed: %s" % error_string(err)
		push_error(status_message)
		connection_state_changed.emit(status_message)
		return false
	multiplayer.multiplayer_peer = peer
	is_connected_session = true
	status_message = "Hosting on port %d" % port
	print("hosting_started port=", port)
	connection_state_changed.emit(status_message)
	return true


func join(address: String = "127.0.0.1", port: int = DEFAULT_PORT) -> bool:
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(address, port)
	if err != OK:
		status_message = "Join failed: %s" % error_string(err)
		push_error(status_message)
		connection_state_changed.emit(status_message)
		return false
	multiplayer.multiplayer_peer = peer
	is_connected_session = true
	status_message = "Connecting to %s:%d..." % [address, port]
	connection_state_changed.emit(status_message)
	return true


func leave() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_connected_session = false
	status_message = "Offline"
	if avatars_root and is_instance_valid(avatars_root):
		for ch in avatars_root.get_children():
			ch.queue_free()
	connection_state_changed.emit(status_message)


func _ensure_avatars_root() -> Node2D:
	if avatars_root != null and is_instance_valid(avatars_root):
		return avatars_root
	var scene := get_tree().current_scene
	if scene == null:
		return null
	avatars_root = scene.get_node_or_null("CoopAvatars") as Node2D
	if avatars_root == null:
		avatars_root = Node2D.new()
		avatars_root.name = "CoopAvatars"
		scene.add_child(avatars_root)
	return avatars_root


func _spawn_avatar(id: int) -> void:
	var parent_root: Node2D = _ensure_avatars_root()
	if parent_root == null:
		return
	var node_name: String = str(id)
	if parent_root.get_node_or_null(node_name) != null:
		return
	var avatar := CharacterBody2D.new()
	avatar.name = node_name
	avatar.set_script(COOP_AVATAR_SCRIPT)
	avatar.position = Vector2(220.0 + float((id % 4) * 40), 540.0)
	parent_root.add_child(avatar)


func _on_peer_connected(id: int) -> void:
	print("peer_connected ", id)
	status_message = "Connected peer %d" % id
	_spawn_avatar(id)
	connection_state_changed.emit(status_message)


func _on_peer_disconnected(id: int) -> void:
	print("peer_disconnected ", id)
	if avatars_root and is_instance_valid(avatars_root):
		var av: Node = avatars_root.get_node_or_null(str(id))
		if av:
			av.queue_free()
	connection_state_changed.emit("Peer %d left" % id)


func _on_connected_to_server() -> void:
	print("connected_to_server")
	status_message = "Connected to host (ID %d)" % multiplayer.get_unique_id()
	_spawn_avatar(1)
	connection_state_changed.emit(status_message)


func _on_connection_failed() -> void:
	print("connection_failed")
	is_connected_session = false
	status_message = "Connection failed"
	connection_state_changed.emit(status_message)


func _on_server_disconnected() -> void:
	print("server_disconnected")
	leave()


func send_avatar_state(pos: Vector2) -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	if multiplayer.is_server():
		_broadcast_avatar_pos.rpc(1, pos)
	else:
		_submit_avatar_pos.rpc_id(1, pos)


@rpc("any_peer", "call_local", "unreliable_ordered")
func _submit_avatar_pos(pos: Vector2) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender <= 0:
		sender = 1
	_broadcast_avatar_pos.rpc(sender, pos)


@rpc("any_peer", "call_local", "unreliable_ordered")
func _broadcast_avatar_pos(peer_id: int, pos: Vector2) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if sender != 0 and sender != 1:
		return
	if avatars_root == null or not is_instance_valid(avatars_root):
		return
	var av: Node = avatars_root.get_node_or_null(str(peer_id))
	if av and av.get_multiplayer_authority() != multiplayer.get_unique_id():
		av.set("target_pos", pos)
