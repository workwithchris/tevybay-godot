shader_type spatial;
render_mode blend_mix,depth_draw_never,cull_disabled,diffuse_burley;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float storminess : hint_range(0.0,1.0)=0.0;
uniform float night : hint_range(0.0,1.0)=0.0;
varying vec3 sea_world;

void vertex(){
	sea_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

vec3 submerged_hit(vec2 uv,float d,mat4 ip,mat4 iv){
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv,d)*2.0-1.0;
	#else
	vec3 ndc = vec3(uv*2.0-1.0,d);
	#endif
	vec4 p=ip*vec4(ndc,1.0);
	p.xyz/=max(p.w,.00001);
	return (iv*vec4(p.xyz,1.0)).xyz;
}

void fragment(){
	vec2 p=sea_world.xz;
	float distance_to_eye=length(VERTEX);
	float near_detail=1.0-smoothstep(36.0,280.0,distance_to_eye);
	float t=TIME;
	float warp=sin(dot(p,vec2(.11,.21))-t*.27)*1.35+sin(dot(p,vec2(-.11,.32))+t*.34)*.63;
	float a=dot(p,vec2(.79,.44))+t*1.25+warp;
	float b=dot(p,vec2(-.31,1.7))+t*1.94-warp*.82;
	float c=dot(p,vec2(2.05,.98))-t*2.45;
	float d=dot(p,vec2(-1.17,3.13))-t*2.75;
	vec2 gradient=vec2(.79,.44)*cos(a)*.055+vec2(-.31,1.7)*cos(b)*.033;
	gradient+=(vec2(2.05,.98)*cos(c)*.019+vec2(-1.17,3.13)*cos(d)*.012)*near_detail;
	gradient*=mix(.75,1.48,storminess);
	vec3 world_n=normalize(vec3(-gradient.x,1.0,-gradient.y));
	// Work in view space to keep normals and ripples camera-independent.
	NORMAL=normalize((VIEW_MATRIX*vec4(world_n,0.0)).xyz);
	float re=pow(1.0-clamp(dot(NORMAL,normalize(VIEW)),0.0,1.0),4.25);
	float raw=texture(scene_depth,SCREEN_UV).r;
	vec3 bed=submerged_hit(SCREEN_UV,raw,INV_PROJECTION_MATRIX,INV_VIEW_MATRIX);
	float water_depth=(raw>.0001 && raw<.9999) ? clamp(sea_world.y-bed.y,0.0,12.0) : 12.0;
	float absorption=1.0-exp(-water_depth*.88);
	vec3 sea=mix(vec3(.165,.49,.45),vec3(.023,.138,.218),absorption);
	vec3 horizon=mix(vec3(.25,.45,.61),vec3(.10,.16,.27),night);
	horizon=mix(horizon,vec3(.29,.37,.45),storminess*.48);
	float crest=smoothstep(.57,.86,sin(a)*.67+sin(b)*.24+sin(c)*.09);
	float lapping=smoothstep(.05,.18,water_depth)*(1.0-smoothstep(.22,.62,water_depth));
	float foam=lapping*crest*.63*near_detail;
	ALBEDO=mix(sea,horizon,re*.70);
	ALBEDO=mix(ALBEDO,vec3(.63,.77,.77),foam*(1.0-night*.57));
	ALBEDO*=mix(1.0,.48,night);
	ROUGHNESS=mix(mix(.27,.43,storminess),.68,foam);
	SPECULAR=.56;
	ALPHA=mix(.68,.985,smoothstep(0.0,1.7,water_depth));
}
