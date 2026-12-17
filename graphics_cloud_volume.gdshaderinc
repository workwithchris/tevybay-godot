#include "res://graphics_cloud_density.gdshaderinc"

float cloud_density(vec3 p,float mistiness,vec2 drift){
	float height=clamp((p.y-1620.0)/760.0,0.0,1.0);
	vec2 q=p.xz*.00082+drift+vec2(.29,-.34)*(height-.45);
	float silhouette=cloud_coverage(q,mistiness);
	float billow=cloud_field(q*4.19+vec2(height*3.2,-height*2.4));
	float profile=smoothstep(0.0,.18,height)*(1.0-smoothstep(.52,1.0,height));
	return max(0.0,silhouette-(1.0-billow)*.59)*profile;
}

vec4 ray_clouds(vec3 origin,vec3 ray,vec3 light_dir,float mistiness,float darkness,vec2 drift){
	if(ray.y<.115){return vec4(0.0);}
	float near=max(0.0,(1620.0-origin.y)/ray.y);
	float far=min(17000.0,(2380.0-origin.y)/ray.y);
	if(far<=near){return vec4(0.0);}
	float step_length=(far-near)/26.0;
	float jitter=cloud_field(ray.xz*187.0)*.19+.40;
	vec3 ray_color=vec3(0.0);
	float transmittance=1.0;
	float warm=1.0-smoothstep(.05,.42,light_dir.y);
	float silver=pow(max(0.0,dot(light_dir,ray)),12.0)*.24;
	for(int i=0;i<26;i++){
		vec3 p=origin+ray*(near+(float(i)+jitter)*step_length);
		float rho=cloud_density(p,mistiness,drift);
		if(rho>.009){
			float lit=exp(-3.1*cloud_density(p+light_dir*424.0,mistiness,drift));
			float a=1.0-exp(-rho*step_length*.0040);
			vec3 shade=mix(vec3(.22,.30,.43),mix(vec3(.94,.95,.94),vec3(.93,.60,.37),warm*.69),lit*.82+silver);
			shade=mix(shade,shade*vec3(.26,.34,.50),darkness*.91);
			ray_color+=shade*a*transmittance;
			transmittance*=1.0-a;
			if(transmittance<.025){break;}
		}
	}
	float opacity=1.0-transmittance;
	return vec4(ray_color/max(opacity,.001),opacity*smoothstep(.115,.32,ray.y));
}
