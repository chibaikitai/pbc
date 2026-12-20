shader_type canvas_item;
// Bloody red screen border for the leg injury. Transparent centre, ragged edge.
// No texture reads, no loops: a few sin terms on the angle make the edge irregular.

uniform float intensity : hint_range(0.0, 1.0) = 0.4;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec4 blood_color : source_color = vec4(0.62, 0.02, 0.02, 1.0);
uniform vec4 dark_color : source_color = vec4(0.16, 0.0, 0.01, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Square-ish distance: border follows the screen edges, corners are strongest.
	float edge = pow(pow(abs(p.x), 3.0) + pow(abs(p.y), 3.0), 1.0 / 3.0);
	float ang = atan(p.y, p.x);
	float ragged = sin(ang * 7.0 + 1.3) * 0.045 + sin(ang * 13.0 + 4.1) * 0.03 + sin(ang * 29.0) * 0.015;
	float e = edge + ragged;
	float amount = intensity * (1.0 + 0.25 * pulse);
	float inner = mix(0.95, 0.5, clamp(amount, 0.0, 1.0));
	float a = smoothstep(inner, 1.12, e);
	// Thicker, darker "blood" near the very edge.
	vec3 col = mix(blood_color.rgb, dark_color.rgb, smoothstep(0.85, 1.25, e));
	float alpha = clamp(a * (0.35 + 0.65 * amount) * 1.3, 0.0, 0.92);
	COLOR = vec4(col, alpha);
}
