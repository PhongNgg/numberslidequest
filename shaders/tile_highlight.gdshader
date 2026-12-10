shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float use_texture : hint_range(0.0, 1.0) = 0.0;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.25;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.35;
instance uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
instance uniform vec4 accent_color : source_color = vec4(1.0, 0.90, 0.55, 1.0);
instance uniform float glow_strength : hint_range(0.0, 2.5) = 0.0;
instance uniform float pulse_speed : hint_range(0.0, 10.0) = 0.0;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float pulse = pulse_speed > 0.01 ? (0.55 + 0.45 * sin(TIME * pulse_speed)) : 1.0;
	vec3 tex_col = texture(albedo_tex, UV).rgb;
	vec3 surf = mix(base_color.rgb, tex_col * base_color.rgb, use_texture);
	float side_shade = mix(0.68, 1.0, smoothstep(0.15, 0.65, NORMAL.y));
	ALBEDO = mix(surf * side_shade, accent_color.rgb, fresnel * 0.16);
	METALLIC = metallic_val;
	ROUGHNESS = roughness_val;
	EMISSION = accent_color.rgb * glow_strength * pulse * (0.35 + 0.65 * fresnel);
}
