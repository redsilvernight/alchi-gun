extends Node

# Usage : bash tools/tests/mixture_visual_test.sh  (une partie par famille, en parallele, et « base » : signatures et vrais tirs)
# Ordre d'affichage, corps lisibles en feu, signatures uniques, et base commune complete pour les 8 types.

const ENEMIES_DIR: String = "res://scenes/enemies/"
const SKIPPED: Array[String] = ["projectile", "boss", "mine"]
const MAX_COVER: float = 0.25
const FACE_RATIO: float = 0.4
const MIN_PITCH_GAP: float = 0.99
const STATUS_SAMPLES: int = 24
const ZONE_SAMPLES: int = 24
const ZONE_RADII: Array[float] = [100.0, 200.0]
# Corps pose autour d'une zone, a cette part du rayon.
const BODY_CASES: Array = [["enemies/enemy_melee", 0.6], ["enemies/enemy_melee", 1.0], ["enemies/enemy_melee", 1.1], ["player", 0.6]]
# Un ingredient par motif et par famille dessinee.
const COVER_CASES: Dictionary[int, Array] = {
	0: ["braise", "tison_ardent", "ecorce_brulante", "huile_enflammee"],
	1: ["eclat_cryogene", "larme_banquise", "brume_polaire", "gel_eternel"],
	2: ["venin_necrosant", "sang_hydre", "spore_pourpre", "bile_de_vitriol"],
	3: ["eclair_zeus", "nerf_foudre", "griffe_orage", "orage_captif"],
	4: ["baume_regenerant", "seve_de_vie", "nectar_ambroisie", "racine_apaisante", "rosee_bienfaisante", "coeur_phenix", "pollen_curatif", "essence_vitale"],
	5: ["grenade_artisanale", "poudre_fulminante", "noyau_instable", "charge_sismique"],
	6: ["bille_rebondissante"],
	7: ["noyau_gravitationnel"],
}
# Un corps en orbite saute : son bas peut depasser le pied controle par la zone.
const HOP_MARGIN := Vector2(0.0, 12.0)
const ALERT_HUE_GAP: float = 0.035

class Dummy extends Node2D:
	var max_lifepoint: float = 1.0
	var is_dead: bool = false
	func take_damage(_amount: float) -> void:
		pass

var _failures: int = 0
var _seen: Dictionary[String, int] = {}

func _ready() -> void:
	MixtureSignature.preload_all(self, Vector2.ZERO)
	var part: String = OS.get_cmdline_user_args()[0]
	if part == "base":
		_check_signatures()
		await _check_families()
	else:
		for id: String in COVER_CASES[int(part)]:
			_check_layers(MixtureSignature.of(int(part), PackedStringArray([id])))
		_check_zone_covers(int(part))
		_check_family_covers(int(part))
		await get_tree().process_frame
	print("VISUEL %s" % ("OK" if _failures == 0 else "ECHEC (%d)" % _failures))
	get_tree().quit(mini(_failures, 1))

func _check_signatures() -> void:
	var pairs: int = 0
	for type in MixtureFamilyStyle.PATHS.size():
		var family: Array = MixtureSignature._family(type)
		for i in family.size():
			var a := MixtureSignature.of(type, PackedStringArray([family[i].get_id()]))
			for j in i:
				var b := MixtureSignature.of(type, PackedStringArray([family[j].get_id()]))
				var label: String = "%s / %s" % [family[i].get_id(), family[j].get_id()]
				pairs += 1
				_check(a.particles != b.particles, "meme particule : %s" % label)
				_check(absf(12.0 * log(a.pitch / b.pitch) / log(2.0)) >= MIN_PITCH_GAP, "moins d'un demi-ton : %s" % label)
				_check(a.palette[8] != b.palette[8], "meme matiere : %s" % label)
				_check(_shot_pixels(a) != _shot_pixels(b), "meme projectile : %s" % label)
	for type in COVER_CASES:
		for ingredient: Ingredient in MixtureSignature._family(type):
			for color in MixtureSignature.of(type, PackedStringArray([ingredient.get_id()])).palette:
				var is_red: bool = minf(color.h, 1.0 - color.h) < ALERT_HUE_GAP and color.s > 0.75 and color.v > 0.7
				_check(type == 0 or not is_red, "rouge d'alerte : %s" % ingredient.get_id())
	var bare: Dictionary[int, bool] = {}
	for id in ["braise", "tison_ardent", "ecorce_brulante"]:
		bare[MixtureSignature.of(0, PackedStringArray([id])).main_motif()] = true
	_check(bare.size() == 3, "braise, tison et ecorce ont trois motifs")
	print("%d paires d'ingredients comparees" % pairs)

