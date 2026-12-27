shader_type canvas_item;
render_mode unshaded;

uniform vec2 half_size = vec2(60.0, 10.0);
uniform float motion = 0.0;
uniform vec2 impact = vec2(0.0);
varying vec2 pixel;

void vertex() {
	// Leave the control and physics bounds intact. Only the light spills outside.
	VERTEX += (UV * 2.0 - 1.0) * vec2(36.0, 8.0);
	pixel = VERTEX - half_size;
}

float coverage(float edge) {
	return smoothstep(-0.55, 0.55, edge);
}

void fragment() {
	vec2 p = pixel;
	float x = abs(p.x);
	float u = x / half_size.x;
	float y = p.y;
	float height = half_size.y * sqrt(max(0.0, 1.0 - u * u));
	float edge = min(height - abs(y), half_size.x - x);
	float top = height + y;
	float body = coverage(edge);

	// Brushed steel end caps with a bright, curved glass contact surface.
	vec3 metal = mix(vec3(0.05, 0.20, 0.29), vec3(0.55, 0.93, 0.96), clamp(0.57 - y * 0.14, 0.0, 1.0));
	metal *= 0.66 + 0.34 * coverage(edge - 1.5);
	float seam = x - 0.70 * half_size.x - y * 0.64;
	vec3 shell = mix(vec3(0.04, 0.32, 0.46), vec3(0.11, 0.79, 0.82), clamp(0.4 - y * 0.09, 0.0, 1.0));
	shell += vec3(0.16, 0.22, 0.23) * coverage(1.6 - abs(top - 2.5));
	shell = mix(shell, metal, coverage(seam));
	shell = mix(shell, vec3(0.02, 0.13, 0.21), coverage(1.1 - abs(seam)));
	shell = mix(shell, vec3(1.0, 0.60, 0.19), coverage(1.2 - abs(seam - 4.0)));

	// Recessed socket and cut facets follow the paddle as it widens.
	float socket = min(5.0 - abs(y), half_size.x * 0.58 - x - abs(y) * 0.85);
	shell = mix(shell, vec3(0.24, 0.70, 0.76), coverage(socket + 1.0));
	shell = mix(shell, vec3(0.015, 0.078, 0.13), coverage(socket));
	float vent = abs(x - 0.57 * half_size.x + abs(y) * 0.85 + 4.0);
	shell += vec3(0.2, 0.64, 0.68) * coverage(0.9 - vent) * coverage(3.4 - abs(y));
	shell = mix(shell, vec3(0.30, 0.90, 0.96), coverage(1.1 - edge));
	shell = mix(shell, vec3(0.88, 1.0, 1.0), coverage(1.5 - top));

	// A return briefly lights just the section that the ball touched.
	float hit = impact.y * exp(-abs(p.x - impact.x) * 0.067) * exp(-abs(top) * 0.15);
	shell += vec3(1.0, 0.87, 0.57) * hit * 1.65;
	float halo = 0.28 * exp(min(edge, 0.0) * 0.53);
	float behind = -sign(motion) * p.x - half_size.x;
	float wake = max(0.0, abs(motion) - max(behind, 0.0) / 34.0) * step(-3.0, behind);
	float streak = exp(-abs(y) * 0.95) + 0.36 * exp(-abs(y + 3.0) * 1.4);
	vec3 light = mix(vec3(0.04, 0.84, 0.98), vec3(1.0, 0.94, 0.65), hit);
	float alpha = clamp(halo + hit * 0.9 + wake * streak, 0.0, 1.0);
	alpha *= 1.0 - smoothstep(half_size.y + 3.0, half_size.y + 8.0, abs(y));
	COLOR = vec4(mix(light, shell, body), mix(alpha, 1.0, body));
}
