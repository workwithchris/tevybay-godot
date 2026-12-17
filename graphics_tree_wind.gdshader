shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley;
uniform sampler2D leaf_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool use_normal=false;
uniform vec4 tint : source_color=vec4(1.0);
uniform float cutoff=.5;
uniform float gust=.3;
uniform float wind_time=0.0;
instance uniform vec2 canopy_band=vec2(0.0,1.0);

void vertex(){
	vec3 origin=MODEL_MATRIX[3].xyz;
	float phase=dot(origin.xz,vec2(.147,.183));
	float distance_to_eye=distance(CAMERA_POSITION_WORLD,origin);
	float near_amount=1.0-smoothstep(66.0,123.0,distance_to_eye);
	float feather=smoothstep(0.0,.76,(VERTEX.y-canopy_band.x)*canopy_band.y);
	float sweep=sin(wind_time*1.6+phase)*.64+sin(wind_time*2.91+phase*.79)*.22;
	float shiver=sin(wind_time*6.1+dot(VERTEX.xz,vec2(2.4,1.9))+phase)*.12;
	VERTEX.xz += vec2(.89,.46)*(.045+gust*.225)*feather*near_amount*(sweep+shiver);
}

void fragment(){
	vec4 leaf=texture(leaf_color,UV)*tint;
	ALBEDO=leaf.rgb;
	ALPHA=leaf.a;
	ALPHA_SCISSOR_THRESHOLD=cutoff;
	ROUGHNESS=.84;
	SPECULAR=.29;
	BACKLIGHT=vec3(.26,.32,.11)*.44;
	if(use_normal){
		NORMAL_MAP=texture(leaf_normal,UV).rgb;
		NORMAL_MAP_DEPTH=.62;
	}
}
