shader_type spatial;
render_mode cull_disabled, diffuse_burley;

varying float dark_tip;
uniform float flight_clock=0.0;
uniform float wind=.14;

void vertex(){
	float phase=INSTANCE_CUSTOM.r*6.2831853;
	float group=INSTANCE_CUSTOM.g;
	float theta=flight_clock*(.22+group*.073)+phase;
	float radius=mix(10.0,19.0,group);
	vec2 heading=normalize(vec2(-sin(theta)*1.24,cos(theta)));
	vec2 tangent=vec2(heading.y,-heading.x);
	float glide=smoothstep(-.15,.20,sin(flight_clock*.96+phase));
	float flap=sin(flight_clock*(9.7+group*1.2)+phase);
	float tip=clamp(abs(VERTEX.x)/.50,0.0,1.0);
	float bank=sin(theta*.83+phase)*.16;
	VERTEX.y+=tip*(mix(-.025,flap*.15,glide)+sign(VERTEX.x)*bank);
	dark_tip=tip;
	VERTEX.xz=VERTEX.x*tangent+VERTEX.z*heading;
	VERTEX.xz+=vec2(cos(theta)*radius*1.24,sin(theta)*radius);
	VERTEX.y+=mix(0.0,5.2,group)+sin(theta*1.8+phase)*(1.2+wind*.45);
	NORMAL=vec3(0.0,1.0,0.0);
}

void fragment(){
	ALBEDO=mix(vec3(.70,.72,.69),vec3(.14,.17,.18),smoothstep(.56,.91,dark_tip));
	ROUGHNESS=.91;
}
