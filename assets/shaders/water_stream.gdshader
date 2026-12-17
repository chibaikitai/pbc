shader_type spatial;
render_mode unshaded, cull_disabled;

// Thin falling water stream: scrolling bands along the stream, slightly see-through.
uniform vec4 water_color : source_color = vec4(0.72, 0.88, 1.0, 0.6);
uniform float flow_speed = 18.0;

void fragment() {
	float bands = sin(UV.y * 45.0 - TIME * flow_speed) * 0.5 + 0.5;
	float wobble = sin(UV.x * 18.0 + TIME * 4.0) * 0.5 + 0.5;
	ALBEDO = water_color.rgb * (0.82 + 0.25 * bands);
	ALPHA = water_color.a * (0.55 + 0.45 * bands) * (0.85 + 0.15 * wobble);
}
