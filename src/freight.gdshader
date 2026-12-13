shader_type canvas_item;
render_mode unshaded;

// Repaint the corrugated panels and crate finishes. Keep white stencils,
// warning tape, scratches and the deep shadows of the original atlas.
varying vec3 paint;

void vertex() {
	paint = COLOR.rgb;
}

void fragment() {
	vec4 tex = texture(TEXTURE,UV);
	vec3 c = tex.rgb;
	float value = max(c.r,max(c.g,c.b));
	float chroma = value-min(c.r,min(c.g,c.b));
	float mask = smoothstep(.035,.20,chroma);
	float yellow = smoothstep(.56,.8,c.g)*smoothstep(.24,.45,c.g-c.b);
	float light = value*mix(1.03,1.58,smoothstep(.0,.18,c.b-c.r));
	vec3 color = mix(c*.82,paint*light,mask*(1.-yellow));
	COLOR = vec4(color,tex.a);
}
