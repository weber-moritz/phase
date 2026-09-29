shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_always;

// GAS als ECHTES VOLUMEN: Ray-Marching durchs Innere des Blobs. Pro Fragment
// werden 10 Samples entlang der Sichtlinie gezogen und die 3D-Noise-Dichte
// akkumuliert (Beer-Lambert). Sehnen-Effekt gratis: Mitte = dicht, Rand = dünn.
// Die Hülle ist nur ein Flüstern. Reinweiß.

uniform vec4 gas_color : source_color = vec4(0.96, 0.97, 1.0, 0.9); // neutral-kühl; Alpha = Nebel-Stärke
uniform float density = 1.0;      // >1 = gequetscht = dichter (Controller setzt das)
uniform float fog_strength = 5.5; // Dichte-Multiplikator (Beer-Lambert)
uniform float ripple_amount = 0.12;
uniform float ripple_speed = 1.0;
uniform float z_scale = 1.0;
uniform vec3 ring[16];

varying vec3 fog_pos;   // lokaler Punkt nach Morph+Wellen

// ── Hash + 3D Value Noise (Iq-Stil, wie in der Godot-Community üblich) ──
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

float fog_at(vec3 p) {
	// Zwei Oktaven, träge driftend. KEIN pow-Abflachen: volle Bandbreite.
	float n1 = vnoise(p * 4.0 + vec3(0.0, 0.0, TIME * 0.15));
	float n2 = vnoise(p * 8.0 - vec3(TIME * 0.10, TIME * 0.03, 0.0));
	return clamp(n1 * 0.6 + n2 * 0.4, 0.0, 1.0);
}

void vertex() {
	// ── Ring-Morph (Kissen) – gleiche Technik wie der Wasser-Shader ──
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

	// ── Große, langsame Schwallwellen ──
	float wave = sin(TIME * ripple_speed * 0.6 + VERTEX.y * 2.5) * 0.5
	           + sin(TIME * ripple_speed * 0.8 + VERTEX.z * 3.0) * 0.3
	           + sin(TIME * ripple_speed * 0.45 + (VERTEX.x + VERTEX.y) * 2.2) * 0.2;

	float detail = sin(TIME * ripple_speed * 1.1 + VERTEX.y * 12.0)
	             + sin(TIME * ripple_speed * 0.9 + (VERTEX.x - VERTEX.z) * 10.0);

	VERTEX.x += (wave + detail * 0.25) * ripple_amount;
	VERTEX.z += (wave + detail * 0.25) * ripple_amount * 0.6;

	NORMAL = normalize(VERTEX);
	fog_pos = VERTEX;
}

void fragment() {
	// Nur die FRONT-Schale marschiert – sie deckt die ganze Silhouette ab.
	// (Die Rückwand würde nur doppelt drüberzeichnen.)
	if (FRONT_FACING) {
		// Kamera in LOKALEN Koordinaten: unser Mesh wird nie rotiert/skaliert,
		// nur translatiert -> Welt-Kamera minus Mesh-Position reicht exakt.
		vec3 cam_local = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
		vec3 ray_dir = normalize(fog_pos - cam_local);

		// Blob als Ellipsoid annähern: xy = mittlerer Ring-Radius, z = halbe Tiefe.
		float r_avg = 0.0;
		for (int i = 0; i < 16; i++) {
			r_avg += length(ring[i].xy);
		}
		r_avg /= 16.0;
		// Ellipsoid um die Wellen-Amplitude aufpolstern: die sichtbare Blase
		// wabert +-ripple_amount über die Ring-Silhouette hinaus, und der
		// Marsch muss den GANZEN sichtbaren Innenraum abdecken.
		float pad = ripple_amount * 1.5;
		vec3 half_ext = vec3(max(r_avg + pad, 0.05), max(r_avg + pad, 0.05),
		                      max(0.5 * z_scale + pad, 0.05));

		// Ray-Ellipsoid-Schnitt: Eintritt ist dieser Fragment-Punkt (fog_pos),
		// Austritt analytisch. In skaliertem Raum: |o + t*d| = 1.
		vec3 o_s = fog_pos / half_ext;
		vec3 d_s = ray_dir / half_ext;
		float a2 = dot(d_s, d_s);
		float b2 = dot(o_s, d_s);
		float c2 = dot(o_s, o_s) - 1.0;
		float disc = b2 * b2 - a2 * c2;
		float t_exit = 2.0 * half_ext.z;   // Fallback, falls der Strahl das
		if (disc > 0.0) {                  // Ellipsoid knapp verfehlt (Wellen!).
			t_exit = (-b2 + sqrt(disc)) / a2;
		}

		// ── VOLUMEN-MARSCH: 10 Samples zwischen Ein- und Austritt ──
		const int STEPS = 10;
		float t_len = max(t_exit, 0.0);
		float dt = t_len / float(STEPS);
		float acc = 0.0;
		for (int s = 0; s < STEPS; s++) {
			vec3 p = fog_pos + ray_dir * (dt * (float(s) + 0.5));
			// GRUND-DICHTE überall + Noise als Modulation: füllt die ganze
			// Blase, statt nur dort wo das Noise zufällig hoch ist.
			acc += (0.30 + 0.70 * fog_at(p)) * dt;
		}

		// Beer-Lambert: langer Weg = dicht. density (Quetschung) verstärkt.
		float vol = 1.0 - exp(-acc * fog_strength * density);

		// Hülle als Flüstern (Hauch Fresnel auf der Front-Schale).
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);

		ALPHA = clamp(vol * gas_color.a + fres * 0.10, 0.0, 0.95);
		// UNSHADED: Emission trägt jetzt die komplette Helligkeit,
		// Szenen-Licht färbt nichts mehr braun.
		ALBEDO = gas_color.rgb;
		EMISSION = gas_color.rgb * (vol * 0.75 + fres * 0.12);
	} else {
		// Rückwand: unsichtbar.
		ALPHA = 0.0;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}