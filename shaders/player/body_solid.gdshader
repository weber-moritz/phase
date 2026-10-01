shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always;

// EIS im INSIDE-Stil: Grauweiß mit nur einem HINT Kälte, weiße
// Kanten-Highlights, in der TIEFE TRANSPARENZ statt Dunkelheit
// (durchsichtiger Kristallkern). Zacken bleiben, plus ganz leichte
// träge Wellen, damit das Rutschen nicht völlig starr wirkt.

uniform vec4 ice_color : source_color = vec4(0.84, 0.87, 0.92, 0.55); // Grauweiß, Farbe abgeschwächt
uniform float rim_strength = 1.0;     // weiße Kanten-Highlights
uniform float z_scale = 1.0;
uniform float spike_amount = 0.4;     // 0..1 Zacken-Wachstum (Controller)
uniform float spike_max = 0.5;        // AMPLITUDEN-KNOBB
uniform float ripple_amount = 0.012;  // leichte Schleich-Wellen
uniform float ripple_speed = 1.2;     // träge
uniform vec3 ring[16];

varying float radial_frac;   // 0 = Mitte .. 1 = Rand (für Tiefen-Transparenz)

// ── Hash + 3D Value Noise (für chaotische Zacken) ──
float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 p) {
	vec3 ip = floor(p);
	vec3 fp = fract(p);
	fp = fp * fp * (3.0 - 2.0 * fp);
	float a = hash3(ip);
	float b = hash3(ip + vec3(1.0, 0.0, 0.0));
	float c = hash3(ip + vec3(0.0, 1.0, 0.0));
	float d = hash3(ip + vec3(1.0, 1.0, 0.0));
	float e = hash3(ip + vec3(0.0, 0.0, 1.0));
	float g = hash3(ip + vec3(1.0, 0.0, 1.0));
	float h = hash3(ip + vec3(0.0, 1.0, 1.0));
	float k = hash3(ip + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(a, b, fp.x), mix(c, d, fp.x), fp.y),
	           mix(mix(e, g, fp.x), mix(h, k, fp.x), fp.y), fp.z);
}

float spike_field(vec3 dir) {
	// Ridged-Noise: 1-|noise| macht scharfe Grate, 4 Oktaven machen Chaos.
	float v = 0.0;
	float amp = 0.55;
	float freq = 4.0;
	for (int o = 0; o < 4; o++) {
		v += (1.0 - abs(vnoise(dir * freq + vec3(float(o) * 19.3)) * 2.0 - 1.0)) * amp;
		amp *= 0.5;
		freq *= 2.0;
	}
	return pow(clamp(v, 0.0, 1.0), 4.0);
}

void vertex() {
	// Radial-Richtung VOR dem Morph sichern – Zacken zeigen vom Zentrum weg.
	vec3 sdir = normalize(VERTEX);
	radial_frac = clamp(length(VERTEX.xy) * 2.0, 0.0, 1.0);

	// ── Ring-Morph – gleiche Technik wie Wasser/Gas ──
	float angle = atan(VERTEX.y, VERTEX.x);
	float f_index = (angle + PI) / (2.0 * PI) * 16.0;
	int i0 = int(f_index) % 16;
	int i1 = (i0 + 1) % 16;
	float blend = fract(f_index);
	vec2 target_xy = mix(ring[i0].xy, ring[i1].xy, blend);

	// ZYLINDER-PROFIL: f^0.4 – der Ring formt den GANZEN Körper,
	// nicht nur die Silhouetten-Kante. Vorne sanft gerundete Nase.
	float f = pow(clamp(length(VERTEX.xy) * 2.0, 0.0, 1.0), 0.4);
	VERTEX = vec3(target_xy * f, VERTEX.z * z_scale);

	// Chaotische Eis-Zacken. KEIN TIME – starr gefroren.
	// z-Richtung gedämpft: Zacken zur Kamera machen den Blob "laiblang".
	VERTEX += sdir * spike_field(sdir) * spike_amount * spike_max * (1.0 - abs(sdir.z) * 0.7);

	// ── Leichte, träge Schleich-Wellen: kein starres Rutschen ──
	float wave = sin(TIME * ripple_speed + VERTEX.y * 6.0) * 0.6
	           + sin(TIME * ripple_speed * 0.7 + (VERTEX.x + VERTEX.z) * 5.0) * 0.4;
	VERTEX.x += wave * ripple_amount;
	VERTEX.z += wave * ripple_amount * 0.5;
}

void fragment() {
	// Flat-Facetten: pro Dreieck konstante Normale = gebrochenes Eis.
	vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (!FRONT_FACING) fn = -fn;
	float ndv = clamp(dot(fn, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.0);

	// WEISSES Kanten-Highlight (Stylized-Cartoon-Rim).
	float rim = smoothstep(0.62, 0.05, ndv);

	// TIEFE = TRANSPARENZ statt Schwarz: Mitte durchsichtig (Kristallkern),
	// Rand deckend. Nur der Saum trägt die Deckung.
	float depth_fade = sqrt(1.0 - radial_frac * radial_frac);   // 1 Mitte, 0 Rand
	ALPHA = clamp(ice_color.a * (1.0 - depth_fade * 0.75) + rim * 0.35 + fres * 0.15, 0.0, 0.95);

	ALBEDO = ice_color.rgb;
	EMISSION = vec3(1.0) * rim * rim_strength * 0.55 + ice_color.rgb * 0.05;
	ROUGHNESS = 0.15;
	SPECULAR = 0.6;
}