shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D shore_pattern : repeat_enable, filter_linear_mipmap;
uniform bool coastal_detail_preview=false;
uniform float storminess : hint_range(0.0,1.0)=0.0;
uniform float night : hint_range(0.0,1.0)=0.0;
uniform float water_detail : hint_range(0.0,1.0)=0.65;
uniform vec4 skiff_interior = vec4(0.0); // center xz and forward xz; zero forward disables it
uniform bool wave_preview=false;
uniform float wave_clock=0.0;
uniform vec2 wave_center=vec2(0.0);
uniform vec4 wake_boat=vec4(0.0);
uniform vec4 wake_ferry=vec4(0.0);
varying vec3 sea_world;

float crest(vec2 p){
	float y=sin(dot(p,vec2(.29,.42))-wave_clock*.78)*.067;
	y+=sin(dot(p,vec2(-.69,.39))-wave_clock*1.17)*.036;
	y+=sin(dot(p,vec2(.48,-.68))-wave_clock*1.36)*.025;
	y+=sin(dot(p,vec2(-.24,-.31))-wave_clock*.61)*.030;
	return y*mix(.64,1.25,storminess)*(1.0-smoothstep(42.0,86.0,distance(p,wave_center)));
}

float wake_mask(vec2 p, vec4 data, float width, float extent){
	float power=length(data.zw);
	if(power<.1){return 0.0;}
	vec2 dir=data.zw/power;
	vec2 diff=p-data.xy;
	float tail=-dot(diff,dir);
	float side=abs(dot(diff,vec2(dir.y,-dir.x)));
	float branches=abs(side-width-tail*.21);
	float tracks=1.0-smoothstep(.15,1.15+tail*.014,branches);
	float centre=(1.0-smoothstep(.12,width+.65+tail*.055,side))*.44;
	float grains=smoothstep(.13,.88,.50+sin(dot(p,vec2(6.7,3.1))+wave_clock*3.3)*.34+sin(tail*2.7-wave_clock*2.0)*.15);
	return max(tracks,centre)*grains*power*smoothstep(0.0,2.5,tail)*(1.0-smoothstep(extent*.21,extent,tail));
}

void vertex(){
	sea_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	if(wave_preview){ VERTEX.y+=crest(sea_world.xz); sea_world.y=(MODEL_MATRIX*vec4(VERTEX,1.0)).y; }
}

// Opaque depth lets the shallow pattern stick to the seabed instead of the moving surface.
vec3 bed_world(vec2 uv,float depth,mat4 ip,mat4 iv){
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc=vec3(uv,depth)*2.0-1.0;
	#else
	vec3 ndc=vec3(uv*2.0-1.0,depth);
	#endif
	vec4 hit=ip*vec4(ndc,1.0);
	return (iv*hit).xyz/max(hit.w,.00001);
}

