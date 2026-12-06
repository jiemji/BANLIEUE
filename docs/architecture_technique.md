# *Banlieue* — Architecture Technique Modulaire

> **Version courante : 0.13.0** — Mise à jour : 2026-12-05

*Spécification technique de référence : Moteur JDR tactique universel (thème, lexique, ressources, slots et ruleset pilotés par JSON), Packs de Scénarios isolés (Option 1B), Moteur d'effets déclaratifs + Hooks scriptés (Option 2A), Continuité Hybride (Option 3A) et Plateau Tactique `8×8` à Couverts & Interactifs.*

---

## 1. Principes Directeurs & Stack Validée

* **Moteur & Langage** : **Godot Engine 4** (`config_version=5`, renderer `GL Compatibility` 4.4–4.7) + **GDScript 2.0** typé strict.
* **Zéro identifiant métier en dur dans `game/scripts/`** : Le cœur du jeu ne connaît aucun nom de scénario, de commune, d'intérieur, de personnage, d'objet, d'action ni de spécialité spécifique. Le validateur (`process_banlieue_assets.py --mode validate`) vérifie automatiquement l'absence d'identifiants scénaristiques en dur dans tous les scripts `.gd` du moteur.
* **Paramétrage Multi-Univers (`theme.json`, `strings.json`, `rules/{resources,slots,ruleset}.json`)** :
  * Chaque pack peut redéfinir sa palette UI (`theme.json["colors"]`), ses fonctionnalités actives (`show_radio_widget`, `show_aura_in_hud`, `cold_wave_ambience`), tout son lexique diégétique (`strings.json` : titres, emplacements de sauvegarde, en-têtes), ses **ressources** (`rules/resources.json`), ses **emplacements d'équipement** (`rules/slots.json`) et son **ruleset** (`rules/ruleset.json` : caractéristiques libres, jauge vitale, règles `movement`/`intercept` et `charge_window` en mode `"fixed"` ou `"energy_diff"`).
* **Option 1B — Packs de Scénarios 100 % isolés (`game/data/scenarios/<scenario_id>/`)** :
  * Chaque scénario possède son propre dossier autonome contenant son manifeste `scenario.json`, ses éventuels `theme.json` & `strings.json`, ses règles (`rules/`), ses personnages et profils (`characters/`), ses équipements (`equipment/`), ses dialogues (`dialogues/`), ses rencontres tactiques (`encounters/`), sa bande sonore/FM optionnelle (`radio_fm.json`), son atlas cartographique N1–N3 (`world/`) et ses intérieurs N4 (`maps/interiors/`), ainsi qu'éventuellement ses propres assets ou scripts locaux.
  * `DataLoader.discover_scenarios()` détecte automatiquement tout dossier contenant un `scenario.json` (ordonné optionnellement via `data/scenarios_index.json`), en ignorant les dossiers gabarits préfixés par `_` ou `.` (tel `_template_scenario/`).
* **Option 2A — Combat Tactique `8×8`, Briques JSON + Hooks `custom_script`** :
  * `TensionTimeline` gère les déplacements (`PM` configurés par `ruleset.movement`), portées (`1c / 2–4c / 2–6c`), Charges symétriques avec fenêtre temps réel paramétrable (`fixed` ou `energy_diff`), **couverts/obstacles (`cover_tiles[]`)**, **éléments interactifs du décor (`combat_interactables[]`)** et exécute/prévisualise les briques d'effets déclaratives (`damage_resolve`, `push_ticks`, `cut_counter`, `set_counter_ready`, `modify_escalation_clock`, `advance_escape`, `add_shield`, `modify_moral`, `delay_crises`, `cancel_crisis`, `advance_turn_counter`, `modify_notoriete`, `set_flag`).
  * Tout bloc (rencontre, action, spécialité, crise, ennemi) peut déclarer `"custom_script": "scripts/mon_hook.gd"` (chemin relatif au pack ou `res://`) pour brancher un comportement boss/atypique sans modifier le cœur.
* **Option 3A — Continuité Hybride (Bande neuve OU Import de Sauvegarde A/B/C)** :
  * L'écran `NewGamePanel` permet de choisir le **Scénario** à lancer ainsi que le **Mode de départ** : **Bande neuve** (archétype et casting définis par le pack) ou **Import d'une sauvegarde** (`SaveManager.read_slot_full`), qui transfère l'identité, l'XP, les compétences, les traits, les ressources et l'équipement compatibles du Leader ainsi que les compagnons déjà recrutés présents dans le nouveau scénario.
