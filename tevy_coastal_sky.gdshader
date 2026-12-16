shader_type sky;
uniform vec3 sun_vector=vec3(.34,.58,-.74);
uniform float night=0.0;
uniform float mist=0.0;

float hash2(vec2 p){
	vec3 p3=fract(vec3(p.xyx)*.1031);
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float value(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),
		mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),f.x),f.y);
}
void sky(){
	vec3 ray=normalize(EYEDIR);
	float up=max(0.0,ray.y);
	float amt=pow(up,.49);
	vec3 daytime=mix(vec3(.29,.47,.66),vec3(.037,.158,.38),amt);
	vec3 nightfall=mix(vec3(.067,.107,.190),vec3(.012,.025,.068),amt);
	vec3 tint=mix(daytime,nightfall,night);
	float aim=max(0.0,dot(ray,normalize(sun_vector)));
	tint+=vec3(.45,.25,.109)*pow(aim,20.0)*(1.0-night)*(.78-mist*.64);
	tint+=vec3(1.0,.72,.43)*pow(aim,450.0)*(1.0-night)*(1.0-mist)*1.30;
	vec2 clouds=(ray.xz/(up+.29))*2.8+vec2(5.1,9.6);
	float noise=value(clouds)*.51+value(clouds*2.11+12.4)*.30+value(clouds*4.51+2.9)*.19;
	float cover=smoothstep(mix(.52,.29,mist),mix(.80,.62,mist),noise)*smoothstep(.019,.21,up);
	vec3 lit_cloud=mix(vec3(.74,.78,.82),vec3(.165,.235,.34),night);
	lit_cloud=mix(lit_cloud,vec3(.25,.34,.44)*(1.0-night*.64),mist*.74);
	tint=mix(tint,lit_cloud,cover*(.72+.18*mist));
	tint=mix(tint,mix(vec3(.51,.61,.65),vec3(.027,.044,.083),night),smoothstep(.0,.45,-ray.y));
	COLOR=tint;
}
