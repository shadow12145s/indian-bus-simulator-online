shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 road_color : source_color = vec4(0.17, 0.19, 0.22, 1.0);
uniform vec4 puddle_sky_color : source_color = vec4(0.62, 0.72, 0.84, 1.0);
uniform float base_roughness : hint_range(0.1, 1.0) = 0.84;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float uv_scale : hint_range(0.02, 2.0) = 0.14;
uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool has_albedo_tex = false;
uniform bool has_normal_tex = false;
uniform bool has_rough_tex = false;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = v_world_pos.xz * uv_scale;
	vec3 col = road_color.rgb;
	if (has_albedo_tex) {
		col = texture(albedo_tex, uv).rgb * mix(vec3(1.0), road_color.rgb * 3.1, 0.45);
	}
	float rough = base_roughness;
	if (has_rough_tex) {
		rough = clamp(texture(rough_tex, uv).r * base_roughness * 1.15, 0.18, 1.0);
	}
	if (has_normal_tex) {
		NORMAL_MAP = texture(normal_tex, uv).xyz;
		NORMAL_MAP_DEPTH = mix(0.85, 0.35, wetness);
	}

	// Puddle mask with Fresnel planar-like reflection during wet weather
	float puddle_n = vnoise(v_world_pos.xz * 0.075) * 0.65 + vnoise(v_world_pos.xz * 0.21) * 0.35;
	float puddle = smoothstep(0.54, 0.72, puddle_n) * wetness;
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.2);

	// Raindarkened asphalt + specular sky reflection in puddles
	col *= mix(1.0, 0.56, wetness * 0.8 + puddle * 0.35);
	col = mix(col, puddle_sky_color.rgb * 0.72, clamp(puddle * fresnel * 0.95, 0.0, 0.78));

	ALBEDO = col;
	ROUGHNESS = clamp(mix(rough, mix(0.28, 0.05, puddle), wetness), 0.04, 1.0);
	METALLIC = clamp(mix(0.02, 0.42 + puddle * 0.38, wetness * fresnel), 0.0, 0.78);
	SPECULAR = mix(0.45, 0.95, wetness);
}
