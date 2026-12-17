// Frosted (blurred) glass: blurs whatever is behind it and adds a milky white veil.
shader_type spatial;
render_mode cull_back;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.92, 0.95, 0.97, 1.0);
uniform float milkiness : hint_range(0.0, 1.0) = 0.7;   // how much of the white veil (higher = less see-through)
uniform float blur_lod : hint_range(0.0, 8.0) = 5.0;      // blur strength (mip level)
uniform float blur_radius : hint_range(0.0, 0.1) = 0.03; // spread of the taps in screen UV

void fragment() {
	vec3 bg = vec3(0.0);
	float total = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			vec2 uv = SCREEN_UV + vec2(float(x), float(y)) * blur_radius * 0.5;
			bg += textureLod(screen_tex, uv, blur_lod).rgb;
			total += 1.0;
		}
	}
	bg /= total;
	ALBEDO = tint.rgb * milkiness;            // lit veil (follows room lighting)
	EMISSION = bg * (1.0 - milkiness);        // blurred background showing through
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
