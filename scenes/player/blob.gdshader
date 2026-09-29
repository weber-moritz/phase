shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always;

uniform vec4 shell_color : source_color = vec4(0.35, 0.65, 0.9, 0.35);  // Basis-Tint + Grundtransparenz (Alpha)
uniform vec3 surface_tint : source_color = vec3(0.45, 0.8, 1.0);        // oben: helle Wasser-Oberfläche (Cyan)
uniform vec3 deep_tint : source_color = vec3(0.08, 0.22, 0.45);         // unten: tiefes Wasser (Dunkelblau)
uniform float rim_strength = 0.8;       // Fresnel: wie stark der Rand glüht (0 = aus)
uniform float ca_strength = 1.0;        // chromatische Refraktion (0 = aus)

uniform float ripple_amount = 0.02;
uniform float ripple_speed = 2.5;
uniform float detail_amount = 0.4;
uniform float refraction_strength = 1.0;
uniform float z_scale = 1.0;
uniform vec3 ring[16];
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

varying vec3 local_pos;
varying float depth_frac;   // 0 = Blob-Unterkante, 1 = Blob-Scheitel

void vertex() {
	// ── 1) Ring-Morph: KISSEN statt Zylinder ──
	float angle = atan(VERTEX.y, VERTEX.x);
	float f_index = (angle + PI) / (2.0 * PI) * 16.0;
	int i0 = int(f_index) % 16;
	int i1 = (i0 + 1) % 16;
	float blend = fract(f_index);
	vec2 target_xy = mix(ring[i0].xy, ring[i1].xy, blend);

	float f = clamp(length(VERTEX.xy) * 2.0, 0.0, 1.0);
	vec2 morph_xy = target_xy * f;

	VERTEX = vec3(morph_xy, VERTEX.z * z_scale);

	local_pos = VERTEX;
	depth_frac = clamp(local_pos.y + 0.5, 0.0, 1.0);

	// ── 2) Ripples oben drauf ──
	float wave = sin(TIME * ripple_speed + VERTEX.y * 10.0) * 0.5
	           + sin(TIME * ripple_speed * 1.3 + VERTEX.z * 14.0) * 0.3
	           + sin(TIME * ripple_speed * 0.7 + (VERTEX.x + VERTEX.y) * 8.0) * 0.2;

	float detail = sin(TIME * ripple_speed * 3.1 + VERTEX.y * 42.0)
	             + sin(TIME * ripple_speed * 2.3 + (VERTEX.x - VERTEX.z) * 38.0);

	VERTEX.x += (wave + detail * detail_amount) * ripple_amount;
	VERTEX.z += (wave + detail * detail_amount) * ripple_amount * 0.6;
}

void fragment() {
	float wave = sin(TIME * ripple_speed + local_pos.y * 10.0) * 0.5
	           + sin(TIME * ripple_speed * 1.3 + local_pos.z * 14.0) * 0.3
	           + sin(TIME * ripple_speed * 0.7 + (local_pos.x + local_pos.y) * 8.0) * 0.2;

	float detail = sin(TIME * ripple_speed * 3.1 + local_pos.y * 42.0)
	             + sin(TIME * ripple_speed * 2.3 + (local_pos.x - local_pos.z) * 38.0);

	vec2 offset = vec2(wave + detail * detail_amount, (wave + detail * detail_amount) * 0.6);
	offset *= ripple_amount * 0.05 * refraction_strength;

	// ── Chromatische Refraktion: R/G/B brechen minimal unterschiedlich ──
	vec2 ca = offset * 0.5 * ca_strength;
	vec3 bg;
	bg.r = texture(screen_tex, SCREEN_UV + offset + ca).r;
	bg.g = texture(screen_tex, SCREEN_UV + offset).g;
	bg.b = texture(screen_tex, SCREEN_UV + offset - ca).b;

	// ── Normalen aus der echten (gemorphten) Form rekonstruieren ──
	// Ohne das würde der Blob mit den Kugel-Normalen vom Original-Mesh beleuchtet.
	vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (!FRONT_FACING) fn = -fn;
	NORMAL = fn;

	// ── Fresnel: Blick streift den Rand -> Rand glüht auf und wird deckender ──
	float fres = pow(1.0 - clamp(dot(fn, VIEW), 0.0, 1.0), 2.5);

	// ── Tiefen-Tint: unten dunkelblau, oben hell-cyan (Wasser-Säule) ──
	vec3 water_col = mix(deep_tint, surface_tint, depth_frac);

	ALBEDO = bg * water_col * shell_color.rgb * 1.6;
	EMISSION = water_col * fres * rim_strength;
	ALPHA = clamp(shell_color.a + fres * 0.4, 0.0, 0.95);
}