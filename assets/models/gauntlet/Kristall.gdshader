shader_type spatial;
render_mode cull_back, depth_prepass_alpha, diffuse_burley, specular_schlick_ggx;

// Lightweight real-time material. The GLBs retain the optical transmission setup.
uniform vec4 tint : source_color = vec4(0.83, 0.18, 0.07, 1.0);

void fragment(){
 vec3 n = normalize(NORMAL);
 vec3 r = reflect(-VIEW, n);
 float edge = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.8);
 float facet = clamp(COLOR.r,0.44,1.0);
 float light = pow(max(dot(r,normalize(vec3(-0.45,0.70,0.54))),0.0),24.0);
 float bounce = pow(max(dot(r,normalize(vec3(0.30,-0.87,0.29))),0.0),9.0);
 vec3 crystal = tint.rgb * (0.50 + 0.70 * facet);
 ALBEDO = crystal * (0.62 + 0.37 * facet);
 METALLIC = 0.17;
 ROUGHNESS = 0.115;
 SPECULAR = 0.74;
 EMISSION = crystal * (0.19 + 0.24 * edge + 0.61 * bounce) + vec3(light) * 0.78;
 ALPHA = clamp(0.67 + 0.15 * facet + 0.2 * edge + light, 0.0, 1.0);
}
