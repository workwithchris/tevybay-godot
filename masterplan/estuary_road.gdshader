shader_type spatial;
// Road surface from the shipping asphalt set. UV is world metres; UV2.x runs
// 0..1 across the carriageway. Adds edge grime, polished wheel tracks,
// patch repairs, fine cracks and rain puddles.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color=vec4(.76,.78,.79,1.0);
uniform float wet : hint_range(0.0,1.0)=0.0;
uniform float wear=1.0;
uniform float edge_lines=1.0;
// Pads and courts: world-metre UVs from the position, no carriageway edges.
uniform bool world_space=false;
varying vec3 wpos;
void vertex(){wpos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}

float hash21(vec2 p){
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float noise(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}

void fragment(){
	vec2 p=world_space?wpos.xz:UV;
	float across=world_space?.5:UV2.x;
	vec2 uv=p*.25;
	vec3 base=texture(albedo_tex,uv).rgb*tint.rgb;
	vec3 base2=texture(albedo_tex,mat2(vec2(.8,.6),vec2(-.6,.8))*p*.061).rgb*tint.rgb;
	base=mix(base,base2,.35);
	float rough=texture(orm_tex,uv).g;
	float macro=noise(p*.05)*.6+noise(p*.21)*.4;
	base*=.9+macro*.2;
	// Patch repairs: darker, smoother rectangles.
	vec2 cell=floor(p/vec2(3.5,6.0));
	float patch=step(.86,hash21(cell))*step(.25,fract(p.x/3.5))*step(fract(p.x/3.5),.85);
	base=mix(base,base*.72,patch*wear);
	// Wheel tracks are darker and polished; the edges collect grime.
	float tracks=(1.0-smoothstep(.04,.11,abs(abs(across-.5)-.26)))*wear;
	float edge=(1.0-smoothstep(.0,.07,min(across,1.0-across)))*wear;
	base*=1.0-tracks*.12;
	base=mix(base,vec3(.21,.19,.16),edge*.55);
	// Painted edge lines, slightly worn, inside the grime band.
	float line=(1.0-smoothstep(.0,.006,abs(min(across,1.0-across)-.045)))*edge_lines;
	line*=.75+.25*noise(p*1.7);
	base=mix(base,vec3(.86,.85,.80),line);
	// Hairline cracks.
	float c=abs(noise(p*.9)-.5);
	float crack=(1.0-smoothstep(.0,.018,c))*smoothstep(.5,.75,noise(p*.13))*wear;
	base*=1.0-crack*.35;
	// Rain: darker, glossier, with puddles in the dips near the edges.
	float puddle=smoothstep(.62,.72,noise(p*.18)+edge*.25)*wet;
	ALBEDO=base*(1.0-wet*.28-puddle*.15);
	ROUGHNESS=clamp(mix(rough,rough*.75,tracks)-wet*.45-puddle*.5,.04,1.0);
	SPECULAR=.45+wet*.1;
	NORMAL_MAP=mix(texture(normal_tex,uv).rgb,vec3(.5,.5,1.0),puddle);
	NORMAL_MAP_DEPTH=.6;
}
