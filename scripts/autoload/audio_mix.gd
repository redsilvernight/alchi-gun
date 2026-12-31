class_name AudioMix
extends RefCounted

const DEFAULT_GAIN_DB: float = 0.0
const DEFAULT_PITCH_JITTER: float = 0.05
const DEFAULT_MIN_INTERVAL: float = 0.03

const MUSIC_GAIN_DB: Dictionary = {
	"cave": -5.0,
	"crypt": -6.2,
	"alchemy": -5.4,
	"hub": -6.0,
	"boss": -4.0,
}

# Mixtures est compresse des que Alerts sonne : une attaque annoncee reste au-dessus.
const ALERTS_BUS: StringName = &"Alerts"
const MIXTURES_BUS: StringName = &"Mixtures"
const MIXTURE_PREFIXES: Array[String] = ["fire_mixture", "impact_", "status_"]

const NOT_ALERT_KEYS: Array[String] = ["enemy_blast", "enemy_heal_bloom", "enemy_parry"]

const UI_KEYS: Array[String] = [
	"ui_click", "ui_hover", "ui_toggle", "ui_error", "station_open",
]

const SFX_GAIN_DB: Dictionary = {
	"fire_water": 1.0,
	"fire_mixture": 1.0,
	"weapon_empty": -3.0,
	"dash": -2.0,

	"hit": 2.0,
	"death": 3.0,
	"low_health": -1.0,

	"hit_enemy": -2.0,
	"impact_water": 2.0,
	"impact_mixture": 0.0,
	"fire_mixture_feu": -3.5,
	"impact_feu": -5.2,
	"status_feu_loop": -8.5,
	"vial_break": -4.0,

	"impact_area_explosif": -4.5,
	"impact_area_electrique": -3.5,
	"impact_area_feu": -4.0,
	"impact_area_glace": -2.5,
	"impact_area_poison": -3.0,
	"impact_area_electrique_bolt": -5.5,
	"impact_area_glace_grip": -7.0,
	"impact_area_electrique_loop": -7.5,
	"impact_area_feu_loop": -8.0,
	"impact_area_poison_loop": -8.5,

	"enemy_attack_melee": -6.0,
	"enemy_attack_ranged": -5.2,
	"enemy_attack_ranged_gunner": -5.4,
	"enemy_attack_ranged_sniper": -5.4,
	"enemy_attack_ranged_turret": -5.7,
	"enemy_attack_ranged_artillery": -6.0,
	"boss_attack_ranged": -3.0,
	"enemy_brute_windup": 1.0,
	"enemy_brute_slam": -2.5,
	"creature_shatter": -5.5,
	"boss_athanor_intro": 1.0,
	"boss_athanor_charge": 1.0,
	"boss_athanor_impact": -3.0,
	"boss_athanor_spit": -2.0,
	"boss_athanor_phase": 0.5,
	"boss_athanor_death": 1.0,

	"cry_melee_base": -11.0,
	"cry_melee_brute": -11.0,
	"cry_melee_swarm": -11.0,
	"cry_melee_splitter": -11.0,
	"cry_melee_splitter_shard": -12.0,
	"cry_ranged_base": -11.0,
	"cry_ranged_gunner": -11.0,
	"cry_ranged_sniper": -11.0,
	"cry_erratic_base": -11.0,
	"cry_erratic_bomber": -11.0,
	"cry_erratic_swift": -11.0,
	"cry_boss": 0.0,
	"mob_ambient_1": -12.0,
	"mob_ambient_2": -12.0,

	"footstep_alchemy": -10.0,
	"footstep_cave": -10.0,
	"footstep_crypt": -10.0,

	"door_open": -7.0,
	"door_close": -7.0,
	"chest_open": -3.0,
	"station_open": 0.0,
	"pickup_currency": -4.0,
	"pickup_ingredient": 2.0,
	"weapon_equip": -3.0,
	"craft_success": -5.0,

	"boss_phase": 2.0,
	"boss_death": 2.0,
	"floor_advance": 0.0,
	"room_clear": 0.0,

	"ui_click": -4.0,
	"ui_hover": -10.0,
	"ui_toggle": -5.0,
	"ui_error": -2.0,
	"fire_mixture_glace": -4.0,
	"impact_glace": -5.0,
	"status_glace_loop": -14.0,
	"fire_mixture_poison": -4.0,
	"impact_poison": -5.5,
	"status_poison_loop": -12.5,
	"fire_mixture_electrique": -2.5,
	"impact_electrique": -4.0,
	"status_electrique_loop": -12.5,
	"fire_mixture_explosif": -4.0,
	"impact_explosif": -5.5,
	"status_explosif_loop": -9.5,
	"fire_mixture_soin": -4.0,
	"impact_soin": -5.5,
	"fire_mixture_rebond": -4.0,
	"impact_rebond": -5.5,
	"fire_mixture_attraction": -4.0,
	"impact_attraction": -5.5,
	"impact_area_attraction": -8.0,
	"impact_area_attraction_pull": -20.0,
	"boss_cornue_intro": -1.0,
	"boss_cornue_sweep": -3.0,
	"boss_cornue_peck": -3.0,
	"boss_cornue_lob": -3.0,
	"boss_cornue_phase": -1.0,
	"boss_cornue_burst": -3.0,
	"boss_cornue_death": -1.0,
	"enemy_sniper_aim": -3.0,
	"enemy_gunner_aim": 0.0,
	"enemy_shell_fall": -3.0,
	"enemy_bomber_swell": -3.0,
	"enemy_blast": -2.5,
	"enemy_phantom_fade": -3.0,
	"enemy_swift_leap": -3.0,
	"enemy_ranged_aim": -3.0,
	"enemy_turret_aim": -3.0,
	"enemy_charger_windup": -3.0,
	"enemy_charger_dash": -3.0,
	"enemy_charger_crash": -2.5,
	"enemy_parry": -3.5,
	"enemy_heal_channel": -2.5,
	"enemy_heal_bloom": -4.5,
	"enemy_split": -3.0,
	"enemy_mine_arm": -0.5,
}

