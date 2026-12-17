float cloud_hash(vec2 p){
	vec3 n=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	n+=dot(n,n.yzx+19.19);
	return fract((n.x+n.y)*n.z);
}
float cloud_field(vec2 p){
	vec2 c=floor(p),u=fract(p);
	u=u*u*(3.0-2.0*u);
	return mix(mix(cloud_hash(c),cloud_hash(c+vec2(1,0)),u.x),
		mix(cloud_hash(c+vec2(0,1)),cloud_hash(c+vec2(1,1)),u.x),u.y);
}
float cloud_coverage(vec2 projected,float weather_mist){
	mat2 slant=mat2(vec2(.84,.54),vec2(-.54,.84));
	float front=cloud_field(projected)*.56+cloud_field(slant*projected*2.07+vec2(8.0,14.0))*.31+cloud_field(slant*projected*4.35+vec2(-4.1,17.0))*.13;
	return smoothstep(mix(.49,.30,weather_mist),mix(.79,.71,weather_mist),front);
}