func _shot_pixels(signature: MixtureSignature) -> PackedByteArray:
	var place: Array = PixelSprites.SPRITES[signature.body]
	return signature.style.sheet.get_image().get_region(Rect2i(0, place[0], place[1], place[2])).get_data()

func _check_layers(signature: MixtureSignature) -> void:
	MixtureZoneVfx.play_zone(self, Vector2.ZERO, signature, 100.0, 1.0, 1.0)
	MixtureAccentRingVfx.play(self, Vector2.ZERO, signature, 100.0, 1.0)
	var alerts: Array[int] = [_depth(GroundZone.spawn(self, Vector2.ZERO, Vector2(50, 0), 40.0, 1.0)), _depth(PixelEffect.spawn(self, Vector2.ZERO, 1.0, PixelEffect.BELOW, func(_effect: PixelEffect, _ratio: float) -> void: pass))]
	var grounds: Array[int] = []
	for child in get_children():
		if child is MixtureZoneVfx:
			grounds.append(_depth(child._ground))
		elif child is MixtureAccentRingVfx:
			grounds.append(_depth(child))
	_check(grounds.size() == 2, "sol et anneau poses")
	_check(grounds.min() > Room.FLOOR_Z_INDEX, "sol des mixtures au-dessus du decor")
	_check(grounds.max() < alerts.min(), "sol des mixtures sous les alertes")
	_check(alerts.max() < 0, "alertes sous les creatures")
	_check(get_tree().get_node_count_in_group(PixelEffect.ALERTS) == 1, "alerte de boss inscrite")
	MeleeStrikeVfx.warning_zone(self, Vector2(0, 30), 50.0, 1.0)
	_check(get_tree().get_node_count_in_group(PixelEffect.ALERTS) == 2, "alerte de melee inscrite")
	for child in get_children():
		if child is MixtureZoneVfx:
			child._age = 0.6
			child._refresh()
			_check(child._ground.material.get_shader_parameter("dim") < 1.0, "sol assombri sous une alerte")
			for band: PixelSprites in child._bands:
				for rect in band._targets:
					var foot: Vector2 = band.position + Vector2(rect.get_center().x, rect.end.y)
					_check(rect.size.y < 40.0 or not child._alerts.any(func(alert: Node) -> bool: return alert.warns_at(foot) and alert.warns_at(foot + HOP_MARGIN) and alert.warns_at(foot - HOP_MARGIN)), "flamme sur une alerte")
	if signature.particles[0] == &"particle_4":
		print("ordre type %d : decor %d, mixtures %s, alertes %s, creatures 0" % [signature.type, Room.FLOOR_Z_INDEX, grounds, alerts])
	for child in get_children():
		if child is CanvasItem:
			child.free()