* **Rendu DA & Son** :
  * **Atlas Spatial Multi-Zoom N1–N4** : Plans 2D aux niveaux N1–N3 (`WorldMapView`) + scène N4 3D orthographique `2:1` (`IsoStage3D` / `IsoCombatStage3D`) :
    * En mode `backdrop` : **Projection Caméra 3D** sur les décors illustrés et leurs `occluders[]` (`baseline_px`) dans le `DEPTH_TEXTURE` matériel (`backdrop_projected_3d.gdshader`).
    * En mode `modular` : diorama 3D Ligne Claire généré par `Prop3DFactory` (`rules/props_catalog.json`, `toon_ligne_claire.gdshader`) avec rotation orbitale `A`/`E` et support optionnel `.glb`/`.tscn` (`scene_3d` / `model_3d`).
  * **Pions BD 3D & X-Ray GPU (`PawnActor3D`)** : Composition `256×526` RGBA (3 parties ou mono-sprite `"sprite"`) rendue en 3 passes triées (`pawn_shadow_3d.gdshader`, `pawn_xray_sprite_3d.gdshader` contre le `DEPTH_TEXTURE` du seul décor, `pawn_sprite_3d.gdshader` contour `2 px`), sans auto-occlusion entre personnages.
  * **Interface & Thème Partagé (`UiThemeFactory` + 8 `.tscn`)** : `StyleBoxFlat` mutualisés par pack et 8 panneaux UI autonomes sous `game/scenes/ui/*.tscn` assemblés dans `main.tscn` via `%UniqueNames`.
  * **Audio procédural** : `AudioRadio` (`AudioStreamGenerator`) pilote les SFX tactiques/clics et conditionne le lit FM / Cold Wave sur `theme.features` et `audio.json`.

---

## 2. Arborescence Modulaire du Projet

```text
BANLIEUE/
├── .agents/                             # Configuration multi-agents complète, skills, workflows & tests
│   ├── README.md                        # Guide d'utilisation du studio & tests
│   ├── rules/AGENTS.md                  # Collège des Agents & politique FinOps
│   ├── agents/                          # 5 agents Studio + banlieue-asset-artist + banlieue-combat-ux
│   ├── skills/                          # studio-creation-jeu & banlieue-asset-pipeline (scripts/process_banlieue_assets.py)
│   ├── workflows/                       # analyse-code.md & doc-session.md
│   └── tests/smoke_test_menus.gd        # Suite de tests headless Godot 4
├── docs/                                # Bible créative, guide combat, UX, modding et architecture
├── Références/                          # Sources documentaires (hors indexation Godot)
└── game/                                # Racine du projet Godot 4
    ├── project.godot                    # Configuration GL Compatibility & Autoloads
    ├── assets/                          # Bibliothèque graphique partagée (portraits, modular/{heads,tops,bottoms}, locations, maps)
    ├── data/
    │   ├── scenarios_index.json         # Ordre d'affichage optionnel & scénario par défaut
    │   └── scenarios/                   # Packs de scénarios 100 % isolés (Option 1B)
    │       ├── couvre_feu_galaxian/     # Scénario principal : « Couvre-Feu au Galaxian » (11 intérieurs, 11 persos, 52 équipements)
    │       │   ├── scenario.json        # Manifeste : départ, phases/sas, modificateurs de trajet, fins multiples
    │       │   ├── theme.json / strings.json  # (Optionnel) Palette UI, features et lexique diégétique
    │       │   ├── rules/               # skills, combat_actions, specialties, props_catalog, resources, slots, ruleset
    │       │   ├── characters/          # characters.json (blocs crisis) & player_profiles.json
    │       │   ├── equipment/           # equipment.json (slots paramétrables + actions ★ inline)
    │       │   ├── dialogues/           # dialogues.json (arbre narratif, conditions & Jets 2d6)
    │       │   ├── encounters/          # timeline_encounters.json (cover_tiles, combat_interactables, horloge, outcomes)
    │       │   ├── radio_fm.json        # (Optionnel si show_radio_widget=false) Stations FM du scénario
    │       │   ├── world/               # Cartes N1–N3
    │       │   └── maps/interiors/      # 1 fichier JSON par décor intérieur N4
    │       ├── ronde_du_canal/          # 2e pack : « Ronde de Nuit sur l'Ourcq » (4 intérieurs, scripts/ponton_hook.gd)
    │       ├── greve_citroen_aulnay/    # 3e pack : « Ondes Libres à Citroën Aulnay » (4 intérieurs, scripts/aulnay_hook.gd)
    │       ├── arene_tactique_quai/     # 4e pack : « L'Embûche du Quai Y » (sandbox pur combat modulaire, scripts/arene_hook.gd)
    │       ├── chroniques_citadelle/    # 5e pack témoin hors-Banlieue : « Le Bastion des Cendres » (univers médiéval)
    │       └── _template_scenario/      # Gabarit prêt à dupliquer (ignoré dans le sélecteur en jeu sur préfixe _)
    ├── worlds/                          # Mondes externes autonomes (ex. station_omega sci-fi + audio.json)
    ├── shaders/                         # film_1982_post, backdrop_projected_3d, pawn_sprite_3d, pawn_xray_sprite_3d, pawn_shadow_3d, toon_ligne_claire, ink_outline_prop_3d, combat_tile_3d
    ├── scenes/
    │   ├── main.tscn                    # Scène racine (compose WorldMapView, IsoStage3D et les 8 UI .tscn via %UniqueNames)
    │   ├── world/iso_stage_3d.tscn      # Scène N4 3D orthographique (WorldEnvironment, SunLight, CameraRig, OverlayLayer)
    │   └── ui/*.tscn                    # 8 scènes UI F6-ready (hud_overlay, dialogue_panel, timeline_panel, character_sheet_panel, title_menu_panel, new_game_panel, save_load_panel, options_panel)
    └── scripts/                         # Cœur moteur 100 % générique (zéro ID métier en dur)
        ├── main.gd                      # Orchestrateur piloté par scenario.json et outcomes de rencontres
        ├── autoload/                    # data_loader.gd, settings_manager.gd, game_state.gd, audio_engine.gd, save_manager.gd
        ├── systems/                     # squad_manager.gd, tension_timeline.gd, dialogue_runner.gd + services RefCounted (street_roll_engine, progression_service, combat_grid_math, combat_effect_vm, effect_registry, combat_charge_controller, combat_ai_planner, combat_cover_system, combat_snapshot_builder, combat_event_scheduler)
        ├── world/                       # world_map_view.gd, iso_stage_3d.gd, iso_combat_stage_3d.gd, prop_3d_factory.gd, pawn_actor_3d.gd
        └── ui/                          # ui_theme_factory.gd, timeline_rail_view.gd, combat_sheet_view.gd + 8 scripts UI associés aux .tscn
```

