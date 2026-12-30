class_name MixtureFamilyStyle
extends Resource

const PATHS: Array[String] = [
	"res://resources/vfx/feu.tres",
	"res://resources/vfx/glace.tres",
	"res://resources/vfx/poison.tres",
	"res://resources/vfx/electrique.tres",
	"res://resources/vfx/soin.tres",
	"res://resources/vfx/explosif.tres",
	"res://resources/vfx/rebond.tres",
	"res://resources/vfx/attraction.tres",
]

@export var palette: PackedColorArray
@export var sheet: Texture2D
@export var zone_shader: Shader
@export var fire_sfx: String = ""
@export var impact_sfx: String = ""
@export var status_loop_sfx: String = ""
@export var zone_sfx: String = ""
@export var zone_loop_sfx: String = ""
@export var zone_loop_interval: float = 0.6

static func of(type: int) -> MixtureFamilyStyle:
	if type < 0 or type >= PATHS.size():
		return null
	return load(PATHS[type]) as MixtureFamilyStyle
