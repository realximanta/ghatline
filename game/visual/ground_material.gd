extends RefCounted
## One opaque material shared by streamed cells. UV2.x is the surface ID;
## zero leaves traffic paint, water, and other existing authored colours intact.
const SHADER := preload("res://visual/ground.gdshader")
const TILE := preload("res://visual/surface_tile.png")

static func make() -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = SHADER
	result.set_shader_parameter("surface_field", TILE)
	return result
