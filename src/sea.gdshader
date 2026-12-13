shader_type canvas_item;
render_mode unshaded;

uniform bool dock = false;
varying vec2 location;

void vertex() {
	location = VERTEX;
}

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.11369,.13787));
	v += dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}

float waves(vec2 p) {
	vec2 ip = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(ip),hash(ip+vec2(1.,0.)),f.x),
			   mix(hash(ip+vec2(0.,1.)),hash(ip+1.),f.x),f.y);
}

void fragment() {
	vec2 pos = dock ? location : UV*vec2(5700.,4660.)-1250.;
	float dist = max(abs(pos.x-1600.)-1600.,abs(pos.y-1080.)-1080.);
	if (!dock && dist < 0.) {discard;}
	float t = TIME*.48;
	vec2 uv = pos*vec2(.021,.096);
	float swell = waves(uv*.26 + vec2(t*.48,t*.4));
	float chop = waves(uv + vec2(-t,swell*3.+t*.56));
	float small = waves(uv*2.7 + vec2(t*.94,-t*.72));
	float foam = smoothstep(.64,.94,swell*.2+chop*.46+small*.34);
	float reflection = pow(max(0.,cos((pos.x+32.*chop)*.022)),18.);
	vec3 sea = mix(vec3(.018,.061,.091),vec3(.087,.229,.265),swell*chop);
	sea += vec3(.22,.42,.49)*foam;
	sea += vec3(1.,.42,.07)*reflection*(.068+.79*foam);
	sea *= dock ? 1.28 : .5+.5*smoothstep(20.,78.,dist);
	COLOR = vec4(sea,1.);
}
