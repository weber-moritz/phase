shader_type spatial;

uniform vec3 color_deep : source_color = vec3(0.8, 0.90, 0.85);   // fast weiß
uniform vec3 color_glow : source_color = vec3(0.7, 0.9, 0.8);   // nur noch Hauch-Tint
uniform float wave_strength = 0.02;
uniform float wave_speed = 1.5;
uniform float wave_scale = 8.0;
uniform float glow_strength = 0.5;    // Szene ist schwarz → das hier IST die Helligkeit

varying float wobble;

void vertex() {
    float t = TIME * wave_speed;
    float w = (sin(VERTEX.x * wave_scale + t)
             + sin(VERTEX.y * wave_scale * 1.7 + t * 1.3)
             + sin(VERTEX.z * wave_scale * 1.3 + t * 0.7)) / 3.0;
    wobble = w;
    VERTEX += normalize(VERTEX + vec3(0.0001)) * w * wave_strength;
}

void fragment() {
    float m = 0.5 + wobble * 0.5;
    ALBEDO = mix(color_deep, color_glow, m * 0.25);
    float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
    // Emission: Basis ist das FAST-WEISS, Grün nur als Hauch obendrauf
    vec3 emit_col = mix(color_deep, color_glow, 0.3);
    EMISSION = emit_col * (glow_strength * (0.7 + 0.3 * m) + rim * 0.08);
    ROUGHNESS = 0.2;
    SPECULAR = 0.5;
}