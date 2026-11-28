# Synthèse du Projet — *Banlieue*

> **Version courante : 0.11.0** — Dernière mise à jour : 2026-11-28

## 1. Identité & Stack
* **Titre** : *Banlieue* — *Seine-Saint-Denis (1980–1984)*
* **Genre** : Exploration urbaine, enquête sociale, bande modulable et Frise chronologique de Tension (hybride JDR *Zone* × *Disco Elysium* / *Margerin* / *La Haine*).
* **Moteur** : **Godot Engine 4.7.2** (`GL Compatibility`), **GDScript 2.0** à typage explicite strict, projet isolé dans `game/`.
* **Architecture** : **100 % Modulaire & Data-Driven (JSON)** — cœur moteur générique sans aucun identifiant métier en dur, **Packs de Scénarios isolés** (`game/data/scenarios/<id>/`), briques d'effets combat déclaratives + hooks `custom_script` et **Import de Cassette A/B/C**.

## 2. Piliers Techniques
* **Atlas Multi-Zoom 4 Niveaux** : `N1` Île-de-France → `N2` Seine-Saint-Denis (93) → `N3` Communes (`Cradon-lès-Gonesse`, `Aulnay-sous-Bois`, `Berges de l'Ourcq`) → `N4` Intérieurs isométriques 2:1 hybrides (`backdrop` / `modular`).
* **Bascule Jour / Crépuscule / Nuit** : Post-process `film_1982_post.gdshader` (grain 16mm réglable, bascule N&B argentique préservant 4 couleurs-signaux) + audio procédural `AudioStreamGenerator` (FM déclarative via `radio_fm.json` + Cold Wave).
* **Pipeline Assets 2D** : Conservation des **portraits BD `1024×1024`** pour les dialogues, la Frise et les fiches ; assemblage runtime de **pions en pied modulaires 3 couches (`256×526` RGBA : tête / haut+bras / bas+pieds)** pour PJ et PNJ avec contour shader `2 px` continu et ombre portée `4h`, contrôlés par [process\_banlieue\_assets.py](file:///e:/JDR/BANLIEUE/.agents/skills/banlieue-asset-pipeline/scripts/process_banlieue_assets.py).

## 3. Contraintes Strictes du Dépôt
* Aucun `class_name` dans `game/scripts/autoload/*.gd`.
* Jamais d'inférence `:=` avec `.get(`, `JSON.parse_string`, `.call(` ou `[` dans aucun `.gd`.
* Zéro identifiant métier scénaristique codé en dur dans `game/scripts/` (`FORBIDDEN_HARDCODED_IDS` dans `process_banlieue_assets.py`).
* Dossiers gabarits préfixés par `_` ou `.` dans `game/data/scenarios/` ignorés en jeu par `DataLoader.discover_scenarios()`, tout en restant validés par `--mode validate`.
* Tous les chemins `res://` et relatifs de pack cités dans `.gd`, `.tscn`, `.godot`, `.gdshader` et JSON doivent exister sur disque.

## 4. Modules Clés (`game/scripts/`)
* **Autoloads (5)** : `DataLoader` (découverte multi-packs, `theme.json`/`strings.json`, `resources`/`slots`/`ruleset`, pions modulaires `256×526` ou mono-sprite), `SettingsManager`, `GameState` (ressources génériques + synchro rétrocompatible, slots dynamiques, Jets `2d6`), `AudioRadio` (ambiance sensible à `theme.features`, SFX tactiques), `SaveManager` (emplacements à préfixe paramétrable + import inter-scénarios).
* **Systèmes (`systems/`)** : `SquadManager` (`3+` / `2+1` / `1+1+1` + renforts), `TensionTimeline` (grille `8×8`, `PM` selon `ruleset.movement`, portées, fenêtre de Charge `fixed` ou `energy_diff`, `cover_tiles[]`, `combat_interactables[]`, 13 briques JSON + `custom_script`), `DialogueRunner` (`min_resources`/`max_resources`/`resources`, `skill_check`).
* **Monde (`world/`)** : `WorldMapView` (N1–N3 pilotés par JSON), `IsoDistrictView` (N4 + plateau combat `8×8`), `IsoPropNode` (`rules/props_catalog.json`), `PawnActor`.
* **Interface (`ui/`)** : `TitleMenuPanel` (thème & titre dynamiques), `NewGamePanel` (vue bornée `1280×720` avec `ScrollContainer`, sélecteur de scénario, Bande Neuve / Import, stats dynamiques), `SaveLoadPanel`, `OptionsPanel`, `HudOverlay` (ressources & radio dynamiques), `DialoguePanel`, `TimelinePanel` (Frise haute verticale, triptyque bas, jauges/stats dynamiques du `ruleset`), `CharacterSheetPanel` (caracs & slots dynamiques).
* **Orchestrateur** : `main.gd` (machine d'états `AppState`, raccourcis `Échap`/`F`/`Backspace`/`M`/`1-9`, Sas & fins pilotés par JSON).

## 5. Dernières Améliorations *(v0.9.0 → v0.11.0 — 2026-11-28)*
* **Moteur Universel Multi-Univers (`v0.11.0` — Jalons U1–U4)** : Ajout de `theme.json`, `strings.json`, `rules/resources.json`, `rules/slots.json`, `rules/ruleset.json` (`characteristics`, `vital_gauge`, `movement`, `intercept`, `charge_window` incluant `energy_diff`), support mono-sprite (`"sprite"`), audio sensible au thème, correctif overflow `NewGamePanel` (`1280×720`), rapatriement complet du paramétrage `.agents/` et création du pack preuve-de-concept médiéval [chroniques\_citadelle](file:///e:/JDR/BANLIEUE/game/data/scenarios/chroniques_citadelle/scenario.json).
* **Arène Tactique & Guide Joueur (`v0.10.x` — [guide\_joueur\_combat.md](file:///e:/JDR/BANLIEUE/docs/guide_joueur_combat.md))** : Pack sandbox pur combat [arene\_tactique\_quai](file:///e:/JDR/BANLIEUE/game/data/scenarios/arene_tactique_quai/scenario.json) et guide illustré pas à pas.
* **Profondeur Tactique Combat & Scénario n°3 (`v0.10.0` — [ux\_combat\_frise.md](file:///e:/JDR/BANLIEUE/docs/ux_combat_frise.md))** : `cover_tiles[]`, `combat_interactables[]`, [greve\_citroen\_aulnay](file:///e:/JDR/BANLIEUE/game/data/scenarios/greve_citroen_aulnay/scenario.json) et [\_template\_scenario](file:///e:/JDR/BANLIEUE/game/data/scenarios/_template_scenario/scenario.json).

## Statut du Code
* **Validation statique & assets** : `process_banlieue_assets.py --mode validate` → **0 erreur** sur **6 packs** (`couvre_feu_galaxian`, `ronde_du_canal`, `greve_citroen_aulnay`, `arene_tactique_quai`, `chroniques_citadelle`, `_template_scenario`), `25` scripts GDScript, `0` identifiant métier en dur.
* **Tests headless Godot 4.7.2** : [smoke\_test\_menus.gd](file:///e:/JDR/BANLIEUE/.agents/tests/smoke_test_menus.gd) + boot `--quit-after 30` → **0 erreur**.
