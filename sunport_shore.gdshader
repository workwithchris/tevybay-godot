shader_type spatial;

uniform sampler2D original_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shore_grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D original_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 original_tint : source_color;
uniform float texture_scale;
uniform float normal_strength=0.0;
uniform float wet : hint_range(0.0,1.0)=0.0;
uniform float cold : hint_range(0.0,1.0)=0.0;
varying float ground_y;

void vertex(){
	ground_y=(MODEL_MATRIX*vec4(VERTEX,1.0)).y;
}

float hash21(vec2 p){
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float drift(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}

void fragment(){
	// UV is the original, continuous meter-space shared by all baked terrain surfaces.
	vec2 p=UV;
	float mix_zone=smoothstep(-9.0,10.0,p.x)*(1.0-smoothstep(144.0,175.0,p.x))*smoothstep(5.0,10.6,p.y)*(1.0-smoothstep(1.0,2.2,ground_y));
	float court=smoothstep(71.0,79.0,p.x)*(1.0-smoothstep(123.0,135.0,p.x))*smoothstep(-46.0,-31.0,p.y)*(1.0-smoothstep(-12.5,-8.5,p.y));
	vec3 inland=texture(original_albedo,p*texture_scale).rgb*original_tint.rgb;
	// Keep the town-side plaza untouched. Lose the busy cobble strip gradually
	// as pedestrians move from pavement to the working waterfront.
	float apron_edge=smoothstep(6.7,11.0,p.y)*smoothstep(-5.0,9.5,p.x)*(1.0-smoothstep(121.0,139.0,p.x));
	float mottle=drift(p*.51)-.5;
	float grit=(drift(p*6.0)-.5)*(1.0-smoothstep(.025,.22,length(fwidth(p))));
	// Reuse the local sand map gently; no new atlas or geometry.
	float mineral=dot(texture(shore_grain,p*.42).rgb,vec3(.30,.59,.11))-.38;
	float dry=smoothstep(-1.45,-.45,ground_y);
	float backshore=(1.0-smoothstep(12.6,19.4,p.y+mottle*3.2))*smoothstep(-.55,.07,ground_y);
	// One ground palette fades from damp sand to dunes with sparse scrub.
	vec3 shore=mix(vec3(.171,.157,.133),vec3(.335,.292,.231),dry);
	shore=mix(shore,vec3(.275,.266,.213),backshore*.82);
	shore+=mottle*.030+grit*.025+mineral*mix(.082,.21,dry);
	float care=(1.0-smoothstep(3.1,3.48,abs(p.x-95.6)))*smoothstep(-28.0,-22.0,p.y);
	float apron=smoothstep(108.0,109.0,p.x)*(1.0-smoothstep(126.0,126.8,p.x))*smoothstep(-30.0,-24.5,p.y)*(1.0-smoothstep(-15.0,-14.45,p.y));
	float olive_w=length((p-vec2(87.3,-17.6))/vec2(2.8,2.0));
	float olive_e=length((p-vec2(104.5,-20.0))/vec2(3.15,2.2));
	float basin=1.0-smoothstep(.83,1.02,min(olive_w,olive_e));
	vec3 court_aggregate=mix(vec3(.285,.272,.242),vec3(.337,.321,.289),care);
	court_aggregate=mix(court_aggregate,vec3(.245,.238,.222),apron*.88);
	court_aggregate=mix(court_aggregate,vec3(.231,.229,.181),basin*.86);
	vec2 slab=abs(fract((p+vec2(.65,.0))*.26+.5)-.5);
	float joint=(1.0-smoothstep(.001,.009+length(fwidth(p))*.08,min(slab.x,slab.y)))*(1.0-smoothstep(.03,.33,length(fwidth(p))));
	court_aggregate+=mottle*.023+grit*.036-joint*.013*care;

	vec3 compacted_fill=vec3(.267,.245,.209)+mottle*.021+grit*.025+mineral*.09;
	float from_bank=smoothstep(11.5,17.6,p.y+mottle*2.0)*(1.0-smoothstep(-1.5,-.45,ground_y));
	shore=mix(shore,compacted_fill,apron_edge*(1.0-from_bank)*.76);
	shore=mix(shore,court_aggregate,court);
	mix_zone=max(mix_zone,court);
	float frost=cold*smoothstep(-.4,.0,ground_y)*smoothstep(-.17,.29,mottle+.05)*mix(.67,.38,court);
	ALBEDO=mix(inland,mix(shore*(1.0-wet*.15),vec3(.56,.61,.64),frost),mix_zone);
	ROUGHNESS=mix(.94,mix(.96,.67,wet),mix_zone);
	if(normal_strength>.0){
		NORMAL_MAP=texture(original_normal,p*texture_scale).rgb;
		NORMAL_MAP_DEPTH=normal_strength*(1.0-mix_zone);
	}
}
