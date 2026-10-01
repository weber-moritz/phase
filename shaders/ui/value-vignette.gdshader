shader_type canvas_item;

## Weiche Vignette: Farbeinstich am Bildschirmrand, Stärke = intensity.
## Alles regelt das value_vignette.gd per Shader-Parameter.

uniform vec4 edge_color : source_color = vec4(0.35, 0.28, 0.12, 0.6);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float softness : hint_range(0.1, 0.8) = 0.45;

void fragment() {
	// Distanz zur Bildmitte: 0 = Mitte, ~1 = Ecken
	float d = distance(UV, vec2(0.5)) * 1.414;
	// Weicher Übergang: beginnt bei (1 - softness), endet am Rand
	float v = smoothstep(1.0 - softness, 1.0, d);
	// Transparent in der Mitte, Rand färbt nach
	COLOR = vec4(edge_color.rgb, edge_color.a * v * intensity);
}