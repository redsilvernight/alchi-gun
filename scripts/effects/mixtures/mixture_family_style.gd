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

enum Motion { RISE, FREEZE, OOZE, JUMP, BLAST, BLOOM, BOUNCE, SPIRAL }

# Vie d'une forme dressee, en images de la planche par pas de 1/16 s (-1 : absente). Sans ligne : boucle continue.
const TIMELINES: Dictionary[Motion, Array] = {
	Motion.FREEZE: [0, 1, 2, 3, 3, 3, 3, 3, 4, 5, 3, 3, 3, 3, 3, 3, 3, 4, 5, 3, 3, 3, 6, 6, 7, 7, -1, -1],
	Motion.OOZE: [0, 0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 6, 6, 7, 7, 7, -1, -1],
	Motion.JUMP: [0, 1, 1, 0, 1, 1, -1],
	Motion.BLAST: [0, 1, 0, 1, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, -1, -1, -1],
	Motion.BLOOM: [0, 1, 2, 3, 3, 4, 4, 5, 5, 4, 4, 6, 7, 7],
	Motion.BOUNCE: [0, 1, 2, 3, 4, 5, 5, 6, 7],
	Motion.SPIRAL: [0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 6, 7, -1],
}
const FRAME_COUNT: int = 8
const CLOSING_FRAME: int = 6
const RELOCATION_ANGLE: float = 2.4
const TIME_SCALES: Dictionary[Motion, float] = {Motion.RISE: 1.0, Motion.FREEZE: 0.7, Motion.OOZE: 0.5, Motion.JUMP: 1.0, Motion.BLAST: 1.0, Motion.BLOOM: 0.8, Motion.BOUNCE: 1.0, Motion.SPIRAL: 1.0}
const DENSITIES: Dictionary[Motion, float] = {Motion.RISE: 1.0, Motion.FREEZE: 0.45, Motion.OOZE: 0.6, Motion.JUMP: 0.35, Motion.BLAST: 0.5, Motion.BLOOM: 0.5, Motion.BOUNCE: 0.5, Motion.SPIRAL: 0.6}
# Part de la gravite subie par les particules lancees ; negative, elles s'envolent. Sans ligne : 1.
const WEIGHTS: Dictionary[Motion, float] = {Motion.BLOOM: -0.35, Motion.SPIRAL: 0.0}
const JUMP_RATE: float = 7.0
const SQUASH_TIME: float = 0.09
const STRETCH_TIME: float = 0.24
enum Pose { ROUND, SQUASHED, STRETCHED, LONG }

@export var palette: PackedColorArray
@export var sheet: Texture2D
@export var zone_shader: Shader
@export var motion: Motion = Motion.RISE
@export var fire_sfx: String = ""
@export var impact_sfx: String = ""
@export var status_loop_sfx: String = ""
@export var zone_sfx: String = ""
@export var zone_loop_sfx: String = ""
@export var zone_loop_interval: float = 0.6

# Image d'une forme dressee ; la phase allonge le cycle pour que les voisines se decalent apres une premiere pousse commune.
func frame_at(step: int, phase: int) -> int:
	if motion == Motion.RISE:
		return step + phase
	var timeline: Array = TIMELINES[motion]
	var index: int = posmod(step, timeline.size() + phase)
	if index >= timeline.size() or timeline[index] < 0:
		return -1
	var used: int = timeline.max() + 1
	return timeline[index] + used * ((cycle_at(step, phase) + phase) % (FRAME_COUNT / used))

func cycle_at(step: int, phase: int) -> int:
	return 0 if motion == Motion.RISE else floori(float(step) / (TIMELINES[motion].size() + phase))

func closing_frame(fade: float) -> int:
	var frame: int = CLOSING_FRAME + int(fade * 3.0)
	return frame if frame < FRAME_COUNT else -1

func paced(age: float) -> float:
	return floorf(age * JUMP_RATE) / JUMP_RATE if motion == Motion.JUMP else age * TIME_SCALES[motion]

func weight() -> float:
	return WEIGHTS.get(motion, 1.0)

# Pied d'une forme dressee : elle change de place a chaque cycle, ou glisse vers le centre si la famille aspire.
func foot_at(foot: Vector2, step: int, phase: int) -> Vector2:
	var turned: Vector2 = foot.rotated(cycle_at(step, phase) * RELOCATION_ANGLE)
	if motion != Motion.SPIRAL:
		return turned
	var ratio: float = float(posmod(step, TIMELINES[motion].size() + phase)) / (TIMELINES[motion].size() + phase)
	return turned.rotated(ratio * 1.2) * (1.0 - 0.6 * ratio)

# Image du projectile ; une bille elastique s'ecrase puis s'etire apres chaque ricochet.
func body_frame(step: int, since_bounce: float) -> int:
	if motion != Motion.BOUNCE:
		return step
	if since_bounce < SQUASH_TIME:
		return Pose.SQUASHED
	if since_bounce < STRETCH_TIME:
		return Pose.STRETCHED
	return Pose.LONG if step / 2 % 2 == 0 else Pose.ROUND

# Trajet d'une particule libre au-dessus de son point de depart.
func drift(ratio: float, index: int, foot: Vector2) -> Vector2:
	match motion:
		Motion.BLOOM:
			return Vector2(sin(ratio * TAU + index) * 14.0, -12.0 - ratio * 84.0)
		Motion.BOUNCE:
			return Vector2(0.0, -absf(cos(ratio * TAU)) * 54.0 * (1.0 - ratio))
		Motion.SPIRAL:
			return foot.rotated(ratio * 2.6) * (1.0 - ratio * ratio) - foot - Vector2(0.0, 9.0)
		Motion.FREEZE:
			return Vector2(sin(ratio * TAU + index) * 10.0, -78.0 + ratio * 66.0)
		Motion.OOZE:
			return Vector2(sin(ratio * TAU + index) * 5.0, -9.0 - ratio * 48.0)
		Motion.JUMP:
			var hop: float = floorf(ratio * 5.0) + index * 5.0
			return Vector2(sin(hop * 12.9) * 26.0, -30.0 + sin(hop * 7.3) * 24.0)
		Motion.BLAST:
			return Vector2((index % 3 - 1) * 45.0 * ratio, -12.0 - sin(ratio * PI) * 60.0)
		_:
			return Vector2(sin(ratio * TAU + index) * 7.0, -12.0 - ratio * 66.0)

# Trainee du projectile : recul de chaque bouffee selon la famille.
func trail(ratio: float, index: int) -> Vector2:
	match motion:
		Motion.FREEZE:
			return Vector2(0.0, ratio * 15.0)
		Motion.OOZE:
			return Vector2(0.0, ratio * ratio * 36.0)
		Motion.JUMP:
			return Vector2(sin(index * 12.9), sin(index * 7.3)) * 12.0
		Motion.BOUNCE:
			return Vector2.ZERO
		Motion.SPIRAL:
			return Vector2.from_angle(index * 2.4 + ratio * 4.0) * 18.0 * (1.0 - ratio)
		_:
			return Vector2(0.0, ratio * -12.0)

static func of(type: int) -> MixtureFamilyStyle:
	if type < 0 or type >= PATHS.size():
		return null
	return load(PATHS[type]) as MixtureFamilyStyle