# Une zone ne cache ni un ennemi ni le heros, dedans comme juste derriere le bord.
func _check_zone_covers(type: int) -> void:
	var sheet: Image = MixtureFamilyStyle.of(type).sheet.get_image()
	for case: Array in BODY_CASES:
		var is_player: bool = case[0] == "player"
		var target: Node2D = _still("res://scenes/%s.tscn" % case[0])
		target.add_to_group("Players" if is_player else "Enemies")
		var body: Dictionary = _body_blocks(target)
		var worst: float = 0.0
		var worst_label: String = ""
		for i in COVER_CASES[type].size() * 8:
			var id: String = COVER_CASES[type][i / 8]
			var radius: float = ZONE_RADII[i % ZONE_RADII.size()]
			MixtureZoneVfx.play_zone(self, Vector2.from_angle(TAU * i / 8.0) * radius * case[1], MixtureSignature.of(type, PackedStringArray([id])), radius, 5.0, 1.0)
			var zone: MixtureZoneVfx = get_child(-1)
			for sample in ZONE_SAMPLES:
				zone._age += PixelSprites.STEP * 1.6
				zone._refresh()
				var painted: Dictionary = {}
				for band: PixelSprites in zone._bands:
					if band.global_position.y >= target.global_position.y:
						_paint(band, sheet, body, target, painted)
				var cover: float = float(painted.size()) / body.size()
				if cover > worst:
					worst = cover
					worst_label = "%s, angle %d" % [id, i % 8 * 45]
			zone.free()
		_check(worst <= MAX_COVER, "type %d : %s a %.1f rayon couvert a %d %% (%s)" % [type, case[0], case[1], worst * 100.0, worst_label])
		print("type %d : %s a %.1f rayon couvert au plus a %d %%" % [type, case[0], case[1], worst * 100.0])
		target.free()

func _still(path: String) -> Node2D:
	var body: Node2D = (load(path) as PackedScene).instantiate()
	add_child(body)
	body.set_process(false)
	body.set_physics_process(false)
	return body

func _depth(node: CanvasItem) -> int:
	var parent: Node = node.get_parent()
	return node.z_index + (_depth(parent) if node.z_as_relative and parent is CanvasItem else 0)

func _check_family_covers(type: int) -> void:
	var sheet: Image = MixtureFamilyStyle.of(type).sheet.get_image()
	var worst: float = 0.0
	var bodies: Array = Array(DirAccess.get_files_at(ENEMIES_DIR)).map(func(file: String) -> String: return ENEMIES_DIR + file)
	for file: String in bodies + ["res://scenes/player.tscn"]:
		if not file.get_file().begins_with("enemy") and not file.ends_with("player.tscn") or SKIPPED.any(func(word: String) -> bool: return file.contains(word)):
			continue
		for id: String in COVER_CASES[type]:
			var enemy: Node2D = _still(file)
			MixtureStatusVfx.attach(enemy, MixtureSignature.of(type, PackedStringArray([id])), 60.0)
			var status: MixtureStatusVfx = enemy.get_node("MixtureStatus%d" % type)
			_check(_depth(status) == _depth(enemy), "statut trie avec le corps")
			var body: Dictionary = _body_blocks(enemy)
			status._age = 0.5
			var cover: float = 0.0
			var face: float = 0.0
			for i in STATUS_SAMPLES:
				status._process(PixelSprites.STEP)
				var covered: Vector2 = _cover(status, sheet, body)
				cover = maxf(cover, covered.x)
				face = maxf(face, covered.y)
			worst = maxf(worst, cover)
			_check(cover <= MAX_COVER and face <= MAX_COVER, "%s %s : corps couvert %d %%, visage et buste %d %%" % [file.get_file(), id, cover * 100.0, face * 100.0])
			enemy.free()
	print("type %d : corps couvert au plus a %d %%" % [type, worst * 100.0])

func _body_blocks(enemy: Node2D) -> Dictionary:
	var sprite: AnimatedSprite2D = enemy.get_node("Sprite2D")
	var texture: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var image: Image = texture.get_image()
	var blocks: Dictionary = {}
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.5:
				var at: Vector2 = sprite.global_transform * (sprite.offset + Vector2(x, y) - Vector2(image.get_size()) * 0.5) - enemy.global_position
				blocks[Vector2i((at / PixelSprites.PIXEL).floor())] = true
	return blocks

