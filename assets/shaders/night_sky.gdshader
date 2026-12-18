// Night sky for the apartment and the town: dark gradient, a hazy city glow at the
// horizon, a few stars and the moon. The moon is drawn where the scene's first
// DirectionalLight3D (Lighting/SunLight, used as moonlight) comes from, so the moon
// and the moonlight shadows always agree. Works in the Compatibility renderer.
shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.012, 0.018, 0.045);
uniform vec3 upper_color : source_color = vec3(0.025, 0.038, 0.085);
uniform vec3 horizon_color : source_color = vec3(0.10, 0.10, 0.14);
uniform vec3 city_glow_color : source_color = vec3(0.30, 0.22, 0.17);
uniform vec3 ground_color : source_color = vec3(0.015, 0.016, 0.02);
uniform float star_density : hint_range(0.0, 0.05) = 0.012;
uniform float star_brightness : hint_range(0.0, 6.0) = 2.6;
uniform float moon_size : hint_range(0.005, 0.1) = 0.032;
uniform vec3 moon_color : source_color = vec3(1.0, 0.97, 0.88);
uniform float moon_energy : hint_range(0.0, 8.0) = 2.4;
uniform float moon_halo : hint_range(0.0, 2.0) = 0.35;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 star_field(vec3 dir) {
	// Stars live on a grid around the viewer; one star at most per cell.
	vec3 p = dir * 140.0;
	vec3 cell = floor(p);
	float h = hash13(cell);
	if (h > star_density) {
		return vec3(0.0);
	}
	vec3 centre = cell + 0.5 + (vec3(hash13(cell + 7.1), hash13(cell + 13.7), hash13(cell + 29.3)) - 0.5) * 0.6;
	float d = length(p - centre);
	float size = mix(0.12, 0.26, hash13(cell + 3.3));
	float twinkle = 0.75 + 0.25 * sin(TIME * (1.0 + 3.0 * hash13(cell + 5.9)) + h * 400.0);
	float b = smoothstep(size, 0.0, d) * twinkle;
	vec3 tint = mix(vec3(0.75, 0.82, 1.0), vec3(1.0, 0.92, 0.8), hash13(cell + 11.0));
	return tint * b;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;
	vec3 col;
	if (up >= 0.0) {
		col = mix(horizon_color, upper_color, smoothstep(0.0, 0.25, up));
		col = mix(col, zenith_color, smoothstep(0.2, 0.9, up));
		// Light pollution near the horizon.
		col += city_glow_color * pow(1.0 - clamp(up, 0.0, 1.0), 10.0) * 0.6;
		// Stars fade out into the city glow.
		col += star_field(dir) * star_brightness * smoothstep(0.08, 0.35, up);
	} else {
		col = mix(horizon_color, ground_color, smoothstep(0.0, 0.1, -up));
	}
	if (LIGHT0_ENABLED) {
		vec3 moon_dir = normalize(LIGHT0_DIRECTION);
		float c = dot(dir, moon_dir);
		float ang = acos(clamp(c, -1.0, 1.0));
		// Soft halo around the moon.
		col += moon_color * moon_halo * exp(-ang * 14.0) * 0.5;
		col += moon_color * moon_halo * exp(-ang * 60.0);
		float disk = smoothstep(moon_size, moon_size * 0.92, ang);
		if (disk > 0.0) {
			// A few darker "seas" on the moon, in the moon's own 2D frame.
			vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), moon_dir));
			vec3 upv = cross(moon_dir, right);
			vec2 uv = vec2(dot(dir, right), dot(dir, upv)) / moon_size;
			float seas = 0.0;
			seas += smoothstep(0.42, 0.0, length(uv - vec2(-0.25, 0.22)));
			seas += smoothstep(0.30, 0.0, length(uv - vec2(0.28, 0.30))) * 0.8;
			seas += smoothstep(0.35, 0.0, length(uv - vec2(0.05, -0.30))) * 0.7;
			seas += smoothstep(0.18, 0.0, length(uv - vec2(-0.45, -0.20))) * 0.6;
			float shade = 1.0 - 0.28 * clamp(seas, 0.0, 1.0);
			// Slight limb darkening.
			shade *= 1.0 - 0.18 * dot(uv, uv);
			col = mix(col, moon_color * moon_energy * shade, disk);
		}
	}
	COLOR = col;
}
