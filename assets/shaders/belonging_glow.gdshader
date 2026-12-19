// Mission 2 "take this with you" glow (MissionGlow, scripts/props/mission_glow.gd): drawn as a
// material_overlay over the belonging's own meshes, added on top of their colour. It pulses
// slowly and is brighter at the edges (fresnel rim), so the item stands out in a dark room.
// No real light and no post-process glow: it works the same in gl_compatibility (WebGL 2.0).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec3 glow_color : source_color = vec3(1.0, 0.86, 0.45);
uniform float base_strength : hint_range(0.0, 2.0) = 0.45;
uniform float rim_strength : hint_range(0.0, 4.0) = 1.4;
uniform float pulse_speed : hint_range(0.0, 10.0) = 3.0;

void fragment() {
	float pulse = 0.65 + 0.35 * sin(TIME * pulse_speed);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = glow_color * (base_strength + rim_strength * rim) * pulse;
}
