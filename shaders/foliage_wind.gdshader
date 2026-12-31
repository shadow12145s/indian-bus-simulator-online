shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.22, 0.48, 0.24, 1.0);
uniform float wind_strength : hint_range(0.0, 0.5) = 0.09;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.15;
uniform float roughness_val : hint_range(0.4, 1.0) = 0.88;
uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform bool has_albedo_tex = false;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float hmask = clamp((VERTEX.y + 1.0) * 0.25, 0.0, 1.0);
	float gust = sin(TIME * wind_speed + wp.x * 0.18 + wp.z * 0.14) * 0.7
	           + sin(TIME * wind_speed * 2.1 + wp.z * 0.35) * 0.3;
	VERTEX.x += gust * wind_strength * hmask;
	VERTEX.z += gust * wind_strength * 0.5 * hmask;
}

void fragment() {
	vec3 col = tint.rgb;
	if (has_albedo_tex) {
		col = mix(tint.rgb, texture(albedo_tex, UV * 2.0).rgb * tint.rgb * 2.1, 0.55);
	}
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
}
