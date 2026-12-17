shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 leaf_tint : source_color=vec4(1.0);
uniform float blade_base=0.0;
uniform float blade_height=1.0;
uniform float bend=0.12;
uniform float wind=0.24;

void vertex(){
	float tip=clamp((VERTEX.y-blade_base)/max(blade_height,.01),0.0,1.0);
	vec2 site=MODEL_MATRIX[3].xz;
	float motion=sin(TIME*2.05+dot(site,vec2(.33,.48)))+sin(TIME*1.28+site.x*.58)*.40;
	VERTEX.x+=motion*tip*tip*bend*wind;
	VERTEX.z+=sin(TIME*1.80+site.y*.63)*tip*tip*bend*wind*.57;
}
void fragment(){
	vec4 col=texture(leaves,UV)*leaf_tint;
	ALBEDO=col.rgb;
	ALPHA=col.a;
	ALPHA_SCISSOR_THRESHOLD=.42;
	ROUGHNESS=.91;
	BACKLIGHT=vec3(.12,.18,.06);
}
