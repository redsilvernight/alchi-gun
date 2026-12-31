extends Node2D

const ALERTS: Array[String] = ["enemy_sniper_aim", "enemy_gunner_aim", "enemy_shell_fall", "enemy_bomber_swell", "enemy_phantom_fade", "enemy_swift_leap", "enemy_ranged_aim", "enemy_turret_aim", "enemy_charger_windup", "enemy_charger_dash", "enemy_heal_channel", "enemy_split", "enemy_mine_arm", "enemy_brute_windup"]
const OTHERS: Array[String] = ["enemy_blast", "enemy_charger_crash", "enemy_parry", "enemy_heal_bloom", "boss_cornue_intro", "boss_cornue_sweep", "boss_cornue_peck", "boss_cornue_lob", "boss_cornue_phase", "boss_cornue_burst", "boss_cornue_death", "boss_ouroboros_intro", "boss_ouroboros_constrict", "boss_ouroboros_bite", "boss_ouroboros_spit", "boss_ouroboros_split", "boss_ouroboros_phase", "boss_ouroboros_death"]
const ZONES := 15
const STRESS_TIME := 4.0
const WINDOW := 0.1
# Le tireur local et trois coequipiers, moins forts : 2 tirs par seconde chacun, le canon a mixture le plus rapide (sans modificateur).
const TEAMMATES := 3
const TEAMMATE_SHOT_DB := -5.0
const FIRE_TICKS := 5
const SILENCE := 0.0001
const CEILING_DB := -0.9

var _failures := 0
var _captures: Dictionary[StringName, AudioEffectCapture] = {}

func _ready() -> void:
	for key in ALERTS + OTHERS:
		_check(AudioManager.preload_sfx(key), "son present : %s" % key)
	for key: String in ["impact_glace", "fire_mixture_feu", "impact_feu"]:
		_check(AudioManager._find_variants(key).size() == 3, "trois variantes : %s" % key)
	await _test_voices()
	for bus: StringName in [&"Master", AudioMix.MIXTURES_BUS, AudioMix.ALERTS_BUS]:
		var capture := AudioEffectCapture.new()
		capture.buffer_length = 1.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), capture)
		_captures[bus] = capture
	var alone := await _stress(false)
	await get_tree().create_timer(1.5).timeout
	var crowded := await _stress(true)
	var lowered: float = alone["mixtures"] - crowded["mixtures"]
	print("MESURE mixtures seules %.1f dB ; sous les alertes %.1f dB (-%.1f) ; alertes %.1f dB ; crete generale %.1f dB" % [alone["mixtures"], crowded["mixtures"], lowered, crowded["alerts"], crowded["peak"]])
	_check(lowered >= 3.0, "les mixtures baissent sous une alerte")
	_check(crowded["alerts"] >= crowded["mixtures"] + 3.0, "alertes au-dessus des mixtures")
	_check(maxf(alone["peak"], crowded["peak"]) <= CEILING_DB, "aucune saturation")
	print("RESULTAT : %s" % ("OK" if _failures == 0 else "%d echec(s)" % _failures))
	get_tree().quit(_failures)