const SFX_PITCH_JITTER: Dictionary = {
	"fire_mixture_glace": 0.05,
	"impact_glace": 0.06,
	"fire_mixture_poison": 0.05,
	"impact_poison": 0.06,
	"fire_mixture_electrique": 0.05,
	"impact_electrique": 0.06,
	"fire_mixture_explosif": 0.05,
	"impact_explosif": 0.06,
	"fire_mixture_soin": 0.02,
	"impact_soin": 0.02,
	"fire_mixture_rebond": 0.05,
	"impact_rebond": 0.06,
	"fire_mixture_attraction": 0.05,
	"impact_attraction": 0.06,
	"boss_cornue_intro": 0.0,
	"boss_cornue_phase": 0.0,
	"boss_cornue_death": 0.0,
	"fire_water": 0.07,
	"fire_mixture": 0.07,
	"footstep_alchemy": 0.10,
	"footstep_cave": 0.10,
	"footstep_crypt": 0.10,
	"hit": 0.08,
	"hit_enemy": 0.08,
	"impact_water": 0.08,
	"impact_mixture": 0.08,
	"fire_mixture_feu": 0.07,
	"impact_feu": 0.08,
	"status_feu_loop": 0.08,
	"impact_area_explosif": 0.05,
	"impact_area_electrique": 0.08,
	"impact_area_feu": 0.07,
	"impact_area_glace": 0.06,
	"impact_area_poison": 0.07,
	"impact_area_electrique_bolt": 0.13,
	"impact_area_glace_grip": 0.10,
	"impact_area_electrique_loop": 0.12,
	"impact_area_feu_loop": 0.11,
	"impact_area_poison_loop": 0.11,
	"dash": 0.06,
	"enemy_attack_melee": 0.06,
	"enemy_attack_ranged": 0.06,
	"enemy_attack_ranged_gunner": 0.06,
	"enemy_attack_ranged_sniper": 0.06,
	"enemy_attack_ranged_turret": 0.06,
	"enemy_attack_ranged_artillery": 0.06,
	"boss_attack_ranged": 0.04,
	"enemy_brute_windup": 0.08,
	"enemy_brute_slam": 0.07,
	"creature_shatter": 0.10,
	"boss_athanor_charge": 0.03,
	"boss_athanor_impact": 0.04,
	"boss_athanor_spit": 0.06,
	"boss_athanor_intro": 0.0,
	"boss_athanor_phase": 0.0,
	"boss_athanor_death": 0.0,
	"cry_melee_base": 0.09,
	"cry_melee_brute": 0.09,
	"cry_melee_swarm": 0.09,
	"cry_melee_splitter": 0.09,
	"cry_melee_splitter_shard": 0.11,
	"cry_ranged_base": 0.09,
	"cry_ranged_gunner": 0.09,
	"cry_ranged_sniper": 0.09,
	"cry_erratic_base": 0.09,
	"cry_erratic_bomber": 0.09,
	"cry_erratic_swift": 0.09,
	"mob_ambient_1": 0.09,
	"mob_ambient_2": 0.09,
	"vial_break": 0.07,
	"pickup_currency": 0.04,
	"pickup_ingredient": 0.06,

	"ui_click": 0.0,
	"ui_hover": 0.0,
	"ui_toggle": 0.0,
	"ui_error": 0.0,
	"room_clear": 0.0,
	"craft_success": 0.0,
	"boss_phase": 0.0,
	"boss_death": 0.0,
	"floor_advance": 0.0,
	"low_health": 0.0,
	"death": 0.0,
	"cry_boss": 0.0,
}

