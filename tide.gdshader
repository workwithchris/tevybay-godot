shader_type spatial;
render_mode diffuse_burley, cull_disabled;
varying vec2 water_xy;
void vertex() { water_xy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
 vec2 p=water_xy;
 float w=sin(p.x*1.5+p.y*1.85+TIME*1.7)*0.26+sin(p.y*3.4-p.x*.35-TIME*2.15)*0.16;
 float c=sin(p.x*.21-p.y*.45+TIME*.48)*0.16;
 float shore=1.0-smoothstep(0.0,34.0,max(0.0,p.y-9.0));
 ALBEDO=mix(vec3(.047,.23,.33),vec3(.090,.43,.42),shore)+vec3((w+c)*.12);
 NORMAL_MAP=vec3(.5+w*.20,.5+c*.35,1.0);
 ROUGHNESS=.38;
 SPECULAR=.48;
}
