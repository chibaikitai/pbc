// Fake pool of light on the ground under a street lamp or in front of a glowing
// machine: an additive, unshaded quad with a soft round falloff. Used instead of real
// OmniLights so the town at night stays inside WebGL's per-mesh light limit.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 pool_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float strength : hint_range(0.0, 2.0) = 0.35;
uniform float softness : hint_range(0.5, 4.0) = 1.6;

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float a = pow(clamp(1.0 - r, 0.0, 1.0), softness);
	ALBEDO = pool_color * a * strength;
}
