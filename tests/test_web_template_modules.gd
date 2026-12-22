extends "res://tests/unit_test_base.gd"
## The web build uses our own engine template (tools/web_template/), built WITHOUT the modules
## turned off in tools/web_template/custom.py. Their classes still exist in the editor and in
## these tests, but NOT in the browser, so using one breaks only the web build.
## This test fails if the game uses a class (or a file type) from a module that custom.py turns
## off. To fix a failure: set that module to "yes" in custom.py, rebuild the template with
## tools/web_template/build.sh, commit the new web_nothreads_release.zip with the change, and say
## so in the PR (see "Custom web export template" in AGENTS.md).

const CUSTOM_PY: String = "res://tools/web_template/custom.py"
## Folders that never run in the browser (or are not ours).
const SKIP_DIRS: PackedStringArray = ["tests", "addons", "docs", "tools", "build"]

## module name in custom.py -> class names (and "@rpc") that need it.
const MODULE_CLASSES: Dictionary = {
	"navigation_2d": ["NavigationAgent2D", "NavigationRegion2D", "NavigationObstacle2D", "NavigationLink2D", "NavigationPolygon", "NavigationServer2D"],
	"navigation_3d": ["NavigationAgent3D", "NavigationRegion3D", "NavigationObstacle3D", "NavigationLink3D", "NavigationMesh", "NavigationServer3D"],
	"godot_physics_2d": ["RigidBody2D", "CharacterBody2D", "StaticBody2D", "AnimatableBody2D", "Area2D", "CollisionShape2D", "CollisionPolygon2D", "RayCast2D", "ShapeCast2D"],
	"gridmap": ["GridMap", "MeshLibrary"],
	"tilemap": ["TileMap", "TileMapLayer", "TileSet"],
	"multiplayer": ["MultiplayerSpawner", "MultiplayerSynchronizer", "SceneMultiplayer", "SceneReplicationConfig", "@rpc"],
	"websocket": ["WebSocketPeer", "WebSocketMultiplayerPeer"],
	"webrtc": ["WebRTCPeerConnection", "WebRTCDataChannel", "WebRTCMultiplayerPeer"],
	"enet": ["ENetMultiplayerPeer", "ENetConnection", "ENetPacketPeer"],
	"upnp": ["UPNP", "UPNPDevice"],
	"mbedtls": ["Crypto", "CryptoKey", "X509Certificate", "TLSOptions", "HMACContext", "AESContext"],
	"jsonrpc": ["JSONRPC"],
	"webxr": ["WebXRInterface"],
	"openxr": ["OpenXRInterface", "OpenXRAction", "OpenXRActionMap"],
	"mobile_vr": ["MobileVRInterface"],
	"vorbis": ["AudioStreamOggVorbis"],
	"mp3": ["AudioStreamMP3"],
	"theora": ["VideoStreamTheora"],
	"interactive_music": ["AudioStreamInteractive", "AudioStreamPlaylist", "AudioStreamSynchronized"],
	"noise": ["FastNoiseLite", "NoiseTexture2D", "NoiseTexture3D"],
	"visual_shader": ["VisualShader"],
	"regex": ["RegEx", "RegExMatch"],
	"zip": ["ZIPPacker", "ZIPReader"],
	"raycast": ["OccluderInstance3D", "Occluder3D"],
	"gltf": ["GLTFDocument", "GLTFState"],
	"fbx": ["FBXDocument"],
	"jpg": ["load_jpg_from_buffer"],
	"bmp": ["load_bmp_from_buffer"],
	"tga": ["load_tga_from_buffer"],
	"ktx": ["load_ktx_from_buffer"],
}
## module name -> file extensions in the project that need it at runtime.
const MODULE_FILES: Dictionary = {
	"vorbis": ["ogg"],
	"mp3": ["mp3"],
	"theora": ["ogv"],
}


func _disabled_modules() -> PackedStringArray:
	var out: PackedStringArray = []
	var text: String = FileAccess.get_file_as_string(CUSTOM_PY)
	for line: String in text.split("\n"):
		var l: String = line.strip_edges()
		if l.begins_with("module_") and l.contains("_enabled") and l.contains("\"no\""):
			out.append(l.trim_prefix("module_").get_slice("_enabled", 0))
	return out


func _project_files(dir: String, out: Array[String]) -> void:
	var d: DirAccess = DirAccess.open(dir)
	if d == null:
		return
	for sub: String in d.get_directories():
		if sub.begins_with(".") or (dir == "res://" and SKIP_DIRS.has(sub)):
			continue
		_project_files(dir.path_join(sub), out)
	for f: String in d.get_files():
		out.append(dir.path_join(f))


## True if `word` appears in `text` as a whole identifier (not part of a longer name).
static func has_word(text: String, word: String) -> bool:
	var from: int = 0
	while true:
		var i: int = text.find(word, from)
		if i < 0:
			return false
		var before_ok: bool = i == 0 or not _is_ident(text.unicode_at(i - 1))
		var end: int = i + word.length()
		var after_ok: bool = end >= text.length() or not _is_ident(text.unicode_at(end))
		if before_ok and after_ok:
			return true
		from = end
	return false


static func _is_ident(c: int) -> bool:
	return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95


func test_custom_py_is_found_and_disables_modules() -> void:
	check(FileAccess.file_exists(CUSTOM_PY), "tools/web_template/custom.py exists")
	check(_disabled_modules().size() > 10, "custom.py turns modules off")


func test_game_uses_no_class_from_a_disabled_module() -> void:
	var disabled: PackedStringArray = _disabled_modules()
	var files: Array[String] = []
	_project_files("res://", files)
	var problems: PackedStringArray = []
	for path: String in files:
		var ext: String = path.get_extension()
		for module: String in MODULE_FILES:
			if disabled.has(module) and (MODULE_FILES[module] as Array).has(ext):
				problems.append("%s needs module '%s'" % [path, module])
		if not ext in ["gd", "tscn", "tres"]:
			continue
		var text: String = FileAccess.get_file_as_string(path)
		for module: String in MODULE_CLASSES:
			if not disabled.has(module):
				continue
			for cls: String in MODULE_CLASSES[module]:
				var found: bool = text.contains(cls) if cls.begins_with("@") else has_word(text, cls)
				if found:
					problems.append("%s uses %s (module '%s')" % [path, cls, module])
	check(problems.is_empty(), "missing in the web build (turn the module on in tools/web_template/custom.py, rebuild with tools/web_template/build.sh, commit the zip): " + ", ".join(problems))


func test_word_match_ignores_longer_names() -> void:
	check(has_word("var r := RegEx.new()", "RegEx"), "RegEx found")
	check(not has_word("var m: RegExMatch", "RegEx"), "RegExMatch is not RegEx")
	check(not has_word("MyGridMapHelper", "GridMap"), "part of a longer name")
