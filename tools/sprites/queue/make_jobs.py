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
ui = {"panneau": "empty game user interface panel, dark leather and riveted brass border, flat dark centre", "barre_boss": "empty wide horizontal boss health bar frame, iron and brass with glass tube", "emplacement": "empty square inventory slot, dark slate with thin brass corners"}
fx = {"braise": "small burning ember projectile flying right", "givre": "sharp ice shard projectile flying right", "acide": "bubbling green acid blob projectile flying right", "foudre": "jagged lightning bolt projectile flying right",
 "soin": "small glowing leaf and droplet projectile flying right", "poudre": "fizzing black powder charge projectile flying right", "rebond": "turquoise rubber sphere projectile squashed by speed flying right", "gravite": "dark violet orb with orbiting ring projectile flying right"}
groups = [
 {"name": "cornue", "seeds": [11, 12, 13, 14], "items": cornue}, {"name": "ouroboros", "seeds": [21, 22, 23, 24], "items": ouro},
 {"name": "cornue_ref", "seeds": [31, 32], "refs": [P + "alambic_abandonne.png", P + "fiole_geante_brisee.png"], "items": cornue},
 {"name": "props", "seeds": [41, 42, 43], "items": props},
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
ICON = "16-bit pixel art inventory icon, large crisp square pixels, dark 1 pixel outline, 3 to 4 flat tones, light from top left, one single small object filling the frame, plain flat light grey background, no text, no frame, no shadow, no pedestal, no box. Object: "
icones = {
 "arc_voltaique": "two copper electrodes joined by a bright yellow electric arc", "baril_poudre": "small wooden powder keg with a lit fuse", "baume_regenerant": "round open jar of soft green healing balm",
 "bave_toxique": "thick dripping blob of toxic green slime", "bile_de_vitriol": "teardrop glass vial of yellow green acid", "bille_rebondissante": "shiny turquoise rubber ball with a white highlight",
 "braise": "single glowing orange ember coal", "brume_polaire": "curling cloud of pale blue freezing mist", "cendre_ardente": "heap of grey ash with glowing orange cracks", "cendre_vive": "pinch of pale ash flakes with bright sparks",
 "charge_sismique": "heavy iron spiked charge with cracked earth pattern", "coeur_phenix": "flaming golden red heart with small wings", "coulee_de_lave": "drop of molten orange lava with black crust",
 "crachat_acide": "splash of bright lime acid", "cristal_givre": "hexagonal pale blue frost crystal", "dard_viperin": "curved snake fang dripping green venom", "eclair_zeus": "golden jagged lightning bolt",
 "eclat_cryogene": "sharp cluster of cyan ice shards", "eclat_meteore": "dark meteorite chunk with orange glowing veins", "eclat_shrapnel": "jagged twisted steel shrapnel piece", "ecorce_brulante": "curled piece of tree bark with burning edges",
 "essence_vitale": "round flask of glowing pink red life essence", "etincelle_vive": "four pointed bright yellow spark", "flamme_follette": "small teardrop will-o-wisp flame with a mischievous curl", "gel_eternel": "solid cube of deep blue ice",
 "grenade_artisanale": "round handmade iron bomb wrapped in rope with a fuse", "griffe_orage": "curved dark claw crackling with yellow electricity", "huile_enflammee": "tilted oil bottle with a burning rag", "larme_banquise": "teardrop shaped blue ice gem",
 "magma_rampant": "crawling blob of red magma with dark scales", "moisissure_noire": "patch of black fuzzy mould with purple dots", "nectar_ambroisie": "golden chalice full of honey nectar", "nerf_foudre": "coiled yellow nerve fibre with sparks",
 "noyau_gravitationnel": "dark violet sphere with a bent ring around it", "noyau_instable": "cracked red orange sphere about to burst", "orage_captif": "glass jar containing a tiny dark storm cloud and lightning", "pollen_curatif": "yellow flower releasing green pollen dots",
 "poudre_fulminante": "tied paper pouch of silver flash powder", "poudre_instable": "open pouch of red gunpowder with sparks", "poussiere_diamant_gele": "small pile of glittering pale blue diamond dust", "racine_apaisante": "twisted pale green medicinal root",
 "resine_conductrice": "amber resin drop with a copper wire inside", "rosee_bienfaisante": "green leaf holding a large clear dew drop", "sang_hydre": "vial of dark green blood with a serpent shaped stopper", "seve_de_vie": "broken twig dripping bright green sap",
 "souffle_hivernal": "swirl of white wind with snowflakes", "spore_corrosive": "yellow green spiky spore ball", "spore_pourpre": "purple mushroom cap releasing spores", "statique_residuelle": "grey wool tuft with tiny yellow static sparks",
 "tempete_polaire": "small blue tornado with ice shards", "tison_ardent": "burnt wooden stick with a glowing red tip", "venin_necrosant": "black vial with a purple skull shaped cork"}
FLOOR = "Flat orthographic top-down texture, camera straight down, 16-bit pixel art, large crisp square pixels, low contrast, even flat lighting, pattern covers the entire image edge to edge, empty ground only, no object, no furniture, no border, no text. Texture: "
sols = {
 "alchimie": "worn slate grey and dull brown stone slabs, a few faint scratches", "cave": "dark packed earth and slate gravel, a few small cracks", "crypte": "cold dark grey stone slabs, thin joints",
 "pierre": "muted olive grey stone tiles with a little moss in the joints", "hub": "dark worn oak planks, horizontal, small iron nails"}
groups += [{"name": "icones", "seeds": [141, 142, 143], "style": ICON, "items": icones}, {"name": "sols_v2", "seeds": [151, 152, 153, 154], "style": FLOOR, "items": sols}]
Path(__file__).with_name("jobs.json").write_text(json.dumps({"groups": groups}, indent=1), encoding="utf-8")
print(sum(len(g["seeds"]) * len(g["items"]) for g in groups), "images")
