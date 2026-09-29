shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always;

uniform vec4 gas_color : source_color = vec4(1.0, 1.0, 1.0, 0.5); // reines Weiß + Basis-Dichte
uniform float density = 1.0;     // >1 = gequetscht = dicker (Controller setzt das)
uniform float ripple_amount = 0.04;
uniform float ripple_speed = 1.0;
uniform float z_scale = 1.0;
uniform vec3 ring[16];

varying float radial_frac;   // 0 = Mitte (dick) .. 1 = Rand (dünn)

void vertex() {
	// ── Ring-Morph (Kissen) – gleiche Technik wie der Wasser-Shader ──
	float angle = atan(VERTEX.y, VERTEX.x);
	float f_index = (angle + PI) / (2.0 * PI) * 16.0;
	int i0 = int(f_index) % 16;
	int i1 = (i0 + 1) % 16;
	float blend = fract(f_index);
	vec2 target_xy = mix(ring[i0].xy, ring[i1].xy, blend);

	float f = clamp(length(VERTEX.xy) * 2.0, 0.0, 1.0);
	radial_frac = f;
	VERTEX = vec3(target_xy * f, VERTEX.z * z_scale);

	// ── Große, langsame Schwallwellen – Wasser-Stil, aber in Zeitlupe ──
	float wave = sin(TIME * ripple_speed * 0.6 + VERTEX.y * 2.5) * 0.5
	           + sin(TIME * ripple_speed * 0.8 + VERTEX.z * 3.0) * 0.3
	           + sin(TIME * ripple_speed * 0.45 + (VERTEX.x + VERTEX.y) * 2.2) * 0.2;

	// Feine Auflage wie beim Wasser, nur dezent (kein Gezappel)
	float detail = sin(TIME * ripple_speed * 1.1 + VERTEX.y * 12.0)
	             + sin(TIME * ripple_speed * 0.9 + (VERTEX.x - VERTEX.z) * 10.0);

	VERTEX.x += (wave + detail * 0.25) * ripple_amount;
	VERTEX.z += (wave + detail * 0.25) * ripple_amount * 0.6;

	// ── Analytische Radial-Normale (Review-Merge #1): glatt statt Pixel-Facetten ──
	NORMAL = normalize(VERTEX);
}

void fragment() {
	vec3 fn = NORMAL;
	if (!FRONT_FACING) fn = -fn;
	float fres = pow(1.0 - clamp(dot(fn, VIEW), 0.0, 1.0), 2.0);

	// ── FOG-ALPHA: Mitte dicht-milchig, Ränder weich ausnebelnd.
	float thick = sqrt(1.0 - radial_frac * radial_frac);
	ALPHA = clamp(gas_color.a * density * thick + fres * 0.12, 0.0, 0.95);

	// ── Dampf-Look: selbstleuchtend, kaum Diffus-Shading. Die MITTE braucht
	// hohen Grund-Glanz (da ist Fresnel ~0), sonst liest sie sich grau-rauh.
	ALBEDO = gas_color.rgb * 0.3;
	EMISSION = gas_color.rgb * (0.65 + fres * 0.3);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}