# Blocs du corps caches par les pixels opaques d'un effet.
func _paint(sprites: PixelSprites, sheet: Image, body: Dictionary, target: Node2D, painted: Dictionary) -> void:
	var corner: Vector2 = sprites.global_position - target.global_position + Vector2.ONE
	for i in sprites._targets.size():
		var source: Rect2i = sprites._sources[i]
		var origin := Vector2i(((sprites._targets[i].position + corner) / PixelSprites.PIXEL).floor())
		for y in source.size.y:
			for x in source.size.x:
				var block := origin + Vector2i(x, y)
				if body.has(block) and sheet.get_pixel(source.position.x + x, source.position.y + y).a > 0.5:
					painted[block] = true

func _cover(status: MixtureStatusVfx, sheet: Image, body: Dictionary) -> Vector2:
	var painted: Dictionary = {}
	_paint(status, sheet, body, status._target, painted)
	var rows: Array = body.keys().map(func(block: Vector2i) -> int: return block.y)
	var face_limit: float = lerpf(rows.min(), rows.max(), FACE_RATIO)
	var hidden: int = 0
	var face: int = 0
	var hidden_face: int = 0
	for block: Vector2i in body:
		var is_hidden: bool = painted.has(block)
		hidden += int(is_hidden)
		if block.y <= face_limit:
			face += 1
			hidden_face += int(is_hidden)
	return Vector2(float(hidden) / body.size(), float(hidden_face) / face)

func _check_families() -> void:
	var fire: MixtureFamilyStyle = MixtureFamilyStyle.of(0)
	var styles: Array[MixtureFamilyStyle] = []
	for type in MixtureFamilyStyle.PATHS.size():
		var style: MixtureFamilyStyle = MixtureFamilyStyle.of(type)
		style.impact_sfx = fire.impact_sfx
		styles.append(style)
	MixtureSignature._cache.clear()
	child_entered_tree.connect(_on_child)
	for type in styles.size():
		_seen.clear()
		var family: Array = MixtureSignature._family(type)
		for ingredient: Ingredient in [family[0], family[-1]]:
			await _fire([ingredient], type)
		for event in ["tir", "projectile", "impact"]:
			_check(_seen.get(event, 0) == 2, "type %d sans %s par un vrai tir" % [type, event])
		var signature := MixtureSignature.of(type, PackedStringArray([family[0].get_id()]))
		var target := Dummy.new()
		add_child(target)
		MixtureZoneVfx.play_zone(self, Vector2.ZERO, signature, 80.0, 0.2, 1.0)
		MixtureStatusVfx.attach(target, signature, 0.2)
		await get_tree().create_timer(0.15).timeout
		_check(_seen.get("zone", 0) >= 1, "type %d sans zone" % type)
		_check(target.has_node("MixtureStatus%d" % type), "type %d sans statut" % type)
		target.queue_free()
	_seen.clear()
	await _fire([MixtureSignature._family(6)[0], MixtureSignature._family(0)[0]], 6)
	_check(_seen.get("impact", 0) == 1, "egalite : le premier type verse domine")
	print("8 types joues")
	await _check_muzzle_start()
	_check_impact_covers()
	_check_care_shapes()
	_check_shot_outlines()
	_check_heal_target()
	_check_bounce_poses()

# Le soin se lit sur le tireur, jamais sur l'ennemi touche ; sans ennemi touche, personne n'est soigne.
func _check_heal_target() -> void:
	var signature := MixtureSignature.of(4, PackedStringArray(["seve_de_vie"]))
	var heal := ImpactHeal.new()
	heal.ingredients = PackedStringArray(["seve_de_vie"])
	for is_enemy: bool in [true, false]:
		var target := Dummy.new()
		var shooter := Dummy.new()
		add_child(target)
		add_child(shooter)
		if is_enemy:
			target.add_to_group("Enemies")
		heal.spawn_visual(get_tree(), Vector2.ZERO, target, shooter)
		_check(shooter.has_node("MixtureStatus4") == is_enemy, "soin sur le tireur, ennemi touche : %s" % is_enemy)
		_check(not target.has_node("MixtureStatus4"), "ennemi soigne en apparence")
		_check(not is_enemy or shooter.get_node("MixtureStatus4").signature == signature, "signature du soin")
		target.free()
		shooter.free()

