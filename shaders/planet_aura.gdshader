shader_type canvas_item;

uniform vec4 aura_color_inner : source_color = vec4(1.0, 0.88, 0.42, 1.0);
uniform vec4 aura_color_outer : source_color = vec4(0.35, 0.92, 1.0, 1.0);
uniform float pulse_speed : hint_range(0.5, 8.0) = 2.6;
uniform float intensity : hint_range(0.0, 2.5) = 1.35;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float dist = length(uv);
	float angle = atan(uv.y, uv.x);

	float pulse = 0.82 + 0.18 * sin(TIME * pulse_speed);
	float rays = 0.5 + 0.5 * sin(angle * 8.0 + TIME * 1.6);

	// Soft radial halo + crisp luminous ring
	float halo = smoothstep(0.98, 0.22, dist) * (0.65 + 0.35 * rays);
	float ring = smoothstep(0.09, 0.0, abs(dist - (0.62 * pulse + 0.08))) * 1.15;

	vec3 col = mix(aura_color_outer.rgb, aura_color_inner.rgb, smoothstep(0.85, 0.25, dist));
	float alpha = clamp((halo * 0.65 + ring) * intensity * pulse, 0.0, 1.0);
	alpha *= smoothstep(1.0, 0.86, dist);

	COLOR = vec4(col, alpha);
}
