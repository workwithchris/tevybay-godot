shader_type spatial;
uniform float wet : hint_range(0.0,1.0)=0.0;
varying vec3 local_pos;
varying vec3 local_normal;

void vertex(){
	local_pos=VERTEX;
	local_normal=NORMAL;
}

void fragment(){
	bool top=abs(local_normal.y)>.5;
	float board=(top ? local_pos.z : local_pos.y)*4.1;
	float row=floor(board);
	float lengthwise=local_pos.x+(top ? 0.0 : local_pos.z);
	// Stagger board ends, with narrower shade variation and mip-like seam fade.
	float run=(lengthwise+(mod(row,4.0)*.79))*.31;
	float variation=fract(sin((row*17.0+floor(run)*13.0+37.0)*47.38)*43758.53);
	float gap=min(fract(board),1.0-fract(board));
	float butt=min(fract(run),1.0-fract(run));
	float seam=1.0-smoothstep(.008,.039+fwidth(board)*.44,gap);
	float end_seam=(1.0-smoothstep(.004,.011+fwidth(run)*.36,butt))*.72;
	float fade=1.0-smoothstep(.075,.5,fwidth(board));
	float grain=(sin(board*39.0+sin(lengthwise*2.7)*.32)*.009+sin(board*13.4+lengthwise*.75)*.006)*fade;
	vec3 wood=mix(vec3(.245,.193,.145),vec3(.302,.251,.198),mix(.5,variation,fade));
	if(!top){wood*=.71;}
	ALBEDO=(wood+grain)*(1.0-max(seam,end_seam)*.29*fade)*mix(1.0,.72,wet);
	ROUGHNESS=mix(.88,.48,wet);
	SPECULAR=.42;
}
