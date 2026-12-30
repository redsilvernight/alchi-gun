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
K = "docs/refonte_visuelle/concepts/"
cornue_etats = {
 "plein": "same glass retort monster on four brass legs with a long curved glass neck ending in a brass spout beak, no bird head, belly full to the top of dark green vitriol, seen from the front",
 "penche": "same glass retort monster leaning forward, long curved glass neck stretched toward the ground, pouring a jet of green acid from its brass spout, no bird head",
 "vide": "same glass retort monster almost empty, belly glass badly cracked, thin layer of green liquid at the bottom, limping brass legs, no bird head",
 "eclats": "same glass retort monster shattered: brass leg frame still standing, large glass shards floating around a green liquid core, menacing, no bird head",
 "dos": "same glass retort monster seen from behind, long curved glass neck, brass clamps, no bird head"}
ouro_etats = {
 "profil": "same blind mercury serpent head in strict side view facing right, jaws open, brass teeth",
 "face": "same blind mercury serpent head facing the viewer, round mouth wide open, ring of brass teeth",
 "queue": "tapered tail tip of the same mercury serpent, dull silver plates, brass bands, seen from above",
 "scinde": "same mercury serpent body segment cut in half, dripping liquid quicksilver from the open end"}
hub = {
 "etabli_armes": "alchemist gunsmith workbench with vise, gun barrel and brass gears", "table_alchimie": "alchemy crafting table with alembic, mortar and coloured flasks",
 "coffre_ferme": "closed wooden treasure chest with iron bands and brass lock", "coffre_ouvert": "open empty wooden treasure chest with iron bands",
 "porte_salle": "heavy closed double door of dark oak and iron, front view", "porte_boss": "heavy closed double door of brass and black iron with a serpent emblem, front view",
 "lanterne": "hanging oil lantern on an iron post, warm light", "autel": "small stone altar with a brass bowl", "flaque_acide": "puddle of dark green acid on the ground, seen from above", "grille": "square iron floor grate, seen from above"}
armes = {
 "canon": "short brass and iron gun barrel part", "noyau": "glass and brass alchemical gun core with glowing liquid", "crosse": "worn leather and wood gun grip part", "chargeur": "brass revolving flask magazine part"}
groups += [
 {"name": "cornue_etats", "seeds": [101, 102, 103, 104], "refs": [K + "cornue_corps.png", K + "cornue_col_fissures.png"], "items": cornue_etats},
 {"name": "ouroboros_etats", "seeds": [111, 112, 113, 114], "refs": [K + "ouroboros_tete.png", K + "ouroboros_segment.png"], "items": ouro_etats},
 {"name": "hub", "seeds": [121, 122, 123], "items": hub}, {"name": "armes", "seeds": [131, 132, 133], "items": armes}]
Path(__file__).with_name("jobs.json").write_text(json.dumps({"groups": groups, "ingredient_seeds": [91, 92]}, indent=1), encoding="utf-8")
print(sum(len(g["seeds"]) * len(g["items"]) for g in groups) + 104, "images")
