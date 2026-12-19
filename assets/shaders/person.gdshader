// The low-poly people (assets/models/people/*.glb): flat vertex colours, wrapped
// (half-Lambert) diffuse for the real lights, plus a soft built-in key light from above
// the viewer (EMISSION, scaled by self_light). The built-in light keeps a person readable
// and shaded where real lights do not reach dynamic objects: the apartment is lightmapped,
// so the mirror avatar in the washroom gets almost only the blue ambient, and pedestrians
// at night only the moonlight.
// The glbs store COLOR_0 as sRGB values (see docs/models/make_people.py).
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform float self_light : hint_range(0.0, 2.0) = 0.35;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + vec3(0.055)) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec3 albedo = srgb_to_linear(COLOR.rgb);
	ALBEDO = albedo;
	ROUGHNESS = 0.9;
	// View space: +Y up, +Z towards the camera. Key light from above-front-right.
	vec3 key_dir = normalize(vec3(0.35, 0.75, 0.6));
	float key = max(dot(NORMAL, key_dir), 0.0);
	EMISSION = albedo * self_light * (0.35 + 0.9 * key);
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * wrap * ATTENUATION * LIGHT_COLOR / PI;
}
