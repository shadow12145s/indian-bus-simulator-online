shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 paint_color : source_color = vec4(0.84, 0.15, 0.12, 1.0);
uniform float metallic_val : hint_range(0.0, 1.0) = 0.35;
uniform float roughness_val : hint_range(0.05, 0.8) = 0.24;
uniform float clearcoat_strength : hint_range(0.0, 1.0) = 0.85;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(0.92, 0.96, 1.0, 1.0);
uniform sampler2D detail_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform bool has_detail_normal = false;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.0);

	// Subtle metallic flake shimmer + Fresnel sky rim reflection
	float flake = fract(sin(dot(floor(v_local_pos.xy * 180.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = paint_color.rgb * (0.94 + flake * 0.08 * metallic_val);
	col = mix(col, rim_color.rgb * (0.85 + 0.15 * wetness), fresnel * (0.28 + 0.24 * wetness));

	if (has_detail_normal) {
		NORMAL_MAP = texture(detail_normal, v_local_pos.xy * 0.5).xyz;
		NORMAL_MAP_DEPTH = 0.25 + wetness * 0.25;
	}

	ALBEDO = col;
	METALLIC = clamp(metallic_val + fresnel * 0.18, 0.0, 0.92);
	ROUGHNESS = clamp(mix(roughness_val, 0.09, wetness), 0.05, 0.7);
	CLEARCOAT = clearcoat_strength;
	CLEARCOAT_ROUGHNESS = mix(0.14, 0.04, wetness);
	SPECULAR = 0.72;
}