# Le tir est dessine au canon du heros sans glissement ; la collision suit la ligne de visee.
func _check_muzzle_start() -> void:
	for direction: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2(1, 1).normalized()]:
		var bullet: Bullet = (load("res://scenes/projectiles/bullet_mixture.tscn") as PackedScene).instantiate()
		bullet.setup(0.0, 400.0, 5.0)
		bullet.shooter_id = 1
		bullet.set_impact_effect(ImpactEffect.from_dict({"type": "damage", "ingredients": ["braise"]}))
		add_child(bullet)
		bullet.launch(Vector2.ZERO, direction)
		var vfx: MixtureProjectileVfx = get_children().filter(func(node: Node) -> bool: return node is MixtureProjectileVfx and node._bullet == bullet)[0]
		var muzzle: Vector2 = HeroMotion.muzzle_offset(direction)
		_check(bullet.global_position.distance_to(direction * maxf(muzzle.dot(direction), 0.0)) < 1.0, "collision hors de la ligne de visee : %s" % direction)
		_check(vfx._head_position().distance_to(muzzle) < 1.0, "mixture dessinee hors du canon : %s" % direction)
		_check(get_children().any(func(node: Node) -> bool: return node is MixtureImpactVfx and node._is_muzzle and node.global_position.distance_to(muzzle) < 4.0), "eclair hors du canon : %s" % direction)
		var offset: Vector2 = bullet.drawn_position() - bullet.global_position
		await get_tree().create_timer(0.2).timeout
		_check((bullet.drawn_position() - bullet.global_position).distance_to(offset) < 0.01, "image qui glisse apres le depart : %s" % direction)
		bullet.free()
		vfx.free()
	await _check_muzzle_wall()

func _check_muzzle_wall() -> void:
	var wall := StaticBody2D.new()
	wall.name = "Floor"
	wall.collision_layer = Bullet.WALL_STRUCTURE_LAYER
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = Vector2(16, 400)
	wall.add_child(shape)
	add_child(wall)
	for direction: Vector2 in [Vector2.RIGHT, Vector2.UP]:
		wall.rotation = direction.angle()
		for distance: float in [20.0, 45.0, 60.0, 80.0, 100.0, 120.0, 150.0]:
			wall.position = direction * (distance + 8.0)
			for bounces: int in [0, 1]:
				await get_tree().physics_frame
				await get_tree().physics_frame
				var bullet: Bullet = (load("res://scenes/projectiles/bullet_water.tscn") as PackedScene).instantiate()
				bullet.setup(0.0, 400.0, 5.0)
				bullet.shooter_id = 1
				add_child(bullet)
				bullet.set_bounce(bounces)
				bullet.launch(Vector2.ZERO, direction)
				var furthest: float = 0.0
				for i in 30:
					await get_tree().physics_frame
					if not is_instance_valid(bullet) or bullet.is_queued_for_deletion():
						break
					furthest = maxf(furthest, bullet.global_position.dot(direction))
				var label: String = "%s a %d, %d rebond" % [direction, distance, bounces]
				_check(furthest < distance + 16.0, "balle traverse le mur : %s" % label)
				if bounces == 0:
					_check(not is_instance_valid(bullet) or bullet.is_queued_for_deletion(), "balle non arretee par le mur : %s" % label)
				if is_instance_valid(bullet):
					bullet.free()
	# tir en biais vers un mur que la capsule effleure des la naissance
	wall.rotation = -PI / 2.0
	wall.position = Vector2(0, -68)
	for height: float in [56.0, 58.0, 62.0]:
		await get_tree().physics_frame
		await get_tree().physics_frame
		var bullet: Bullet = (load("res://scenes/projectiles/bullet_water.tscn") as PackedScene).instantiate()
		bullet.setup(0.0, 400.0, 5.0)
		bullet.shooter_id = 1
		add_child(bullet)
		bullet.launch(Vector2(0, height - 60.0), Vector2.from_angle(-PI / 6.0))
		for i in 30:
			await get_tree().physics_frame
			if not is_instance_valid(bullet) or bullet.is_queued_for_deletion():
				break
		_check(not is_instance_valid(bullet) or bullet.is_queued_for_deletion(), "tir en biais qui traverse le mur : %s" % height)
		if is_instance_valid(bullet):
			bullet.free()
	wall.free()

