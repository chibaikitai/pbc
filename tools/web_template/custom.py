# Web export template for disastergame (Godot 4.8-stable, single-threaded WebGL 2).
# Used by tools/web_template/build.sh, which copies it into the Godot source root as custom.py.
# The game exports with the result (export_presets.cfg custom_template/release).
# Turning a module off here removes its classes from the web build: before using a class from
# one of the modules below (RegEx, NavigationAgent3D, AudioStreamOggVorbis, GridMap...), turn
# the module back on and rebuild, or it is missing in the browser only.
platform = "web"
target = "template_release"
threads = "no"            # no SharedArrayBuffer / cross-origin isolation needed
optimize = "size"
lto = "full"              # production=yes only reads lto from the command line: build.sh passes it
production = "yes"
debug_symbols = "no"
# Not used by the game (checked against every .gd/.tscn/.tres in the project):
module_navigation_2d_enabled = "no"
module_navigation_3d_enabled = "no"
module_godot_physics_2d_enabled = "no"
module_godot_physics_3d_enabled = "no"   # 3D physics is Jolt
module_gridmap_enabled = "no"
module_tilemap_enabled = "no"
module_multiplayer_enabled = "no"
module_websocket_enabled = "no"
module_webrtc_enabled = "no"
module_enet_enabled = "no"
module_upnp_enabled = "no"
module_mbedtls_enabled = "no"
module_jsonrpc_enabled = "no"
module_webxr_enabled = "no"
module_openxr_enabled = "no"
module_mobile_vr_enabled = "no"
module_ogg_enabled = "no"
module_vorbis_enabled = "no"
module_mp3_enabled = "no"
module_theora_enabled = "no"
module_interactive_music_enabled = "no"
module_noise_enabled = "no"
module_visual_shader_enabled = "no"
module_regex_enabled = "no"
module_camera_enabled = "no"
module_zip_enabled = "no"
module_raycast_enabled = "no"            # occlusion culling / lightmap baking only
module_gltf_enabled = "no"               # .glb are imported to scenes in the editor
module_fbx_enabled = "no"
module_jpg_enabled = "no"
module_bmp_enabled = "no"
module_tga_enabled = "no"
module_hdr_enabled = "no"
module_tinyexr_enabled = "no"
module_dds_enabled = "no"
module_ktx_enabled = "no"
module_basis_universal_enabled = "no"
module_objectdb_profiler_enabled = "no"
