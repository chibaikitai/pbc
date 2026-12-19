// Car head lights, tail lights and indicators (scenes/props/moving_car.tscn): the lamp
// colour comes from the mesh's vertex colour, drawn unshaded and brighter than 1 so the
// environment glow makes it shine. Used instead of real lights (WebGL light budget).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform float energy : hint_range(0.0, 8.0) = 3.0;

void fragment() {
	ALBEDO = COLOR.rgb * energy;
}
