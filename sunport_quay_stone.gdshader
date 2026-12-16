shader_type spatial;
uniform sampler2D mineral : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float wet : hint_range(0,1)=0.0;
varying float top_face;

void vertex(){
	top_face=NORMAL.y;
}

void fragment(){
	// UV on the original ribbon is measured in metres, continuous at bends.
	vec2 p=UV;
	float variation=dot(texture(mineral,p*.38).rgb,vec3(.24,.65,.11))-.36;
	float stone_row=floor(p.y*.50);
	vec2 layout=vec2(p.x*.44+mod(stone_row,2.0)*.5,p.y*.50);
	vec2 edge=min(fract(layout),1.0-fract(layout));
	vec2 aa=fwidth(layout);
	float joint=max(1.0-smoothstep(.008,.023+aa.x*.45,edge.x),1.0-smoothstep(.010,.028+aa.y*.45,edge.y));
	vec3 stone=mix(vec3(.165,.154,.136),vec3(.289,.269,.239),smoothstep(.15,.88,top_face));
	ALBEDO=(stone+variation*.095-joint*.017)*(1.0-wet*.19);
	ROUGHNESS=mix(.93,.64,wet);
	SPECULAR=.34;
}
