shader_type spatial;
#include "res://graphics_cloud_density.gdshaderinc"
uniform float cloud_shadow_strength = 0.0;
uniform float cloud_shadow_mist = 0.0;
uniform vec2 cloud_shadow_offset = vec2(0.0);
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float uv_scale = .3;
uniform float roughness_base = .94;
uniform float normal_strength = 0.0;
uniform bool has_roughness = false;
uniform float natural = 0.0;
uniform float snow_hold = .3;
uniform float wet = 0.0;
uniform float pools = 0.0;
uniform float rain_ripples = 0.0;
uniform sampler2D puddle_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool shelter_enabled = true;
uniform float cold = 0.0;
uniform float sea_level = 0.0;
uniform float detail = .65;
uniform bool wear_macro = false;
varying float elevation;
varying float upness;

void vertex(){
	elevation=(MODEL_MATRIX*vec4(VERTEX,1.0)).y;
	upness=normalize(MODEL_NORMAL_MATRIX*NORMAL).y;
}

void fragment(){
	// Baked UVs use world meters, including at streamed sector boundaries.
	vec2 p=UV;
	vec3 color=texture(color_map,p*uv_scale).rgb*tint.rgb;
	float grade=clamp(upness,0.0,1.0);
	float broad=sin(dot(p,vec2(.044,.091))+.9*sin(dot(p,vec2(.102,-.037))));
	float middle=sin(dot(p,vec2(-.173,.124))+broad*1.5);
	float patch=broad*.59+middle*.29;
	if (detail>.01 && natural>.1){
		// A rotated sample breaks up the conspicuous meadow texture grid.
		vec2 q=mat2(vec2(.8,.6),vec2(-.6,.8))*p;
		vec3 second=texture(color_map,q*(uv_scale*.58)+vec2(.37,.23)).rgb*tint.rgb;
		color=mix(color,second,smoothstep(-.63,.63,patch)*.56*detail);
	}
	color*=1.0+patch*(.055+natural*.19);
	if (wear_macro && natural<.10){
		float age=sin(dot(p,vec2(.061,.039))+0.26*sin(dot(p,vec2(-.071,.066))));
		color*=1.0+age*.067;
	}
	color=mix(color,color*vec3(.73,.68,.55),natural*(1.0-smoothstep(.47,.84,grade))*.48);
	float wet_bank=natural*(1.0-smoothstep(.06,.65,elevation-sea_level+patch*.22))*smoothstep(sea_level-.35,sea_level-.09,elevation);
	float roof=0.0;
	if (shelter_enabled && p.x>75.9 && p.x<77.8 && p.y>-138.9 && p.y<-132.35){
		roof=smoothstep(75.97,76.23,p.x)*(1.0-smoothstep(77.56,77.78,p.x))*
			smoothstep(-138.9,-138.54,p.y)*(1.0-smoothstep(-132.61,-132.36,p.y));
	}
	float damp=max(wet*(1.0-roof*.84),wet_bank*.82);
	color*=mix(vec3(1.0),vec3(.61,.71,.76),damp);
	// Snow clings to sheltered level ground. Dense paving and roads stay legible.
	float snow=cold*snow_hold*smoothstep(.47,.95,grade)*smoothstep(-.68,.52,patch+cold*.37);
	snow*=smoothstep(sea_level+.04,sea_level+.56,elevation);
	color=mix(color,vec3(.57,.625,.67)*(1.0+patch*.115),snow);
	float rough=has_roughness ? texture(rough_map,p*uv_scale).g : roughness_base;
	if (cloud_shadow_strength>.001){
		float projected=cloud_coverage(p*.00082+cloud_shadow_offset, cloud_shadow_mist);
		color*=1.0-cloud_shadow_strength*projected;
	}
	ALBEDO=color;
	ROUGHNESS=mix(mix(rough,mix(.45,.69,natural),damp*.78),.87,snow);
	SPECULAR=mix(.45,.38,natural);
	vec3 detail_normal=vec3(.5,.5,1.0);
	float strength=normal_strength*(1.0-snow*.65);
	if (normal_strength>.001){detail_normal=texture(normal_map,p*uv_scale).rgb;}
	if (pools>.01 && natural<.10 && damp>.07 && roof<.97){
		vec2 shapes=texture(puddle_noise,p*0.047).rg;
		float threshold=1.0-pools*.33;
		float pool=smoothstep(threshold,threshold+.075,shapes.r*.86+shapes.g*.14)*smoothstep(.975,.999,grade)*(1.0-roof)*(1.0-cold);
		if (pool>.001){
			ALBEDO*=mix(1.0,.59,pool);
			ROUGHNESS=mix(ROUGHNESS,.052,pool);
			SPECULAR=mix(SPECULAR,.67,pool);
			vec3 normal=vec3(.5,.5,1.0);
			if (rain_ripples>.01){
				vec2 tile=floor(p*.60);
				float frame=floor(mod(TIME*21.0+mod(dot(tile,vec2(13.,7.)),16.0),16.0));
				vec2 cell=vec2(mod(frame,4.0),floor(frame/4.0));
				vec2 margin=mix(vec2(.035),vec2(.965),fract(p*.60));
				normal=mix(normal,textureLod(ripple_normal,(cell+margin)*.25,0.0).rgb,rain_ripples);
			}
			detail_normal=mix(detail_normal,normal,pool);
			strength=mix(strength,.65,pool);
		}
	}
	if (strength>.001){
		NORMAL_MAP=detail_normal;
		NORMAL_MAP_DEPTH=strength;
	}
}
