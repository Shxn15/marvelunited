shader_type sky;
void sky() {
 vec3 d = EYEDIR;
 if (AT_CUBEMAP_PASS) {
  vec3 c = mix(vec3(0.09,0.07,0.08), vec3(0.24,0.28,0.39), smoothstep(-0.2,0.7,d.y));
  float l = smoothstep(0.84,0.92,dot(d,normalize(vec3(-0.65,0.89,0.6))));
  float rim = smoothstep(0.82,0.93,dot(d,normalize(vec3(0.35,0.6,-0.83))));
  float box = smoothstep(0.97,0.99,dot(normalize(d.xz), normalize(vec2(0.80,0.56)))) * (1.0-smoothstep(0.52,0.68,abs(d.y-0.18)));
  float strip = smoothstep(0.96,0.995,dot(normalize(d.xz), normalize(vec2(-0.39,0.95)))) * (1.0-smoothstep(0.28,0.53,abs(d.y-0.1)));
  COLOR = c + vec3(3.9,3.8,3.5)*l + vec3(2.5,2.9,3.6)*rim + vec3(2.4,2.1,1.9)*box + vec3(1.6,1.5,1.4)*strip;
 } else {
  vec2 p = (SCREEN_UV - vec2(0.65,0.46)) * vec2(1.6,1.0);
  float glow = exp(-dot(p,p)*3.1);
  COLOR = mix(vec3(0.044,0.058,0.083), vec3(0.21,0.249,0.314),glow);
 }
}
