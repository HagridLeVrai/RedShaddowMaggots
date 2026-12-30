shader_type spatial;
render_mode cull_back;
// Reprend l'éclairage de Team Fortress 2 : demi-Lambert, dégradé officiel ($lightwarptexture),
// reflet doux ($phong) et liseré venu du haut ($rimlight). Les textures ne sont pas modifiées.
uniform sampler2D image : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D degrade : source_color, filter_linear, repeat_disable, hint_default_white;
uniform bool a_degrade = false;
uniform float phong = 0.3;
uniform float exposant = 20.0;
uniform float lisere = 1.0;
uniform float lumineux = 0.0;
uniform bool braise = false; // le canal alpha de la texture dit ce qui brille tout seul
uniform bool decoupe = false;
uniform vec4 lueur : source_color = vec4(1.0, 1.0, 1.0, 0.0); // alpha = force
uniform float fondu : hint_range(0.0, 1.0) = 0.0; // 1 = invisible
uniform float appoint = 0.16; // lumière douce venue de la caméra : un personnage à contre-jour reste lisible
uniform vec4 repeint : source_color = vec4(0.0); // alpha > 0 : les parties vivement colorées (rouge ou bleu d'équipe) prennent cette teinte
uniform vec4 plumage : source_color = vec4(0.0); // alpha > 0 : les parties claires et grises prennent cette teinte
uniform float dorure : hint_range(0.0, 1.0) = 0.0; // 1 = tout en or massif, comme les statues de TF2
varying vec3 vers_haut;

void vertex() {
	vers_haut = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

float trame(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}

void fragment() {
	if (fondu > 0.0 && trame(FRAGCOORD.xy) < fondu) {
		discard;
	}
	vec4 c = texture(image, UV);
	if (decoupe && c.a < 0.5) {
		discard;
	}
	if (repeint.a > 0.0) {
		float fort = max(c.r, max(c.g, c.b));
		float vif = (fort - min(c.r, min(c.g, c.b))) / max(fort, 0.001);
		c.rgb = mix(c.rgb, repeint.rgb * clamp(pow(fort * 2.3, 1.8), 0.0, 1.1), smoothstep(0.45, 0.7, vif) * repeint.a);
	}
	if (plumage.a > 0.0) {
		float clair = max(c.r, max(c.g, c.b));
		float terne = 1.0 - (clair - min(c.r, min(c.g, c.b))) / max(clair, 0.001);
		c.rgb = mix(c.rgb, c.rgb * plumage.rgb, smoothstep(0.4, 0.75, terne) * smoothstep(0.1, 0.4, clair) * plumage.a);
	}
	if (dorure > 0.0) {
		float relief = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		vec3 r = reflect(-VIEW, NORMAL);
		float eclat = smoothstep(0.15, 0.9, 0.5 + 0.5 * dot(r, vers_haut));
		vec3 or_massif = mix(vec3(0.5, 0.27, 0.03), vec3(1.0, 0.76, 0.2), clamp(sqrt(relief) * 1.25 - 0.05, 0.0, 1.0)) * mix(0.75, 1.5, eclat);
		c.rgb = mix(c.rgb, or_massif, dorure);
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float bord = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float haut = clamp(dot(NORMAL, vers_haut), 0.0, 1.0);
	float face = clamp(dot(NORMAL, VIEW) * 0.6 + 0.4, 0.0, 1.0);
	EMISSION = c.rgb * ((braise ? c.a : lumineux) + appoint * face) + vec3(0.55, 0.6, 0.7) * bord * haut * lisere * 0.35 + lueur.rgb * lueur.a * (0.3 + bord * 2.0);
}

void light() {
	float d = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	d = mix(d * 0.45, d, ATTENUATION); // l'ombre portée fait glisser vers le côté sombre du dégradé
	vec3 rampe = a_degrade ? texture(degrade, vec2(clamp(d, 0.01, 0.99), 0.5)).rgb * 1.6 : vec3(smoothstep(0.2, 0.9, d));
	DIFFUSE_LIGHT += rampe * LIGHT_COLOR / PI;
	vec3 r = reflect(-LIGHT, NORMAL);
	float s = pow(clamp(dot(r, VIEW), 0.0, 1.0), max(exposant, 1.0));
	float f = mix(0.3, 1.0, pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0));
	SPECULAR_LIGHT += s * f * phong * 0.35 * ATTENUATION * LIGHT_COLOR / PI;
}
