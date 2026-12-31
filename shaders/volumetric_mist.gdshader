shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec4 tint : source_color = vec4(0.86, 0.90, 0.96, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.14;
uniform float drift_speed : hint_range(0.0, 1.0) = 0.06;
uniform float vertical_fade : hint_range(0.2, 4.0) = 1.4;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		vec2 i2 = floor(p);
		vec2 f = fract(p);
		f = f * f * (3.0 - 2.0 * f);
		float n = mix(mix(hash21(i2), hash21(i2 + vec2(1.0, 0.0)), f.x),
		              mix(hash21(i2 + vec2(0.0, 1.0)), hash21(i2 + vec2(1.0, 1.0)), f.x), f.y);
		v += n * a;
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float edge_x = smoothstep(0.0, 0.25, uv.x) * smoothstep(1.0, 0.75, uv.x);
	float edge_y = pow(sin(uv.y * 3.14159265), vertical_fade);
	float n = fbm(vec2(uv.x * 3.5 + TIME * drift_speed, uv.y * 2.0 - TIME * drift_speed * 0.4));
	float alpha = edge_x * edge_y * smoothstep(0.22, 0.85, n) * density;
	ALBEDO = tint.rgb * alpha;
	ALPHA = alpha;
}