const SFX_MIN_INTERVAL: Dictionary = {
	"impact_glace": 0.045,
	"impact_poison": 0.045,
	"impact_electrique": 0.045,
	"impact_explosif": 0.045,
	"impact_soin": 0.045,
	"impact_rebond": 0.045,
	"impact_attraction": 0.045,
	"impact_area_attraction": 0.07,
	"impact_area_attraction_pull": 0.4,
	"enemy_sniper_aim": 0.1,
	"enemy_gunner_aim": 0.1,
	"enemy_shell_fall": 0.1,
	"enemy_bomber_swell": 0.12,
	"enemy_blast": 0.07,
	"enemy_phantom_fade": 0.12,
	"enemy_swift_leap": 0.07,
	"enemy_ranged_aim": 0.1,
	"enemy_turret_aim": 0.1,
	"enemy_charger_windup": 0.1,
	"enemy_charger_dash": 0.1,
	"enemy_charger_crash": 0.07,
	"enemy_parry": 0.06,
	"enemy_heal_channel": 0.15,
	"enemy_heal_bloom": 0.1,
	"enemy_split": 0.1,
	"enemy_mine_arm": 0.05,
	"cry_melee_base": 0.35,
	"cry_melee_brute": 0.35,
	"cry_melee_swarm": 0.35,
	"cry_melee_splitter": 0.35,
	"cry_melee_splitter_shard": 0.45,
	"cry_ranged_base": 0.35,
	"cry_ranged_gunner": 0.35,
	"cry_ranged_sniper": 0.35,
	"cry_erratic_base": 0.35,
	"cry_erratic_bomber": 0.35,
	"cry_erratic_swift": 0.35,
	"mob_ambient_1": 0.35,
	"mob_ambient_2": 0.35,
	"hit": 0.08,
	"hit_enemy": 0.05,
	"impact_water": 0.045,
	"impact_mixture": 0.045,
	"impact_feu": 0.045,
	"enemy_brute_windup": 0.12,
	"enemy_brute_slam": 0.07,
	"creature_shatter": 0.05,
	"impact_area_explosif": 0.07,
	"impact_area_electrique": 0.07,
	"impact_area_feu": 0.07,
	"impact_area_glace": 0.07,
	"impact_area_poison": 0.07,
	"impact_area_electrique_bolt": 0.09,
	"impact_area_glace_grip": 0.25,
	"impact_area_electrique_loop": 0.40,
	"impact_area_feu_loop": 0.40,
	"impact_area_poison_loop": 0.55,
	"footstep_alchemy": 0.09,
	"footstep_cave": 0.09,
	"footstep_crypt": 0.09,
	"enemy_attack_melee": 0.05,
	"enemy_attack_ranged": 0.05,
	"enemy_attack_ranged_gunner": 0.05,
	"enemy_attack_ranged_sniper": 0.05,
	"enemy_attack_ranged_turret": 0.05,
	"enemy_attack_ranged_artillery": 0.05,
	"low_health": 1.0,
	"room_clear": 1.0,
}

const DUCK_KEYS: Dictionary = {
	"boss_cornue_intro": -7.0,
	"boss_cornue_phase": -7.0,
	"boss_cornue_death": -9.0,
	"boss_phase": -7.0,
	"boss_athanor_intro": -7.0,
	"boss_athanor_phase": -7.0,
	"boss_athanor_death": -9.0,
	"boss_death": -9.0,
	"room_clear": -6.0,
	"floor_advance": -6.0,
	"death": -9.0,
	"craft_success": -4.0,
}


static func gain_db(key: String) -> float:
	return SFX_GAIN_DB.get(key, DEFAULT_GAIN_DB)


static func music_gain_db(key: String) -> float:
	return MUSIC_GAIN_DB.get(key, DEFAULT_GAIN_DB)


static func pitch_jitter(key: String) -> float:
	return SFX_PITCH_JITTER.get(key, DEFAULT_PITCH_JITTER)


static func min_interval(key: String) -> float:
	return SFX_MIN_INTERVAL.get(key, DEFAULT_MIN_INTERVAL)


static func duck_db(key: String) -> float:
	return DUCK_KEYS.get(key, 0.0)


static func bus_for(key: String) -> StringName:
	if key in UI_KEYS:
		return &"UI"
	if (key.begins_with("enemy_") or key.begins_with("boss_")) and not key in NOT_ALERT_KEYS:
		return ALERTS_BUS
	if key != "impact_water" and MIXTURE_PREFIXES.any(func(prefix: String) -> bool: return key.begins_with(prefix)):
		return MIXTURES_BUS
	return &"SFX"
