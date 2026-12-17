shader_type canvas_item;
uniform sampler2D chart : repeat_disable, filter_linear;
uniform vec2 center_world;
uniform float diameter_world=152.0;
void fragment(){
	vec2 local=UV-.5;
	vec2 p=center_world+local*diameter_world;
	vec2 sample_uv=p/3600.0+.5;
	float radius=length(local);
	vec3 paint=texture(chart,clamp(sample_uv,vec2(0),vec2(1))).rgb;
	if (any(lessThan(sample_uv,vec2(0)))||any(greaterThan(sample_uv,vec2(1)))) paint=vec3(.12,.16,.18);
	float edge=1.0-smoothstep(.475,.488,radius);
	float ring=smoothstep(.473,.482,radius);
	COLOR=vec4(mix(paint,vec3(.75,.77,.71),ring),edge);
}
