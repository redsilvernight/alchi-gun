class_name Ingredient
extends Resource

enum TypeAlchimie {
	FEU,
	GLACE,
	POISON,
	ELECTRIQUE,
	SOIN,
	EXPLOSIF,
	REBOND,
	ATTRACTION
}

enum Motif {
	AUTO,
	ECLATS,
	COULANT,
	DANSANT,
	MASSIF
}

enum Particule {
	AUTO,
	ECLAT,
	GOUTTE,
	FLAMME,
	ROCHE,
	ECHARDE,
	FLOCON,
	BULLE,
	ETOILE,
	PLAQUE
}

const DIR: String = "res://resources/Ingredients/"

@export var nom: String = ""
@export_multiline var description: String = ""
@export var type_alchimie: TypeAlchimie = TypeAlchimie.FEU
@export var degats_base: float = 0.0
@export var duree_base: float = 0.0
@export var zone_base: float = 0.0
@export var icon: Texture2D = null

@export_group("Signature")
@export var motif: Motif = Motif.AUTO
@export var particule: Particule = Particule.AUTO
@export var couleur_matiere: Color = Color.TRANSPARENT
@export var hauteur_son: float = 0.0

func get_id() -> String:
	return resource_path.get_file().get_basename()

static func from_id(id: String) -> Ingredient:
	var path: String = DIR + id + ".tres"
	if not id.is_valid_filename() or not ResourceLoader.exists(path):
		return null
	return load(path) as Ingredient
