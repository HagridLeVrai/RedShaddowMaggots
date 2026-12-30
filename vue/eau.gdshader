shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled, unshaded;
// Eau simple : couleur des profondeurs, reflet du ciel et vaguelettes.
uniform vec4 fond : source_color = vec4(0.10, 0.17, 0.16, 1.0);
uniform vec4 reflet : source_color = vec4(0.62, 0.72, 0.76, 1.0);
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = place.xz;
	float v = sin(p.x * 1.7 + TIME * 0.9) * sin(p.y * 2.1 - TIME * 0.7) + 0.5 * sin(p.x * 4.3 - p.y * 3.1 + TIME * 1.6);
	float bord = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = mix(fond.rgb, reflet.rgb, clamp(bord * 0.75 + v * 0.05, 0.0, 1.0));
	ALPHA = 0.88;
}
