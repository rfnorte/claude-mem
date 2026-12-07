class_name TeamColours
extends RefCounted
## Player colours and the shared team-colour materials (one per owner, so all
## the sprites of a player batch together). The placeholder art bakes player 1's
## blue; the shader repaints it (assets/shaders/team_colour.gdshader).
## Owner 0 (nature: animals) keeps its own colours.

const SHADER: Shader = preload("res://assets/shaders/team_colour.gdshader")
## Base colour of the baked team ramp (its middle tone).
const BAKED: Color = Color("3a5fa8")
## Key threshold: blue above max(red, green) by more than this is team colour.
const KEY: float = 0.15
## Player colours by owner index (1-based); distinct hues, readable on grass.
const COLOURS: Array[Color] = [
	Color("3a5fa8"), Color("b83a32"), Color("d8b830"), Color("3a9a8a"),
	Color("8a4ab0"), Color("d87a30"), Color("e0e0e0"), Color("4a4a4a"),
]

static var _materials: Dictionary[int, ShaderMaterial] = {}


static func colour_of(owner: int) -> Color:
	if owner <= 0:
		return Color.WHITE
	return COLOURS[(owner - 1) % COLOURS.size()]


## Shared material for `owner`'s sprites; null for nature (no recolour).
static func material_for(owner: int) -> ShaderMaterial:
	if owner <= 0:
		return null
	if not _materials.has(owner):
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"team_colour", colour_of(owner))
		_materials[owner] = material
	return _materials[owner]


## CPU mirror of the shader (tests and previews).
static func recolour(texel: Color, team: Color) -> Color:
	if texel.b - maxf(texel.r, texel.g) <= KEY:
		return texel
	var scale: float = texel.b / BAKED.b
	return Color(clampf(team.r * scale, 0.0, 1.0), clampf(team.g * scale, 0.0, 1.0),
		clampf(team.b * scale, 0.0, 1.0), texel.a)
