shader_type spatial;
// Estuary terrain. Meadow, dry soil and sand from the shipping textures, with
// triplanar granite on steep ground, a wet shoreline, distance blending against
// tiling and a surface normal built from the textures themselves.
// Vertex colour hints: r = sand cover (Palm), g = bare rock (Lighthouse),
// b = no beach (behind the Sunport quay).
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wet_sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wet : hint_range(0.0,1.0)=0.0;
varying vec3 wp;
varying vec3 wn;
varying vec3 hint;

void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wn=normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz);
	hint=COLOR.rgb;
}

float hash21(vec2 p){
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float noise(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}

float fbm(vec2 p){
	return noise(p)*.5+noise(p*2.03+7.1)*.25+noise(p*4.11+3.3)*.125+noise(p*8.2+1.7)*.0625;
}

float lum(vec3 c){return dot(c,vec3(.3,.59,.11));}

// Two scales of the same texture, rotated, faded by distance to hide repetition.
vec3 layered(sampler2D t,vec2 p,float near_scale,float far_scale,float dist){
	vec3 a=texture(t,p*near_scale).rgb;
	vec3 b=texture(t,mat2(vec2(.8,.6),vec2(-.6,.8))*p*far_scale).rgb;
	return mix(mix(a,b,.35),b,smoothstep(40.0,160.0,dist));
}

vec3 triplanar(sampler2D t,vec3 p,vec3 n,float s){
	vec3 w=pow(abs(n),vec3(4.0));
	w/=w.x+w.y+w.z;
	return texture(t,p.zy*s).rgb*w.x+texture(t,p.xz*s).rgb*w.y+texture(t,p.xy*s).rgb*w.z;
}

void fragment(){
	vec2 p=wp.xz;
	float dist=length(CAMERA_POSITION_WORLD-wp);
	float macro=fbm(p*.006);
	float patch=fbm(p*.035);
	float fine=noise(p*1.3);

	vec3 grass=layered(grass_tex,p,.30,.061,dist)*vec3(.60,.62,.46);
	// Close-up detail: a second, finer pass of the meadow map, faded out by 25 m.
	vec3 close=texture(grass_tex,mat2(vec2(.6,-.8),vec2(.8,.6))*p*1.15).rgb*vec3(.60,.62,.46);
	grass=mix(grass,mix(grass,close,.45),1.0-smoothstep(8.0,25.0,dist));
	vec3 lush=grass*vec3(.84,.96,.74);
	vec3 dry=grass*vec3(1.16,1.06,.74);
	grass=mix(lush,dry,smoothstep(.38,.72,macro));
	// Clumps and tussocks at metre scale, dry blades up close.
	float clump=noise(p*.9)*.55+noise(p*3.1)*.45;
	grass*=.80+clump*.32;
	float blade=noise(p*17.0)*noise(p*5.3);
	grass=mix(grass,grass*vec3(1.35,1.2,.78),smoothstep(.42,.62,blade)*(1.0-smoothstep(12.0,45.0,dist))*.6);
	grass=mix(grass,grass*vec3(.62,.70,.58),smoothstep(.55,.25,clump)*.35);
	grass*=.88+fine*.2;
	// Worn soil patches and darker hollows.
	vec3 soil=layered(sand_tex,p*1.7,.25,.05,dist)*vec3(.50,.43,.33);
	grass=mix(grass,soil,smoothstep(.66,.80,patch)*.65);
	grass=mix(grass,grass*vec3(.72,.82,.70),smoothstep(.30,.18,patch)*.5);

	vec3 sand=layered(sand_tex,p,.25,.047,dist)*vec3(.80,.73,.60);
	sand*=.92+noise(p*.37)*.14;

	vec3 n=normalize(wn);
	float slope=1.0-n.y;
	vec3 rock=triplanar(rock_tex,wp,n,.09)*vec3(.66,.63,.57);
	rock=mix(rock,triplanar(rock_tex,wp,n,.023)*vec3(.6,.57,.5),.4);
	rock=mix(rock,rock*vec3(.82,.90,.74),smoothstep(.2,.6,n.y)*.5);

	float shore=max(1.0-smoothstep(2.5,3.7+macro*1.6,wp.y),smoothstep(.15,.6,hint.r+(macro-.5)*.5));
	shore*=1.0-hint.b;
	float breakup=(patch-.5)*.3+(noise(p*.4)-.5)*.12;
	float rocky=max(smoothstep(.44,.62,slope+breakup),hint.g*smoothstep(3.2,5.0,wp.y));
	// Scree and soil fringe where grass gives way to rock.
	grass=mix(grass,soil*vec3(1.05,1.0,.95),smoothstep(.30,.46,slope+breakup)*.55);
	float high=smoothstep(60.0,120.0,wp.y+macro*16.0);
	vec3 heath=mix(grass,vec3(.42,.40,.31)*(.9+fine*.2),.5);

	vec3 albedo=mix(grass,heath,high);
	albedo=mix(albedo,sand,shore);
	albedo=mix(albedo,rock,rocky);

	// Wet band at the waterline with a thin pale tide mark above it.
	float waterline=1.0-smoothstep(.15,1.3,wp.y);
	float tide=smoothstep(1.1,1.35,wp.y)*(1.0-smoothstep(1.35,1.75,wp.y))*shore;
	float under=smoothstep(.2,-2.4,wp.y);
	vec3 wet_sand=layered(wet_sand_tex,p,.25,.05,dist)*vec3(.78,.74,.66);
	albedo=mix(albedo,wet_sand,waterline*shore*.85);
	albedo+=vec3(.05,.045,.035)*tide;
	albedo=mix(albedo,albedo*vec3(.48,.56,.55),under);
	float damp=clamp(max(wet*.85,waterline*shore),0.0,1.0);
	ALBEDO=albedo*(1.0-wet*.18);

	// Surface relief from the material normal maps (tangent z is up).
	float strength=1.0-smoothstep(30.0,120.0,dist)*.7;
	vec3 gn=texture(grass_normal,p*.30).rgb*2.0-1.0;
	vec3 sn=texture(sand_normal,p*.25).rgb*2.0-1.0;
	vec3 rn=texture(rock_normal,wp.xz*.09).rgb*2.0-1.0;
	vec3 tn=mix(mix(gn,sn,shore),rn,rocky);
	// Fine grass relief close to the camera.
	vec3 gn2=texture(grass_normal,mat2(vec2(.6,-.8),vec2(.8,.6))*p*1.15).rgb*2.0-1.0;
	tn=mix(tn,normalize(tn+vec3(gn2.xy,0.0)),(1.0-smoothstep(8.0,25.0,dist))*(1.0-shore)*(1.0-rocky));
	strength*=1.35;
	vec3 detail=normalize(vec3(tn.x*strength,max(tn.z,.2),-tn.y*strength));
	vec3 tx=normalize(cross(n,vec3(0,0,1)));
	vec3 tz=cross(tx,n);
	vec3 world_n=normalize(tx*detail.x+n*detail.y+tz*detail.z);
	NORMAL=normalize((VIEW_MATRIX*vec4(world_n,0.0)).xyz);

	ROUGHNESS=mix(mix(.97,.9,rocky),.28,damp*.9);
	SPECULAR=mix(.3,.5,damp);
}
