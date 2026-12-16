shader_type spatial;
// GPU grass field. Each instance is a clump on a fixed grid offset; the grid is
// snapped to the camera, so clumps keep their world cell (and look) as it moves.
// Heights come from the baked terrain grid, density from the baked cover mask
// (roads, verges, buildings, sand, rock and steep ground carved out).
render_mode world_vertex_coords, cull_disabled, depth_draw_opaque;

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D mask_map : filter_linear, repeat_disable;
uniform vec2 map_min;
uniform vec2 map_size;
uniform vec3 center;
uniform float spacing=.3;
uniform float inner=0.0;
uniform float outer=36.0;
uniform float blade_scale=1.0;
uniform float wind=.22;
uniform float wet : hint_range(0.0,1.0)=0.0;

varying float v_tip;
varying float v_hue;
varying float v_dry;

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

void vertex(){
	vec3 origin=MODEL_MATRIX[3].xyz;
	vec3 local=VERTEX-origin;
	// Tiles are snapped to whole cells, so the instance origin is a stable world cell.
	vec2 cell=origin.xz;
	vec2 id=floor(cell/spacing+.5);
	float h1=hash(id);
	float h2=hash(id+17.31);
	float h3=hash(id+41.17);
	vec2 xz=cell+(vec2(h1,h2)-.5)*spacing*.95;
	vec2 uv=(xz-map_min)/map_size;
	float ground=textureLod(height_map,uv,0.0).r;
	vec2 m=textureLod(mask_map,uv,0.0).rg;
	float d=distance(xz,center.xz);
	float fade=smoothstep(inner,inner+6.0,d)*(1.0-smoothstep(outer*.72,outer,d));
	// Patchy meadow: density follows the mask and a soft noise field.
	float field=noise(xz*.045)*.6+noise(xz*.21)*.4;
	float density=m.r*mix(.6,1.0,smoothstep(.18,.42,field));
	float keep=step(h3,density)*fade;
	float tall=(.55+h2*.75)*(.55+m.g*.65)*(.75+field*.5)*blade_scale;
	float a=h1*6.2832;
	mat2 rot=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
	local.xz=rot*local.xz;
	local*=vec3(1.0,tall,1.0)*keep;
	// Wind: slow gusts rolling across the field plus a quick flutter, bending the tip most.
	float t=TIME;
	float gust=noise(xz*.035+vec2(t*.35,t*.21));
	float flutter=sin(t*3.1+xz.x*1.3+xz.y*.9)*.18;
	float bend=(gust*.9+flutter)*wind*(1.0-wet*.4);
	float hy=max(local.y,0.0);
	local.xz+=vec2(.78,.62)*bend*hy*hy*2.2;
	local.y-=abs(bend)*hy*hy*.6;
	VERTEX=vec3(xz.x,ground-.04,xz.y)+local;
	vec3 n=NORMAL;
	n.xz=rot*n.xz;
	NORMAL=normalize(mix(n,vec3(0.0,1.0,0.0),.62));
	v_tip=UV.y;
	v_hue=h2;
	v_dry=smoothstep(.45,.85,noise(xz*.012)+h1*.15);
}

void fragment(){
	vec3 root=vec3(.055,.085,.028);
	vec3 lush=vec3(.19,.29,.075);
	vec3 dry=vec3(.42,.40,.20);
	vec3 tip=mix(lush,dry,v_dry*.8);
	tip=mix(tip,tip*vec3(1.18,1.1,.8),v_hue*.5);
	vec3 col=mix(root,tip,smoothstep(0.0,.85,v_tip));
	col*=.86+v_hue*.28;
	ALBEDO=col*(1.0-wet*.15);
	ROUGHNESS=mix(.78,.45,wet);
	SPECULAR=.32;
	AO=mix(.35,1.0,smoothstep(0.0,.6,v_tip));
	AO_LIGHT_AFFECT=.5;
	BACKLIGHT=vec3(.30,.36,.12)*v_tip;
}
