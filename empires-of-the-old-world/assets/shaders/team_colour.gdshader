shader_type canvas_item;
// Team colour (ART_GUIDELINES §6, ADR-038): the placeholder art bakes the team
// colour as saturated blue; pixels whose blue clearly dominates are repainted
// with the owner's colour, keeping their brightness (the shading ramp).
// Mirror on the CPU: TeamColours.recolour() (tested).

uniform vec3 team_colour : source_color = vec3(0.227, 0.373, 0.659);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	if (texel.b - max(texel.r, texel.g) > 0.15) {
		texel.rgb = clamp(team_colour * (texel.b / 0.659), 0.0, 1.0);
	}
	COLOR = texel * tint;
}
