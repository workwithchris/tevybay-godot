shader_type spatial;
uniform float wet : hint_range(0.0,1.0)=0.0;
uniform bool deck_along_z=true;
varying vec3 local_pos;
varying vec3 local_normal;

void vertex(){
	local_pos=VERTEX;
	local_normal=NORMAL;
}

void fragment(){
	bool top=abs(local_normal.y)>.5;
	float along=deck_along_z ? local_pos.z : local_pos.x;
	float across=deck_along_z ? local_pos.x : local_pos.z;
	float planks=(top ? across : local_pos.y)*4.35;
	float row=floor(planks);
	float run=(along+mod(row,5.0)*.68)*.36;
	float gap=min(fract(planks),1.0-fract(planks));
	float butt=min(fract(run),1.0-fract(run));
	float visible=1.0-smoothstep(.09,.48,max(fwidth(planks),fwidth(run)));
	float seam=1.0-smoothstep(.009,.031,gap);
	float end_seam=(1.0-smoothstep(.004,.010,butt))*.7;
	float board_tone=fract(sin((row*17.0+floor(run)*13.0+37.0)*47.38)*43758.53)-.5;
	float broad=sin(along*.61+across*1.37)*.012+sin(along*1.73-across*2.2)*.006;
	float grain=sin(across*36.0+sin(along*3.1)*.44)*.0035;
	vec3 wood=vec3(.275,.241,.201)+broad+(board_tone*.032+grain)*visible;
	float join=max(seam,end_seam)*visible;
	ALBEDO=wood*(1.0-join*.29)*(top ? 1.0 : .73)*mix(1.0,.76,wet);
	ROUGHNESS=clamp(mix(.88,.58,wet)+board_tone*.05+join*.08,0.0,1.0);
	SPECULAR=.36;
}
