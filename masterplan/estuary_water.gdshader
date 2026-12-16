shader_type spatial;
// Estuary water: colour from the real depth (baked terrain grid), layered
// wind-wave normals, surf on the waterline. Opaque, so SSR reflects the town.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform vec2 map_min;
uniform vec2 map_size;
uniform float wet : hint_range(0.0,1.0)=0.0;
uniform float chop=1.0;

varying vec3 wpos;

float hash(vec2 p){
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float noise(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}

// Gradient of a sum of directional swells; wavelengths from 38 m down to 1.6 m.
vec2 swell(vec2 p,float t,float detail){
	vec2 g=vec2(0.0);
	float amp=.10;
	float len=38.0;
	float ang=.55;
	for(int i=0;i<7;i++){
		vec2 d=vec2(cos(ang),sin(ang));
		float k=6.2832/len;
		float speed=sqrt(9.81/k);
		float phase=dot(d,p)*k+t*speed*k*.5;
		float a=amp*(i<3?1.0:detail);
		g+=d*a*k*cos(phase);
		amp*=.62;
		len*=.62;
		ang+=1.9+float(i)*.37;
	}
	return g;
}

void vertex(){
	wpos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment(){
	vec2 p=wpos.xz;
	float dist=length(CAMERA_POSITION_WORLD-wpos);
	vec2 uv=(p-map_min)/map_size;
	bool inside=uv.x>0.0&&uv.y>0.0&&uv.x<1.0&&uv.y<1.0;
	float floor_y=inside?texture(height_map,uv).r:-18.0;
	float depth=max(0.0,-floor_y);
	float t=TIME;
	float detail=1.0-smoothstep(60.0,400.0,dist);
	vec2 g=swell(p,t,detail)*chop*(1.0+wet*.6);
	// Fine capillary ripples close by.
	float e=.12;
	vec2 q=p*1.7+vec2(t*.6,t*.45);
	vec2 ripple=vec2(noise(q+vec2(e,0))-noise(q-vec2(e,0)),noise(q+vec2(0,e))-noise(q-vec2(0,e)))/(2.0*e);
	g+=ripple*.035*(1.0-smoothstep(8.0,60.0,dist));
	// Calmer in very shallow water.
	g*=mix(.35,1.0,smoothstep(.2,2.5,depth));
	vec3 n=normalize(vec3(-g.x,1.0,-g.y));
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);

	vec3 shallow=vec3(.10,.36,.34);
	vec3 mid=vec3(.030,.16,.20);
	vec3 deep=vec3(.010,.055,.085);
	vec3 col=mix(shallow,mid,smoothstep(.4,4.5,depth));
	col=mix(col,deep,smoothstep(4.5,16.0,depth));
	// Sand showing through the shallows.
	col=mix(vec3(.42,.39,.29),col,smoothstep(.0,.9,depth));
	// Surf: bands running in to the waterline, broken up by noise.
	float band=sin(depth*9.0-t*1.3+noise(p*.35)*4.0)*.5+.5;
	float foam=(1.0-smoothstep(.02,.55,depth))*smoothstep(.45,.9,band+noise(p*2.3)*.35);
	foam=max(foam,(1.0-smoothstep(0.0,.08,depth))*.8);
	foam*=inside?1.0:0.0;
	ALBEDO=mix(col,vec3(.86,.89,.88),foam*.85);
	ROUGHNESS=clamp(mix(.035,.10,smoothstep(40.0,700.0,dist))+wet*.08+foam*.6,0.0,1.0);
	SPECULAR=.5;
}
