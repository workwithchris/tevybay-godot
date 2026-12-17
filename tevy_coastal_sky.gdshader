shader_type sky;
#ifdef TEVY_CLOUD_VOLUME
render_mode use_quarter_res_pass;
#include "res://graphics_cloud_volume.gdshaderinc"
#endif
// Coastal sky: daylight scattering, sunset afterglow, moon, stars and storm flashes.
// No TIME: the sky only re-renders its radiance when a uniform changes.
uniform vec3 sun_vector=vec3(.34,.58,-.74);
uniform vec3 moon_vector=vec3(-.42,.66,.62);
uniform float night=0.0;
uniform float mist=0.0;
uniform float flash=0.0;
uniform bool cloud_layers=false;
uniform vec2 cloud_travel=vec2(0.0);

float hash2(vec2 p){
	vec3 p3=fract(vec3(p.xyx)*.1031);
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
vec3 hash33(vec3 p){
	p=fract(p*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yxz+33.33);
	return fract((p.xxy+p.yxx)*p.zyx);
}
float value(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),
		mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),f.x),f.y);
}
// Point stars on a 3D cell lattice so density is even across the dome.
float stars(vec3 ray,float scale,float density){
	vec3 p=ray*scale;
	vec3 c=floor(p);
	vec3 h=hash33(c);
	vec3 f=p-c-(.25+h*.5);
	vec3 side=f-dot(f,ray)*ray;
	float d=length(side);
	float on=step(1.0-density,h.x);
	float size=mix(.07,.16,h.y*h.y*h.y);
	return on*smoothstep(size,0.0,d)*mix(.35,1.0,h.z);
}

