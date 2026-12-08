shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float life_progress : hint_range(0.0, 1.2) = 0.0;
uniform vec3 origin_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 ice_color_a : source_color = vec3(0.55, 0.80, 0.96);
uniform vec3 ice_color_b : source_color = vec3(0.84, 0.94, 1.0);
uniform vec3 life_color_grass : source_color = vec3(0.24, 0.72, 0.34);
uniform vec3 life_color_water : source_color = vec3(0.14, 0.58, 0.88);
uniform vec3 wave_glow_color : source_color = vec3(0.55, 1.0, 0.65);

varying vec3 v_local_pos;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash3(i + vec3(0,0,0)), hash3(i + vec3(1,0,0)), f.x),
			mix(hash3(i + vec3(0,1,0)), hash3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0,0,1)), hash3(i + vec3(1,0,1)), f.x),
			mix(hash3(i + vec3(0,1,1)), hash3(i + vec3(1,1,1)), f.x), f.y),
		f.z);
}

void vertex() {
	v_local_pos = normalize(VERTEX);
}

void fragment() {
	float n = noise3(v_local_pos * 5.0) * 0.65 + noise3(v_local_pos * 12.0) * 0.35;
	// Angular progress from top pole (0.0) to bottom pole (1.0)
	float angle_t = (1.0 - dot(normalize(v_local_pos), normalize(origin_dir))) * 0.5;
	float edge = angle_t + (n - 0.5) * 0.14;

	float mask = smoothstep(life_progress + 0.04, life_progress - 0.04, edge);
	float ring = smoothstep(0.08, 0.0, abs(edge - life_progress)) * step(0.01, life_progress) * step(life_progress, 1.15);

	vec3 frozen_col = mix(ice_color_a, ice_color_b, smoothstep(0.35, 0.72, n));
	vec3 alive_col = mix(life_color_water, life_color_grass, smoothstep(0.38, 0.55, n));

	ALBEDO = mix(frozen_col, alive_col, mask);
	ROUGHNESS = mix(0.22, 0.62, mask);
	METALLIC = mix(0.15, 0.02, mask);
	EMISSION = wave_glow_color * ring * 2.8 + alive_col * mask * 0.12;
}
