shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D frames : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float night=0.0;
varying flat float angle;
void vertex(){angle=round(INSTANCE_CUSTOM.x*7.0);}
void fragment(){
	vec4 tree=texture(frames,vec2((angle+mix(.016,.984,UV.x))*.125,mix(.006,.994,UV.y)));
	ALBEDO=tree.rgb*mix(vec3(1.0),vec3(.34,.44,.64),night);
	ALPHA=tree.a;
	ALPHA_SCISSOR_THRESHOLD=.36;
}