void sky(){
	vec3 ray=normalize(EYEDIR);
	vec3 sun=normalize(sun_vector);
	vec3 moon=normalize(moon_vector);
	#ifdef TEVY_CLOUD_VOLUME
	if(AT_QUARTER_RES_PASS && !AT_CUBEMAP_PASS){
		vec4 layer=ray_clouds(POSITION,ray,sun,mist,night,cloud_travel);
		COLOR=layer.rgb;
		ALPHA=layer.a;
	}else{
	#endif
	float up=max(0.0,ray.y);
	float amt=pow(up,.49);
	float clear=1.0-mist;
	// How far the sun has sunk: 1 at dusk, 0 high in the day.
	float dusk=smoothstep(.42,.02,sun.y)*smoothstep(-.32,-.02,sun.y);
	float sun_up=smoothstep(-.12,.10,sun.y);
	float aim=max(0.0,dot(ray,sun));
	float aim_moon=max(0.0,dot(ray,moon));
	float toward_sun=clamp(dot(normalize(ray.xz+vec2(1e-4)),normalize(sun.xz+vec2(1e-4)))*.5+.5,0.0,1.0);

	// Base gradients. Daytime keeps the established Tevy blues.
	vec3 daytime=mix(vec3(.29,.46,.60),vec3(.026,.118,.32),amt);
	vec3 nightfall=mix(vec3(.055,.090,.170),vec3(.005,.011,.034),amt);
	// Sunset band: warm on the sun side, violet on the far side.
	float band=exp(-up*up*36.0)+exp(-up*7.0)*.35;
	vec3 glow_side=mix(vec3(.44,.24,.26),vec3(1.05,.46,.15),pow(toward_sun,2.2));
	vec3 dusk_sky=mix(vec3(.10,.12,.27),vec3(.018,.05,.16),amt)+glow_side*band;
	daytime=mix(daytime,dusk_sky,dusk*clear*.92+dusk*mist*.45);
	vec3 tint=mix(daytime,nightfall,night);
	tint*=mix(1.0,.55,mist*night);

	// Sun: broad Mie haze, tight halo and an HDR disk that blooms on High/Ultra.
	float sun_vis=(1.0-night)*sun_up;
	vec3 haze_col=mix(vec3(.45,.25,.109),vec3(.95,.42,.12),dusk);
	tint+=haze_col*pow(aim,20.0)*sun_vis*(.78-mist*.64);
	tint+=haze_col*pow(aim,4.0)*sun_vis*dusk*clear*.35;
	tint+=vec3(1.0,.80,.55)*pow(aim,450.0)*sun_vis*clear*1.30;
	tint+=mix(vec3(6.0,5.2,4.0),vec3(6.0,3.0,1.2),dusk)*smoothstep(.99985,.99995,aim)*sun_vis*clear*smoothstep(-.01,.03,ray.y);

	// Night sky: stars, a faint galactic band, moon and its halo.
	float star_vis=night*clear*clear*smoothstep(.0,.22,up);
	if(!AT_CUBEMAP_PASS && star_vis>.001){
		vec3 galaxy_pole=normalize(vec3(.35,.55,.76));
		float g=dot(ray,galaxy_pole);
		float milky=exp(-g*g*26.0)*(value(ray.xz*9.0/(up+.4)+3.1)*.6+value(ray.xy*23.0)*.4);
		tint+=vec3(.05,.06,.09)*milky*star_vis;
		float s=stars(ray,190.0,.045)+stars(ray,420.0,.06)*.55+stars(ray,90.0,.012)*1.6;
		s*=1.0-smoothstep(.985,.9995,aim_moon)*.9;
		vec3 star_col=mix(vec3(.75,.85,1.15),vec3(1.15,.95,.75),hash2(floor(ray.xz*190.0)));
		tint+=star_col*s*star_vis*3.6;
	}
	float moon_vis=night*smoothstep(-.03,.06,ray.y);
	float disk=smoothstep(.99955,.99968,aim_moon);
	if(disk>0.0){
		vec3 side=(ray-moon*aim_moon)/.0277;
		vec3 normal=side-moon*sqrt(max(0.0,1.0-dot(side,side)));
		vec2 m=vec2(dot(side,normalize(cross(moon,vec3(0,1,0)))),side.y)*1.05;
		float maria=value(m*1.7+4.0)*.6+value(m*4.3)*.4;
		// Sun lights the moon from below the horizon: a waning gibbous.
		float lit=smoothstep(-.18,.25,dot(normal,normalize(sun-moon*1.4)));
		vec3 moon_col=vec3(2.4,2.45,2.55)*mix(.72,1.0,smoothstep(.35,.7,maria))*mix(.08,1.0,lit);
		tint=mix(tint,moon_col*mix(1.0,.25,mist),disk*moon_vis);
	}
	tint+=vec3(.16,.19,.27)*pow(aim_moon,90.0)*moon_vis*(1.0-mist*.6);
	tint+=vec3(.05,.065,.10)*pow(aim_moon,8.0)*moon_vis;

	// Clouds.
	vec2 clouds=(ray.xz/(up+.29))*2.8+vec2(5.1,9.6)+cloud_travel;
	float noise=value(clouds)*.51+value(clouds*2.11+12.4)*.30+value(clouds*4.51+2.9)*.19;
	if(cloud_layers){
		vec2 high=ray.xz/(up+.35)*1.4+vec2(12.4,3.9)-cloud_travel*.45;
		noise=mix(noise,noise*.78+value(high)*.22,.72);
	}
	float cover=smoothstep(mix(.52,.29,mist),mix(.80,.62,mist),noise)*smoothstep(.019,.21,up);
	float cloud_body=smoothstep(.24,.88,noise);
	float edge=1.0-cloud_body;
	vec3 cloud_day=mix(vec3(.23,.325,.44),vec3(.81,.84,.86),cloud_body);
	cloud_day+=vec3(.22,.12,.046)*pow(aim,12.0)*clear*edge;
	// Silver lining around the sun.
	cloud_day+=vec3(.9,.75,.55)*pow(aim,60.0)*clear*edge*1.4;
	// Sunset: undersides catch orange and pink, tops go mauve.
	vec3 cloud_dusk=mix(vec3(.28,.17,.24),vec3(1.0,.52,.26),pow(toward_sun,1.6)*edge+.15)*mix(.55,1.0,edge);
	cloud_day=mix(cloud_day,cloud_dusk,dusk*clear*.85);
	vec3 cloud_night=mix(vec3(.050,.072,.125),vec3(.120,.165,.25),cloud_body);
	cloud_night+=vec3(.30,.34,.42)*pow(aim_moon,14.0)*edge*clear;
	vec3 lit_cloud=mix(cloud_day,cloud_night,night);
	lit_cloud=mix(lit_cloud,vec3(.25,.34,.44)*(1.0-night*.72)*mix(1.0,.7,dusk),mist*.74);
	#ifdef TEVY_CLOUD_VOLUME
	if(AT_CUBEMAP_PASS){
		tint=mix(tint,lit_cloud,cover*(.72+.18*mist));
	}else{
		vec4 volume=QUARTER_RES_COLOR;
		tint=mix(tint,lit_cloud,cover*(.26+.08*mist));
		tint=mix(tint,volume.rgb,volume.a*.90);
		cover=max(cover*.44,volume.a);
	}
	#else
	tint=mix(tint,lit_cloud,cover*(.72+.18*mist));
	#endif

	// Lightning lights the cloud deck from inside.
	tint+=vec3(.62,.68,.95)*flash*(.35+cover*1.8+(1.0-amt)*.6);

	// Below the horizon.
	vec3 ground=mix(vec3(.51,.61,.65),vec3(.022,.036,.070),night);
	ground=mix(ground,vec3(.42,.36,.38),dusk*(1.0-night)*.5);
	tint=mix(tint,ground+vec3(.3,.33,.42)*flash*.4,smoothstep(.0,.45,-ray.y));
	COLOR=tint;
	#ifdef TEVY_CLOUD_VOLUME
	}
	#endif
}
