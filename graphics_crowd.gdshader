shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D poses : filter_nearest, repeat_disable;
uniform sampler2D outfit : source_color, filter_linear_mipmap_anisotropic;
uniform int pose_rows=3;
uniform float duration=1.0;
uniform float animate_clock=0.0;
uniform float floor_offset=0.0;
uniform vec4 base_tint : source_color=vec4(1.0);
const int ROW_WIDTH=1024;
const float FRAMES=12.0;

vec3 pose_position(int column,int row,int frame){
	return texelFetch(poses,ivec2(column,row+frame*pose_rows),0).xyz;
}

void vertex(){
	int column=VERTEX_ID%ROW_WIDTH;
	int row=VERTEX_ID/ROW_WIDTH;
	float phase=fract(INSTANCE_CUSTOM.x+animate_clock*INSTANCE_CUSTOM.y/max(.1,duration))*FRAMES;
	int a=int(floor(phase));
	int b=(a+1)%int(FRAMES);
	VERTEX=INSTANCE_CUSTOM.z>.5 ? mix(pose_position(column,row,a+1),pose_position(column,row,b+1),fract(phase)) : pose_position(column,row,0);
	VERTEX.y-=floor_offset;
}
void fragment(){
	ALBEDO=texture(outfit,UV).rgb*base_tint.rgb;
	ROUGHNESS=.89;
	SPECULAR=.26;
}
