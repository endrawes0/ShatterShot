shader_type canvas_item;

void fragment() {
	vec2 edge = min(UV, 1.0 - UV) * vec2(64.0, 24.0);
	float bevel = min(edge.x, edge.y);
	float corner = edge.x + edge.y;
	float rim = 1.0 - smoothstep(0.8, 1.6, bevel);
	float glint = smoothstep(0.42, 0.44, UV.x + UV.y * 0.25)
		* (1.0 - smoothstep(0.47, 0.49, UV.x + UV.y * 0.25));
	float light = 0.27 + 0.25 * UV.y + 0.20 * (1.0 - smoothstep(1.5, 4.0, bevel));
	light += 0.18 * (1.0 - step(0.32, UV.y)) + 0.13 * glint;
	COLOR.rgb = COLOR.rgb * (light + rim * 0.52) + 0.06 * rim;
	COLOR.a *= smoothstep(2.0, 3.0, corner);
}
