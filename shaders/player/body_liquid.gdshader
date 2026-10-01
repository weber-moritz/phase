shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always;

// STYLIZED WATER: dunkel-milchiger Körper, WEISS nur dort, wo die
// Wellenberge hoch sind (Kamm-Highlights = Gischt) + ein dünner, stabiler
// Silhouetten-Rand. KEINE Normalen-basierten Highlights mehr – die
// flackern auf dem verformten Mesh (Zebra-Effekt).

uniform vec4 water_color : source_color = vec4(0.10, 0.12, 0.16, 0.88); // milchig-dunkel, fast opak
uniform float rim_strength = 1.0;     // Helligkeit von Kamm + Silhouette
uniform float ripple_amount = 0.02;
uniform float ripple_speed = 2.5;
uniform float detail_amount = 0.3;
uniform float z_scale = 1.0;
uniform vec3 ring[16];

varying float wave_v;       // Wellen-Intensität (skaliert mit ripple_amount)
varying float radial_frac;  // 0 = Mitte .. 1 = Silhouetten-Rand

void vertex() {
    // ── Ring-Morph (unverändert) ──
    float angle = atan(VERTEX.y, VERTEX.x);
    float f_index = (angle + PI) / (2.0 * PI) * 16.0;
    int i0 = int(f_index) % 16;
    int i1 = (i0 + 1) % 16;
    float blend = fract(f_index);
    vec2 target_xy = mix(ring[i0].xy, ring[i1].xy, blend);

    radial_frac = clamp(length(VERTEX.xy) * 2.0, 0.0, 1.0);
    // ZYLINDER-PROFIL: f^0.4 drückt fast das ganze Mesh an die Ring-
    // Silhouette (statt nur den Äquator) – der Ring formt den GESAMTEN
    // Körper, vorne bleibt eine sanft gerundete Nase.
    float f_cyl = pow(radial_frac, 0.4);
    VERTEX = vec3(target_xy * f_cyl, VERTEX.z * z_scale);

    // ── Wellen (unverändert) ──
    float wave = sin(TIME * ripple_speed + VERTEX.y * 10.0) * 0.5
               + sin(TIME * ripple_speed * 1.3 + VERTEX.z * 14.0) * 0.3
               + sin(TIME * ripple_speed * 0.7 + (VERTEX.x + VERTEX.y) * 8.0) * 0.2;

    float detail = sin(TIME * ripple_speed * 3.1 + VERTEX.y * 42.0)
                 + sin(TIME * ripple_speed * 2.3 + (VERTEX.x - VERTEX.z) * 38.0);

    float amp = wave + detail * detail_amount;
    VERTEX.x += amp * ripple_amount;
    VERTEX.z += amp * ripple_amount * 0.6;

    // Wellen-Intensität für die Kamm-Highlights:
    // in Ruhe fast 0, bei Bewegung groß (ripple_amount steigt mit Speed).
    wave_v = amp * ripple_amount / 0.03;
}

void fragment() {
    // WEISS aus zwei stabilen Signalen (kein Normalen-Zebra):
    float crest = smoothstep(0.50, 0.85, wave_v);       // hohe Wellenberge = Gischt
    float edge = smoothstep(0.88, 1.00, radial_frac);    // dünner Silhouetten-Rand
    if (!FRONT_FACING) edge *= 0.3;                     // Rückwand nur ein Hauch

    // WELLENTÄLER: dunkler Tinten-Ton, Rest-Transparenz nur ein Hauch.
    float trough = 1.0 - smoothstep(-0.65, -0.35, wave_v);

    float white = max(crest, edge);

    // Körper: milchige Basis, Täler noch mal dunkler, Kämm + Rand weiß.
    vec3 body_col = mix(water_color.rgb, vec3(0.01, 0.015, 0.02), trough);
    ALBEDO = mix(body_col, vec3(1.0), white);
    EMISSION = vec3(1.0) * white * rim_strength * 0.55;   // Gischt dezenter
    ALPHA = clamp(water_color.a + trough * 0.15 + white * 0.20, 0.0, 0.95);
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
}