# L'eclair d'impact et ses eclats passent sous la cible et sous les alertes ; seule l'etoile d'une image est devant.
func _check_impact_covers() -> void:
	for path: String in ["res://scenes/enemies/enemy_melee.tscn", "res://scenes/enemies/enemy_melee_juggernaut.tscn"]:
		_check_impact_cover(path)

func _check_impact_cover(path: String) -> void:
	var worst: float = 0.0
	var alert: PixelEffect = MeleeStrikeVfx.warning_zone(self, Vector2(70, 0), 50.0, 1.0)
	for type: int in COVER_CASES:
		var sheet: Image = MixtureFamilyStyle.of(type).sheet.get_image()
		for id: String in COVER_CASES[type]:
			var enemy: Node2D = _still(path)
			var body: Dictionary = _body_blocks(enemy)
			MixtureImpactVfx.play_impact(self, Vector2.ZERO, MixtureSignature.of(type, PackedStringArray([id])), 66.0)
			var vfx: MixtureImpactVfx = get_child(-1)
			_check(_depth(vfx._burst) < mini(_depth(alert), _depth(enemy)), "eclair d'impact devant la cible ou une alerte : %s" % id)
			for step in 10:
				vfx._age = step * MixtureImpactVfx.BURST_FRAME_TIME
				vfx._refresh()
				_check(step == 1 or vfx._targets.is_empty(), "eclats devant une alerte : %s, image %d" % [id, step])
				var painted: Dictionary = {}
				_paint(vfx, sheet, body, enemy, painted)
				worst = maxf(worst, float(painted.size()) / body.size())
				_check(step == 1 or float(painted.size()) / body.size() <= MAX_COVER, "cible couverte a %d %% par l'impact : %s, image %d" % [100.0 * painted.size() / body.size(), id, step])
			vfx.free()
			enemy.free()
	alert.free()
	print("%s couvert au plus a %d %% par un impact" % [path.get_file(), worst * 100.0])

# Huit soins, huit figures : part commune des blocs peints, sans regarder la couleur.
func _check_care_shapes() -> void:
	var shapes: Dictionary[String, Dictionary] = {}
	var sheet: Image = MixtureFamilyStyle.of(4).sheet.get_image()
	for id: String in COVER_CASES[4]:
		var hero: Node2D = _still("res://scenes/player.tscn")
		MixtureStatusVfx.attach(hero, MixtureSignature.of(4, PackedStringArray([id])), 60.0)
		var status: MixtureStatusVfx = hero.get_node("MixtureStatus4")
		var blocks: Dictionary = {}
		for step in 12:
			status._process(PixelSprites.STEP)
			for i in status._targets.size():
				var source: Rect2i = status._sources[i]
				for y in source.size.y:
					for x in source.size.x:
						if sheet.get_pixel(source.position.x + x, source.position.y + y).a > 0.5:
							blocks[Vector3i(Vector2i(status._targets[i].position / PixelSprites.PIXEL).x + x, Vector2i(status._targets[i].position / PixelSprites.PIXEL).y + y, step)] = true
		shapes[id] = blocks
		hero.free()
	var closest: float = 0.0
	for a: String in shapes:
		for b: String in shapes:
			if a < b:
				var common: float = _overlap(shapes[a], shapes[b])
				closest = maxf(closest, common)
				_check(common < 0.4, "soins semblables a %d %% : %s / %s" % [common * 100.0, a, b])
	print("soins : au plus %d %% de blocs couverts en commun" % (closest * 100.0))

