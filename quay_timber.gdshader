shader_type spatial;
uniform float wet : hint_range(0.0,1.0)=0.0;
varying vec3 local_pos;
varying vec3 local_normal;

void vertex(){
	local_pos=VERTEX;
	local_normal=NORMAL;
}

void fragment(){
	float band=(abs(local_normal.y)>.5 ? local_pos.z : local_pos.y)*4.6;
	float plank=floor(band);
	float variance=fract(sin((plank+37.0)*47.38)*43758.53);
	float seam=1.0-smoothstep(.015,.035+fwidth(band)*.55,abs(fract(band)-.5));
	float grain=sin(band*43.0+sin(local_pos.x*3.3+variance*9.0)*.6)*.014;
	grain+=sin(band*11.4+variance*6.2+local_pos.x*.47)*.018;
	grain*=1.0-smoothstep(.05,.24,fwidth(band));
	vec3 wood=mix(vec3(.225,.164,.108),vec3(.355,.291,.217),variance);
	ALBEDO=(wood+grain)*(1.0-seam*.42)*mix(1.0,.73,wet);
	ROUGHNESS=mix(.88,.48,wet);
	SPECULAR=.42;
}