---

## 3. Guide d'Extension Sans Modifier le Cœur (`.gd`)

> **Manuel détaillé & modèle prêt à copier** : voir [guide\_modding.md](file:///e:/JDR/BANLIEUE/docs/guide_modding.md) et le gabarit autonome [\_template\_scenario](file:///e:/JDR/BANLIEUE/game/data/scenarios/_template_scenario/scenario.json) (ignoré automatiquement dans le sélecteur en jeu tant que son dossier commence par `_`, tout en étant vérifié par `--mode validate`).

1. **Ajouter un nouveau Scénario complet** :
   * Dupliquer un dossier sous `game/data/scenarios/<mon_scenario>/` et ajuster `scenario.json` (`id`, `title`, `subtitle`, `start_hierarchy`, `start_state`, `intro_dialogue_id`, `phase_transitions`, `endings`). Aucun enregistrement dans le code n'est nécessaire : `DataLoader.discover_scenarios()` l'affiche automatiquement dans `NewGamePanel` (et gère l'import optionnel d'une Cassette A/B/C).
2. **Ajouter un Personnage (Compagnon ou PNJ)** :
   * Ajouter sa fiche dans `characters/characters.json` (ou un fichier dédié `characters/<nom>.json` — tous les `.json` du sous-dossier sont fusionnés automatiquement) avec son `portrait`, son `appearance` (`head`, `default_top`, `default_bottom` en `256×526` RGBA), son `specialty_id` et son bloc déclaratif `crisis`. Pour le placer dans un décor N4, l'ajouter au tableau `npcs[]` du lieu avec `phase`, `require_flag` / `hide_if_flag` / `hide_if_in_squad` et `dialogue_id`.
3. **Ajouter un Décor N4 ou une Commune N2/N3** :
   * Créer `maps/interiors/<lieu>.json` (`render_mode: "backdrop"` avec `occluders[]`, ou `"modular"` utilisant les types de `rules/props_catalog.json`), puis référencer ce fichier dans `children[]` de la ville N3 (avec `completed_if_flag` optionnel). Un nœud `"status": "locked"` peut être ouvert en jeu via l'effet dialogue `"unlock_location": "<id>"`.
4. **Ajouter un Équipement, une Action de Combat ou une Spécialité** :
   * Déclarer l'objet dans `equipment/*.json` (`look_top`, `look_bottom`, `tool` ou `fetish`). S'il débloque une action active `★`, définir ses briques d'effets dans `rules/combat_actions.json` ou directement en ligne via `"combat_action": { ... }` dans `unlocks_actions[]`.
   * Déclarer toute nouvelle spécialité hors-tour dans `rules/specialties.json` (`intercept_skills` + `modes[]`).

---

## 4. Validation Automatisée & Tests Headless

```powershell
python "tools/validate_world.py"
python ".agents/skills/banlieue-asset-pipeline/scripts/process_banlieue_assets.py" --mode validate --game-root "game"
g:\Programmes\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path "game" --script ".agents/tests/smoke_test_menus.gd"
```
