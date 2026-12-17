shader_type canvas_item;
uniform float opacity = 1.0;
void fragment(){
	float left=pow(1.0-UV.x,2.1);
	float foot=pow(UV.y,8.0);
	COLOR=vec4(.026,.035,.040,opacity*(.12+.70*left+.18*foot));
}
