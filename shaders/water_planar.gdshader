shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.11, 0.42, 0.54, 0.88);
uniform vec4 deep_color : source_color = vec4(0.04, 0.16, 0.28, 0.96);
uniform vec4 sky_tint : source_color = vec4(0.68, 0.82, 0.96, 1.0);
uniform vec4 foam_color : source_color = vec4(0.86, 0.95, 0.98, 1.0);
uniform float wave_speed : hint_range(0.0, 4.0) = 0.75;
uniform float wave_strength : hint_range(0.0, 0.5) = 0.08;
uniform float reflection_strength : hint_range(0.0, 1.5) = 0.82;
uniform float roughness_val : hint_range(0.02, 0.6) = 0.08;
uniform float rain_ripples : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform bool has_normal_tex = false;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float wave_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float t = TIME * wave_speed;
	float h = sin(wp.x * 0.22 + t * 1.6) * cos(wp.z * 0.31 - t * 1.1) * wave_strength;
	h += sin(wp.x * 0.61 - t * 2.2 + wp.z * 0.45) * wave_strength * 0.35;
	VERTEX.y += h;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv1 = v_world_pos.xz * 0.045 + vec2(TIME * 0.032 * wave_speed, TIME * 0.011 * wave_speed);
	vec2 uv2 = v_world_pos.xz * 0.095 - vec2(TIME * 0.024 * wave_speed, -TIME * 0.028 * wave_speed);
	float n1 = wave_noise(uv1 * 6.0);
	float n2 = wave_noise(uv2 * 6.0);
	float combined = n1 * 0.55 + n2 * 0.45;

	// Subtle rain-impact concentric ripples when raining
	float ripple = 0.0;
	if (rain_ripples > 0.01) {
		vec2 cell = floor(v_world_pos.xz * 1.3);
		vec2 f = fract(v_world_pos.xz * 1.3) - 0.5;
		float phase = fract(TIME * 1.7 + hash21(cell) * 7.3);
		float dist = length(f);
		float ring = smoothstep(0.06, 0.0, abs(dist - phase * 0.48)) * (1.0 - phase);
		ripple = ring * rain_ripples;
	}

	// Fresnel planar-style sky reflection blend
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.6);
	vec3 base = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.2, 0.85, combined));
	vec3 refl = sky_tint.rgb * (0.65 + 0.35 * sin(uv1.x * 12.0 + uv2.y * 8.0));
	vec3 col = mix(base, refl, clamp(fresnel * reflection_strength + 0.08, 0.0, 0.92));

	// Edge bank foam & crest highlights
	float crest = smoothstep(0.76, 0.95, combined) * 0.38 + ripple * 0.45;
	col = mix(col, foam_color.rgb, clamp(crest, 0.0, 0.65));

	if (has_normal_tex) {
		vec3 nm1 = texture(normal_tex, uv1 * 1.8).xyz;
		vec3 nm2 = texture(normal_tex, uv2 * 1.4).xyz;
		NORMAL_MAP = mix(nm1, nm2, 0.5);
		NORMAL_MAP_DEPTH = 0.55 + rain_ripples * 0.45;
	}

	ALBEDO = col;
	ROUGHNESS = clamp(roughness_val + (1.0 - fresnel) * 0.06 - ripple * 0.04, 0.03, 0.45);
	METALLIC = clamp(0.18 + fresnel * 0.55, 0.0, 0.78);
	SPECULAR = 0.85;
	ALPHA = mix(shallow_color.a, 0.98, fresnel * 0.6);
}
