"""Ecrit jobs.json."""
import json
from pathlib import Path
P = "assets/tiles/props/"
props = {
 "alambic_abandonne": "abandoned copper alembic still on a stone plinth, tarnished", "amas_cristaux": "cluster of dull slate crystals with one faint glowing tip",
 "brasero_alchimique": "iron alchemical brazier with a small violet flame", "cage_ossements": "wooden and iron cage full of old bones", "cage_rouillee": "rusty iron cage, bent bars, empty",
 "champignons": "cluster of pale cave mushrooms on dark rock", "colonne_calcaire": "short broken limestone column", "fiole_geante_brisee": "giant broken glass flask, jagged rim, dried residue",
 "fioles_brisees": "scattered broken small glass vials", "gravats": "pile of broken stone rubble", "ossements": "scattered old bones and a skull", "pilier_fissure": "cracked square stone pillar",
 "rocher": "fallen boulder split in two", "sarcophage": "broken stone sarcophagus, lid ajar", "stalagmite": "dark stalagmite group", "statue_effondree": "collapsed stone statue of a robed alchemist, broken in pieces",
 "tonneau_chimique": "leaking iron-banded chemical barrel, small acid green leak", "etagere_grimoires": "crooked wooden shelf with worn books and jars", "table_dissection": "stained wooden alchemist table with brass tools",
 "chaudron": "cold cast-iron cauldron on three legs", "pompe_laiton": "small brass steam pump with a gauge", "caisse_fioles": "open wooden crate packed with straw and flasks"}
cornue = {
 "a_marcheur": "boss monster: giant living glass retort alembic with a very long curved swan neck ending in a dripping beak, round belly full of dark green vitriol acid, walking on four spindly brass tripod legs, cracked glass, not humanoid",
 "b_heron": "boss monster: tall heron-like creature made of a glass retort, the long glass neck is the neck of the beast and drips acid, bulbous glass body half full of green liquid, brass clamps as legs, not humanoid",
 "c_crabe": "boss monster: wide low creature, a huge glass flask body lying on its side on brass clamp legs, long glass neck raised like a scorpion tail dripping acid, not humanoid"}
ouro = {
 "a_anneau": "boss monster seen from above: giant ring-shaped serpent of liquid mercury biting its own tail, segmented polished dull silver plates, engraved brass bands between segments, blind head with a ring mouth",
 "b_tete": "boss monster head seen from above in three-quarter view: blind serpent head of liquid mercury, round lamprey mouth with brass teeth, dull silver plates, dripping quicksilver",
 "c_segment": "single body segment of a mercury serpent, seen from above: dull silver barrel-shaped plate with an engraved brass band, liquid metal drips"}
rebis = {"a_fil": "boss monster: two half bodies of an alchemical automaton, one of pale stone, one of dark iron, linked by a taut glowing thread, asymmetric, eerie"}
sols = {
 "alchimie": "seamless top-down floor of worn brown stone slabs with faint engraved circles, low contrast, flat lighting, fills the whole image", "cave": "seamless top-down dark wet cave floor, slate and brown earth, low contrast, flat lighting, fills the whole image",
 "crypte": "seamless top-down crypt floor of cold grey slabs, low contrast, flat lighting, fills the whole image", "pierre": "seamless top-down old laboratory floor of olive grey stone tiles with moss in the joints, low contrast, flat lighting, fills the whole image",
 "hub": "seamless top-down floor of dark worn oak planks with iron nails, low contrast, flat lighting, fills the whole image"}
ui = {"panneau": "empty game user interface panel, dark leather and riveted brass border, flat dark centre", "barre_boss": "empty wide horizontal boss health bar frame, iron and brass with glass tube", "emplacement": "empty square inventory slot, dark slate with thin brass corners"}
fx = {"braise": "small burning ember projectile flying right", "givre": "sharp ice shard projectile flying right", "acide": "bubbling green acid blob projectile flying right", "foudre": "jagged lightning bolt projectile flying right",
 "soin": "small glowing leaf and droplet projectile flying right", "poudre": "fizzing black powder charge projectile flying right", "rebond": "turquoise rubber sphere projectile squashed by speed flying right", "gravite": "dark violet orb with orbiting ring projectile flying right"}
groups = [
 {"name": "cornue", "seeds": [11, 12, 13, 14], "items": cornue}, {"name": "ouroboros", "seeds": [21, 22, 23, 24], "items": ouro},
 {"name": "cornue_ref", "seeds": [31, 32], "refs": [P + "alambic_abandonne.png", P + "fiole_geante_brisee.png"], "items": cornue},
 {"name": "props", "seeds": [41, 42, 43], "items": props}, {"name": "sols", "seeds": [51, 52, 53, 54], "items": sols},
 {"name": "ui", "seeds": [61, 62, 63], "items": ui}, {"name": "projectiles", "seeds": [71, 72, 73], "items": fx}, {"name": "rebis", "seeds": [81, 82, 83, 84], "items": rebis}]
Path(__file__).with_name("jobs.json").write_text(json.dumps({"groups": groups, "ingredient_seeds": [91, 92]}, indent=1), encoding="utf-8")
print(sum(len(g["seeds"]) * len(g["items"]) for g in groups) + 104, "images")
