// Murs, terrains et objets d'une carte de TF2, avec la lumière précalculée par Valve.
// Le soleil du jeu ne sert ici qu'à poser les ombres des personnages par-dessus.
uniform sampler2D image : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D image2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D lumiere : filter_linear, repeat_disable, hint_default_white;
uniform bool melange2 = false; // deux textures fondues l'une dans l'autre (terrain)
uniform bool sommets = false; // lumière rangée dans la couleur des sommets (objets)
uniform float lumineux = 0.0;
uniform bool braise = false; // le canal alpha dit ce qui brille tout seul
uniform float surdebit = 4.0;
uniform float force = 1.0;
uniform float contraste = 0.72; // moins de 1 : les ombres de Valve sont éclaircies
uniform float ombre = 0.5;
uniform bool lointain = false; // le paysage autour de la carte a sa propre brume
uniform vec4 brume_lointaine : source_color = vec4(1.0);
uniform vec2 brume_bornes = vec2(0.0, 500.0);
varying vec4 teinte;
varying float distance_camera;

void vertex() {
	teinte = COLOR;
	distance_camera = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec4 c = texture(image, UV);
	if (melange2) {
		c = mix(c, texture(image2, UV), teinte.a);
	}
	vec3 l = sommets ? teinte.rgb : texture(lumiere, UV2).rgb;
	l = pow(l * l * surdebit, vec3(contraste)) * force;
	ALBEDO = c.rgb * mix(l, vec3(1.0), braise ? c.a : lumineux);
	ROUGHNESS = 1.0;
	if (lointain) {
		FOG = vec4(brume_lointaine.rgb, clamp((distance_camera - brume_bornes.x) / (brume_bornes.y - brume_bornes.x), 0.0, 1.0) * brume_lointaine.a);
	}
#ifdef DECOUPE
	ALPHA = smoothstep(0.2, 0.65, c.a); // grillages et feuillages : bords doux plutôt que pixels qui scintillent
#endif
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += vec3(mix(ombre, 1.0, ATTENUATION));
	} else {
		vec3 eclair = LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0) * 0.1;
		DIFFUSE_LIGHT += eclair / (1.0 + eclair); // un tir ou une explosion éclaire le sol sans le brûler
	}
}
