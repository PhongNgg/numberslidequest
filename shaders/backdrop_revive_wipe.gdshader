shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.5) = 0.0;
uniform vec2 origin = vec2(0.5, 0.38);
uniform float edge_softness : hint_range(0.02, 0.35) = 0.14;
uniform float glow_width : hint_range(0.02, 0.30) = 0.11;
uniform vec4 glow_color : source_color = vec4(0.84, 1.0, 0.72, 1.0);
uniform float aspect_ratio = 0.5625;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 delta = UV - origin;
	delta.x *= aspect_ratio;
	float dist = length(delta);
	float angle = atan(delta.y, delta.x);
	float wave = sin(angle * 7.0 + progress * 4.5) * 0.018 + cos(angle * 4.0 - progress * 3.0) * 0.010;
	float radius = progress * 0.86 + wave;

	float mask = 1.0 - smoothstep(radius - edge_softness, radius + edge_softness, dist);
	float ring = smoothstep(radius - glow_width, radius, dist) * (1.0 - smoothstep(radius, radius + glow_width, dist));
	float active_ring = ring * smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.92, 1.08, progress));

	vec3 final_rgb = mix(tex.rgb, glow_color.rgb * 1.25, clamp(active_ring * 0.85, 0.0, 0.85));
	float final_alpha = clamp(mask + active_ring * 0.55, 0.0, 1.0) * tex.a;
	COLOR = vec4(final_rgb, final_alpha);
}
