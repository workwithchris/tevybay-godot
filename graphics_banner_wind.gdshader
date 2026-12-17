shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley;
uniform sampler2D leaf_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool use_normal=false;
uniform vec4 tint : source_color=vec4(1.0);
uniform float gust=.3;
uniform float wind_time=0.0;
instance uniform vec2 canopy_band=vec2(0.0,1.0);
void vertex(){
	vec3 origin=MODEL_MATRIX[3].xyz;
	float h=clamp((VERTEX.y-canopy_band.x)*canopy_band.y,0.0,1.0);
	float flutter=1.0-smoothstep(.48,.94,h);
	float phase=dot(origin.xz,vec2(.172,.106));
	float near_eye=1.0-smoothstep(52.0,110.0,distance(CAMERA_POSITION_WORLD,origin));
	vec3 blow=normalize(MODEL_MATRIX[2].xyz);
	float motion=sin(wind_time*3.1+phase-h*5.8)*.69+sin(wind_time*6.8+h*8.6+phase)*.21;
	VERTEX+=blow*flutter*near_eye*motion*(.021+gust*.19);
}
void fragment(){
	ALBEDO=texture(leaf_color,UV).rgb*tint.rgb;
	ROUGHNESS=.9;
	SPECULAR=.22;
	BACKLIGHT=vec3(.16,.065,.053);
	if(use_normal){NORMAL_MAP=texture(leaf_normal,UV).rgb;NORMAL_MAP_DEPTH=.7;}
}
