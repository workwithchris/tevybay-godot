shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float wetness=0.0;
uniform float rain_time=0.0;
uniform float moving=0.0;
varying vec3 glass_pos;

float random_cell(vec2 p){
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void vertex(){glass_pos=VERTEX;}
void fragment(){
	// Actual windshield mesh only, so the HUD, side mirrors and cabin stay dry.
	vec2 grip=vec2(glass_pos.x,glass_pos.y+glass_pos.z*.13)*vec2(34.0,32.0);
	grip.y+=rain_time*(.75+moving*1.8);
	vec2 cell=floor(grip);
	vec2 q=fract(grip)-.5;
	float r=random_cell(cell);
	q.x-=(random_cell(cell+13.9)-.5)*.36;
	q.y-=(random_cell(cell-7.1)-.5)*.35;
	float set=step(1.0-wetness*.35,r);
	float shape=length(q*vec2(1.58,.83+moving*.24));
	float drop=(1.0-smoothstep(.085,.20,shape))*set*wetness;
	float edge=(1.0-smoothstep(.06,.17,length((q-vec2(-.029,.045))*vec2(1.68,.83))))*drop;
	ALBEDO=mix(vec3(.24,.40,.45),vec3(.66,.80,.83),edge);
	ALPHA=.045+drop*.29+edge*.18;
}
