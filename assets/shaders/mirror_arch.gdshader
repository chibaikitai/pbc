shader_type spatial;
render_mode unshaded;

// Reflection for a mirror mesh without UVs (the arched glass of the full-length mirror):
// the picture is laid over the mesh's front face by its model-space position.
uniform sampler2D reflection_tex : source_color;
uniform vec2 glass_min = vec2(-0.181, 0.01);
uniform vec2 glass_size = vec2(0.362, 1.54);

varying vec2 glass_pos;

void vertex() {
	glass_pos = VERTEX.xy;
}

void fragment() {
	vec2 t = (glass_pos - glass_min) / glass_size;
	ALBEDO = texture(reflection_tex, vec2(1.0 - t.x, 1.0 - t.y)).rgb;
}