func _overlap(a: Dictionary, b: Dictionary) -> float:
	var common: int = a.keys().filter(func(block: Variant) -> bool: return b.has(block)).size()
	return float(common) / (a.size() + b.size() - common)

func _check_shot_outlines() -> void:
	for pair: Array in [["huile_enflammee", "magma_rampant"], ["braise", "cendre_ardente"]]:
		var outlines: Array[Dictionary] = []
		for id: String in pair:
			var signature := MixtureSignature.of(0, PackedStringArray([id]))
			var place: Array = PixelSprites.SPRITES[signature.body]
			var image: Image = signature.style.sheet.get_image()
			var blocks: Dictionary = {}
			for y in place[2]:
				for x in place[1]:
					if image.get_pixel(x, place[0] + y).a > 0.5:
						blocks[Vector2i(x, y)] = true
			outlines.append(blocks)
		var common: float = _overlap(outlines[0], outlines[1])
		print("tirs %s : %d %% de silhouette commune, blocs couverts" % [pair, common * 100.0])
		_check(common < 0.7, "silhouettes de tir trop proches : %s" % [pair])

func _check_bounce_poses() -> void:
	var bullet: Bullet = (load("res://scenes/projectiles/bullet_mixture.tscn") as PackedScene).instantiate()
	add_child(bullet)
	bullet.set_process(false)
	bullet.set_physics_process(false)
	var vfx := MixtureProjectileVfx.new()
	vfx.setup(MixtureSignature.of(6, PackedStringArray(["bille_rebondissante"])))
	vfx._bullet = bullet
	add_child(vfx)
	bullet.velocity = Vector2(100, 40)
	bullet.set_bounce(1)
	vfx._process(0.01)
	bullet._bounce_off(Vector2.UP)
	var poses: Array = []
	for i in 3:
		vfx._process(0.1 if i > 0 else 0.01)
		poses.append([int(vfx._sources[-1].position.x) / 22, vfx._transpositions[-1]])
	_check(poses == [[MixtureFamilyStyle.Pose.SQUASHED, true], [MixtureFamilyStyle.Pose.STRETCHED, false], [MixtureFamilyStyle.Pose.STRETCHED, false]], "bille ecrasee contre le sol puis etiree : %s" % [poses])
	bullet.free()
	vfx.free()

func _fire(recipe: Array, type: int) -> void:
	var ingredients: Array[Ingredient] = []
	ingredients.assign(recipe)
	var data: Dictionary = MixtureToEffect.convertir(AlchemyResolver.resoudre(ingredients)).to_dict()
	var target := Dummy.new()
	add_child(target)
	var bullet: Bullet = (load("res://scenes/projectiles/bullet_mixture.tscn") as PackedScene).instantiate()
	bullet.setup(0.0, 0.0, 5.0)
	bullet.set_impact_effect(ImpactEffect.from_dict(data))
	add_child(bullet)
	bullet.launch(Vector2.ZERO, Vector2.RIGHT)
	_check(bullet.impact_effect.get_signature().type == type, "type dominant %d" % type)
	bullet._trigger_impact_effect(target)
	await get_tree().process_frame
	bullet.queue_free()
	target.queue_free()

func _on_child(node: Node) -> void:
	await get_tree().process_frame
	var event: String = ""
	if not is_instance_valid(node):
		return
	if node is MixtureImpactVfx:
		event = "tir" if node._is_muzzle else ("impact" if node._burst_visible else "accent")
	elif node is MixtureProjectileVfx:
		event = "projectile"
	elif node is MixtureZoneVfx:
		event = "zone"
	_seen[event] = _seen.get(event, 0) + 1

func _check(is_valid: bool, label: String) -> void:
	if not is_valid:
		_failures += 1
		print("ECHEC : %s" % label)