void fragment(){
	vec2 p=sea_world.xz;
	if (dot(skiff_interior.zw,skiff_interior.zw)>.5){
		vec2 rel=p-skiff_interior.xy;
		vec2 local=abs(vec2(dot(rel,vec2(skiff_interior.w,-skiff_interior.z)),dot(rel,skiff_interior.zw)));
		vec2 edge=max(local-vec2(.24,1.13),vec2(0.0));
		if (dot(edge,edge)<.24*.24){discard;}
	}
	float eye_distance=length(VERTEX);
	float close_detail=1.0-smoothstep(19.0,95.0,eye_distance);
	float swell_detail=1.0-smoothstep(110.0,420.0,eye_distance);
	float t=wave_preview ? wave_clock : TIME;
	float pack=sin(dot(p,vec2(.117,.158))-t*.34);
	float swell=dot(p,vec2(.29,.42))-t*.78+pack*.95;
	float cross_swell=dot(p,vec2(-.69,.39))-t*1.17;
	vec2 gradient=vec2(.29,.42)*cos(swell)*.12+vec2(-.69,.39)*cos(cross_swell)*.052;
	float rip=dot(p,vec2(1.80,2.66))-t*2.1+pack*1.9;
	if (close_detail>.001 && water_detail>.01){
		float cross_rip=dot(p,vec2(-3.65,1.53))+t*2.78;
		gradient+=(vec2(1.80,2.66)*cos(rip)*.016+vec2(-3.65,1.53)*cos(cross_rip)*.009)*close_detail*water_detail;
	}
	gradient*=mix(.66,1.55,storminess)*mix(.27,1.0,swell_detail);
	vec3 world_normal=normalize(vec3(-gradient.x,1.0,-gradient.y));
	NORMAL=normalize((VIEW_MATRIX*vec4(world_normal,0.0)).xyz);
	float facing=clamp(dot(NORMAL,normalize(VIEW)),0.0,1.0);
	float fresnel=pow(1.0-facing,4.25);

	float raw=texture(scene_depth,SCREEN_UV).r;
	bool bed_visible=raw>.00001 && raw<.99999;
	vec3 bed=bed_visible ? bed_world(SCREEN_UV,raw,INV_PROJECTION_MATRIX,INV_VIEW_MATRIX) : sea_world-vec3(0.0,14.0,0.0);
	float depth=clamp(sea_world.y-bed.y,0.0,14.0);
	float absorption=1.0-exp(-depth*.56);
	vec3 shallow=vec3(.118,.338,.295);
	vec3 deep=vec3(.021,.099,.155);
	vec3 body=mix(shallow,deep,absorption);
	body*=1.0+pack*.075*swell_detail;

	// Patches advance and recede across actual shallow water. No solid white
	// outline and no offshore foam at the end of the depth buffer.
	float pulse=sin(swell*.91+sin(cross_swell)*.34);
	float surge=depth+(.07+.16*storminess)*pulse;
	float wash=smoothstep(.045,.14,surge)*(1.0-smoothstep(.23,.54,surge));
	float breakup=smoothstep(.31,.83,.53+.33*sin(rip)+.14*pack);
	float foam=wash*breakup*smoothstep(-.12,.76,pulse)*close_detail*mix(.52,.92,storminess);
	foam*=smoothstep(.015,.10,depth);
	float caustic=0.0;
	if(coastal_detail_preview && bed_visible && eye_distance<42.0 && depth<2.5){
		vec2 flow=vec2(.018,-.011)*t+gradient*.24;
		float lace=texture(shore_pattern,p*.34+flow).r;
		foam*=mix(.43,1.36,smoothstep(.27,.68,lace));
		float daylight=(1.0-smoothstep(.10,.49,storminess))*(1.0-smoothstep(.08,.38,night));
		vec2 drift=vec2(t*.028,-t*.021);
		vec2 d=vec2(texture(shore_pattern,bed.xz*.36+drift+vec2(.15,.71)).r,
			texture(shore_pattern,bed.xz*.41-drift+vec2(.68,.17)).r)-.5;
		vec2 q=bed.xz*3.8+d*4.8;
		q=vec2(q.x*.91+q.y*.39,q.y*.93-q.x*.35);
		float a=abs(sin(q.x+sin(q.y*.78+t*.55)*1.6-t*.39));
		float b=abs(sin(q.y+sin(q.x*.87-t*.47)*1.5+t*.35));
		float filament=1.0-smoothstep(.042,.26,min(a,b));
		float envelope=smoothstep(.17,.43,depth)*(1.0-smoothstep(1.25,2.45,depth));
		caustic=filament*envelope*(1.0-smoothstep(20.0,42.0,eye_distance))*daylight*(1.0-fresnel)*(.05+.08*smoothstep(.21,.76,lace));
	}
	if(wave_preview){foam=max(foam,max(wake_mask(p,wake_boat,.55,30.0),wake_mask(p,wake_ferry,3.15,56.0))*smoothstep(.15,1.0,depth)*close_detail*.71);}

	vec3 horizon=mix(vec3(.26,.40,.50),vec3(.065,.101,.17),night);
	horizon=mix(horizon,vec3(.25,.31,.37),storminess*.42*(1.0-night*.8));
	ALBEDO=mix(body*mix(1.0,.52,night),horizon,fresnel*.76);
	ALBEDO=mix(ALBEDO,vec3(.61,.72,.70)*mix(1.0,.46,night),foam);
	EMISSION=caustic*vec3(.51,.78,.62);
	ROUGHNESS=mix(mix(.19,.40,storminess)+.10*(1.0-swell_detail),.72,foam);
	SPECULAR=.52;
	// Keep the seafloor visible near shore, but let grazing sky reflections
	// dominate when the camera is looking across the harbour.
	float transparency=mix(.38,.99,smoothstep(0.0,2.35,depth));
	ALPHA=max(transparency,fresnel*.97);
}
