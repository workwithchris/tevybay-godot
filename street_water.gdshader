shader_type spatial;
render_mode blend_mix,depth_draw_never,diffuse_burley;
uniform float water_level : hint_range(0,1)=0.0;
varying vec2 ground;

void vertex(){
	ground=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}
void fragment(){
	vec2 q=UV*2.0-1.0;
	float along=sin(q.y*17.0+ground.y*.73)*.08+sin(q.y*7.0+ground.y*.3)*.17;
	float pool=length(vec2(q.x+along,q.y*.90));
	float edge=(1.0-smoothstep(.68,.99,pool+(.93-water_level)*.36))*water_level;
	if (edge<.025) discard;
	float wave=sin(dot(ground,vec2(18.0,12.0))-TIME*9.0)*sin(dot(ground,vec2(-7.0,21.0))+TIME*7.0);
	float detail=1.0-smoothstep(14.0,45.0,length(VERTEX));
	float grazing=pow(1.0-max(dot(NORMAL,VIEW),0.0),4.0);
	NORMAL_MAP=vec3(.50+wave*.023*detail,.50+wave*.015*detail,1.0);
	ALBEDO=mix(vec3(.016,.022,.024),vec3(.063,.088,.098),grazing);
	ROUGHNESS=mix(.13,.24,abs(wave)*detail);
	SPECULAR=.68;
	ALPHA=edge*mix(.56,.77,grazing);
}
