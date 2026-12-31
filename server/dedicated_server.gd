extends Node
## Indian Bus Simulator Online — dedicated headless server entrypoint.
##
## Runs the authoritative ENet server that lives inside the NetworkManager
## autoload. It hosts any number of public/private rooms (up to 20 drivers each)
## and never renders a world; every client simulates its own bus and the server
## validates movement, pickups, chat and route payouts.
##
## Usage:
##   godot --headless --path <project> res://server/dedicated_server.tscn -- --port=7777
## Optional test helpers:
##   --exit-after=<seconds>   quit automatically after N seconds
##   --max-rooms=<n>          stop accepting new rooms after N rooms (informational)

const DEFAULT_PORT := 7777

var _port := DEFAULT_PORT
var _exit_after := 0.0
var _elapsed := 0.0
var _started := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			_port = int(arg.trim_prefix("--port="))
		elif arg.begins_with("--exit-after="):
			_exit_after = float(arg.trim_prefix("--exit-after="))
	if _port <= 0 or _port > 65535:
		_port = DEFAULT_PORT
	_started = NetworkManager.start_server(_port)
	if not _started:
		printerr("IBS_DEDICATED_SERVER_FAILED port=%d" % _port)
		get_tree().quit(1)
		return
	print("IBS_DEDICATED_SERVER_READY port=%d godot=%s" % [_port, Engine.get_version_info().get("string", "?")])
	print("Indian Bus Simulator Online dedicated server — ENet, max %d players per room, %d rooms cap." % [GameData.MAX_PLAYERS, NetworkManager.MAX_ROOMS])

func _process(delta: float) -> void:
	if not _started:
		return
	_elapsed += delta
	if _exit_after > 0.0 and _elapsed >= _exit_after:
		print("IBS_DEDICATED_SERVER_SHUTDOWN rooms=%d" % NetworkManager.room_count())
		NetworkManager.stop_server()
		get_tree().quit(0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		NetworkManager.stop_server()