func _test_voices() -> void:
	for type in MixtureFamilyStyle.PATHS.size():
		var style := MixtureFamilyStyle.of(type)
		for key: String in [style.fire_sfx, style.impact_sfx, style.zone_sfx, style.zone_loop_sfx]:
			if key != "":
				AudioManager.play_sfx_at(key, Vector2.ZERO)
	await get_tree().process_frame
	_check(_voices(AudioMix.MIXTURES_BUS) == AudioManager.MAX_MIXTURE_VOICES, "mixtures limitees a %d voix (%d)" % [AudioManager.MAX_MIXTURE_VOICES, _voices(AudioMix.MIXTURES_BUS)])
	for i in AudioManager.SFX_2D_POOL_SIZE:
		var player := AudioManager._take_sfx_2d_player(AudioMix.ALERTS_BUS)
		player.stream = AudioManager._load_sfx("boss_cornue_death")
		player.bus = AudioMix.ALERTS_BUS
		player.play()
	_check(_voices(AudioMix.ALERTS_BUS) == AudioManager.SFX_2D_POOL_SIZE, "les alertes prennent les voix des mixtures")
	_check(AudioManager._take_sfx_2d_player(AudioMix.MIXTURES_BUS) == null and AudioManager._take_sfx_2d_player(&"SFX") == null, "rien ne coupe une alerte")
	_check(AudioManager._take_sfx_2d_player(AudioMix.ALERTS_BUS) != null, "une alerte passe toujours")
	for player in AudioManager._sfx_2d_pool:
		player.stop()
	var loops: Array[AudioStreamPlayer2D] = []
	for key in ["status_feu_loop", "status_glace_loop", "status_poison_loop", "status_electrique_loop", "status_explosif_loop"]:
		for i in 6:
			loops.append(AudioManager.attach_loop(key, self))
	loops = loops.filter(func(loop: AudioStreamPlayer2D) -> bool: return loop != null)
	_check(loops.size() == AudioManager.MAX_LOOP_VOICES, "boucles limitees a %d en tout" % AudioManager.MAX_LOOP_VOICES)
	for loop in loops:
		loop.free()

func _voices(bus: StringName) -> int:
	return AudioManager._sfx_2d_pool.filter(func(player: AudioStreamPlayer2D) -> bool: return player.playing and player.bus == bus).size()

## Joue les sons de 15 zones et des tirs du heros, puis en plus ceux de 40 ennemis ; renvoie les niveaux medians.
func _stress(has_enemies: bool) -> Dictionary:
	for capture: AudioEffectCapture in _captures.values():
		capture.clear_buffer()
	var levels := {&"Master": [], AudioMix.MIXTURES_BUS: [], AudioMix.ALERTS_BUS: []}
	var peak := 0.0
	var loops: Array[AudioStreamPlayer2D] = []
	for type in ZONES:
		var status_key := MixtureFamilyStyle.of(type % 8).status_loop_sfx
		if status_key != "":
			loops.append(AudioManager.attach_loop(status_key, self))
	for tick in int(STRESS_TIME / WINDOW):
		if tick % FIRE_TICKS == 0:
			AudioManager.play_sfx(MixtureFamilyStyle.of(tick % 8).fire_sfx)
		for teammate in TEAMMATES:
			if tick % FIRE_TICKS == teammate + 1:
				AudioManager.play_sfx_at(MixtureFamilyStyle.of((tick + teammate) % 8).fire_sfx, Vector2(teammate * 90.0, 60.0), TEAMMATE_SHOT_DB)
		for zone in ZONES:
			if (tick + zone) % 8 == 0:
				var style := MixtureFamilyStyle.of(zone % 8)
				for key: String in [style.impact_sfx, style.zone_sfx, style.zone_loop_sfx]:
					if key != "":
						AudioManager.play_sfx_at(key, Vector2(zone * 20.0, 0.0))
		if has_enemies:
			AudioManager.play_sfx_at(ALERTS[tick % ALERTS.size()], Vector2(120.0, 0.0))
			if tick % 5 == 0:
				AudioManager.play_sfx_at("enemy_blast", Vector2(-160.0, 0.0))
		await get_tree().create_timer(WINDOW).timeout
		for bus: StringName in _captures:
			var frames := _captures[bus].get_buffer(_captures[bus].get_frames_available())
			var energy := 0.0
			for frame in frames:
				energy += frame.length_squared() * 0.5
				if bus == &"Master":
					peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
			levels[bus].append(linear_to_db(maxf(sqrt(energy / maxi(frames.size(), 1)), SILENCE)))
	for loop in loops:
		if loop != null:
			loop.queue_free()
	return {"mixtures": _median(levels[AudioMix.MIXTURES_BUS]), "alerts": _median(levels[AudioMix.ALERTS_BUS]), "peak": linear_to_db(maxf(peak, SILENCE))}

func _median(values: Array) -> float:
	values.sort()
	return values[values.size() / 2]

func _check(is_valid: bool, label: String) -> void:
	print("%s %s" % ["OK   " if is_valid else "ECHEC", label])
	if not is_valid:
		_failures += 1
