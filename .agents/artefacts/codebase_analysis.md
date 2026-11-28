# Analyse Technique de la Codebase — *Banlieue*

> **Version courante : 0.12.0** — Mise à jour : 2026-11-28

---

## 1. Fiche d'Identité
* **Racine Godot** : `e:\JDR\BANLIEUE\game\project.godot` (`config_version=5`, renderer `GL Compatibility`, viewport `1280×720` `canvas_items/expand`)
* **Langage** : GDScript 2.0 (typé explicitement) + GLSL ES (`film_1982_post`, `backdrop_projected_3d`, `pawn_sprite_3d`, `pawn_xray_sprite_3d`, `pawn_shadow_3d`, `toon_ligne_claire`, `ink_outline_prop_3d`, `combat_tile_3d`) + JSON Data-Driven
* **Outillage qualité** : [process\_banlieue\_assets.py](file:///e:/JDR/BANLIEUE/.agents/skills/banlieue-asset-pipeline/scripts/process_banlieue_assets.py) (détourage, découpe 3 parties & validation multi-packs)

---

## 2. Diagramme des Flux & Machine d'États

```text
          [ game/data/scenarios_index.json + data/scenarios/<id>/ ]
          (scenario.json, rules/*, world/*, maps/*, characters/*,
           equipment/*, dialogues/*, encounters/*, radio_fm.json, scripts/*.gd)
                               │
                               ▼
                         (DataLoader) ◄── game/assets/modular/{heads,tops,bottoms}/
                               │           (assemblage ImageTexture 256x526 en cache)
      (SettingsManager) ──────►┼──────► (SaveManager) ◄──► user://saves/slot_1..3.json
             │                 ▼                           (Cassettes + Import Option 3A)
             │            (GameState)
             │                 │ signaux (state_changed, phase_changed, zoom_changed, ...)
             ▼                 ▼
       (AudioRadio)      [ main.gd : AppState ]
                     TITLE_MENU ⇄ NEW_GAME_SETUP ⇄ IN_GAME ⇄ PAUSE_MENU
                               │
            ┌──────────────────┼──────────────────┐
            ▼                  ▼                  ▼
     [WorldMapView N1-3] [IsoStage3D N4 (3D)]   [UI Layers 10 & 20 (.tscn)]
                                              (HUD, Dialogue, Frise 8x8,
                                               Title/Pause, NewGame,
                                               SaveLoad, Options)
```

---

## 3. Inventaire des 25 Scripts GDScript (`game/scripts/` + Hooks de Packs)

| Couche | Script | Rôle principal |
|---|---|---|
| **Orchestrateur** | `main.gd` | Machine d'états `AppState`, titre dynamique `scenario.json`, Sas & fins pilotés par JSON, raccourcis `Échap`/`F`/`Backspace`/`M`/`1-9`, pause auto chrono Charge |
| **Autoload** | `autoload/data_loader.gd` | Découverte multi-packs (`_`/` .` ignorés), `theme.json` & `strings.json`, `rules/{resources,slots,ruleset}.json`, `assemble_modular_pawn()` ou mono-sprite (`"sprite"`) |
| **Autoload** | `autoload/settings_manager.gd` | Chargement/sauvegarde `user://settings.cfg`, affichage, audio, grain, secousse, police |
| **Autoload** | `autoload/game_state.gd` | État vivant, `resources` génériques + synchro rétrocompatible, `start_scenario_session()`, slots dynamiques, `box_stash`, Jets `2d6` |
| **Autoload** | `autoload/audio_radio.gd` | Synthèse temps réel (`AudioStreamGenerator`) SFX Charge/clics + ambiance Cold Wave/FM conditionnée par `theme.features` |
| **Autoload** | `autoload/save_manager.gd` | 3 sauvegardes manuelles (`slot_1..3.json`) avec préfixe `save_slot_prefix` + bascule automatique de pack au rechargement |
| **Système** | `systems/squad_manager.gd` | Formation (`3+` / `2+1` / `1+1+1`), bascule à la volée, distances & renforts via `DataLoader.get_location()` |
| **Système** | `systems/tension_timeline.gd` | Grille `8×8`, `PM` selon `ruleset.movement`, portées, fenêtre Charge `fixed` ou `energy_diff`, `cover_tiles[]`, `combat_interactables[]`, 13 briques JSON + `custom_script` |
| **Système** | `systems/dialogue_runner.gd` | Évaluation prérequis (`min_resources`, `max_resources`, `min_skill`, `require_item`, `require_action`), `skill_check`, effets (`resources`, `add_xp`, `grant_item`, `unlock_location`) |
| **Monde** | `world/world_map_view.gd` | Cartes papier 2D N1–N3 (`Camera2D`, zoom, survol, marqueurs depuis `scenario.json`) |
| **Monde** | `world/iso_stage_3d.gd` | Scène N4 3D orthographique `2:1` (`iso_stage_3d.tscn`), caméra zoom/pan/rotation modulaire, atmosphère Jour/Nuit et overlay 2D projeté |
| **Monde** | `world/iso_combat_stage_3d.gd` | Plateau combat `8×8` en 3D (tuiles PM, portée, couverts `🛡`, interactifs `⚙`, flèche Charge) |
| **Monde** | `world/prop_3d_factory.gd` | Projection Caméra 3D sur décors `backdrop` (`occluders[]` / `baseline_px`) et génération dioramas `modular` (`rules/props_catalog.json`) |
| **Monde** | `world/pawn_actor_3d.gd` | Sprite BD 3D RGBA `256×526` en 3 passes (`ombre 4h`, `X-Ray GPU`, `sprite contour 2 px`) sans auto-occlusion |
| **Services** | `systems/*` (`5` `RefCounted`) | `street_roll_engine.gd`, `progression_service.gd`, `combat_grid_math.gd`, `combat_effect_vm.gd`, `combat_charge_controller.gd` |
| **UI Jeu** | `ui/hud_overlay.gd` | Bandeau thématisé (`Fiches [F]`), fil d'Ariane N1–N4, ressources dynamiques (`resources.json`), tuner FM optionnel, pistes |
| **UI Jeu** | `ui/dialogue_panel.gd` | Boîte de dialogue avec portrait, choix, badges `🎲 %` / `⚠ FAILLE`, bandeau `_roll_banner` |
| **UI Jeu** | `ui/timeline_panel.gd` | IHM Combat : Frise haute verticale (`82×104`), alerte Charge dynamique, Fiche Actif (jauge & stats depuis `ruleset.json`, boutons `⚙`), Minutes, Fiche Survolé & ciblage |
| **UI Jeu** | `ui/character_sheet_panel.gd` | Fiche PJ `[F]` double-page : portrait + pion, caractéristiques/jauge/emplacements lus depuis `DataLoader`, compétences `-3..+5`, XP |
| **UI Menu** | `ui/title_menu_panel.gd` | Menu unifié Accueil / Pause thématisé via `theme.json` & `strings.json` |
| **UI Menu** | `ui/new_game_panel.gd` | Sélecteur borné `1280×720` avec `ScrollContainer`, mode Neuf vs Import, portraits 4 col., caractéristiques dynamiques |
| **UI Menu** | `ui/save_load_panel.gd` | Modale 3 sauvegardes manuelles (thème/textes configurables et confirmations) |
| **UI Menu** | `ui/options_panel.gd` | Modale Options temps réel reliée à `SettingsManager` |
| **Hooks Packs** | `scenarios/*/scripts/*.gd` | 4 hooks `RefCounted` isolés : `ponton_hook.gd`, `aulnay_hook.gd`, `arene_hook.gd`, `demo_hook.gd` (`_template_scenario`) |

---

## 4. Conventions & Contrats Vérifiés Automatiquement
* **Zéro ID métier dans le cœur** : `process_banlieue_assets.py` interdit tout identifiant de scénario, lieu, personnage ou quête dans `game/scripts/`.
* **Strict GDScript 2.0** : aucun `class_name` dans `autoload/` et aucune inférence `:=` sur `.get(`, `.call(`, `JSON.parse_string` ou `[` sur l'ensemble des 24 fichiers `.gd`.
* **Convention gabarit `_`** : tout dossier `game/data/scenarios/_*` reste ignoré du sélecteur `NewGamePanel` mais validé intégralement par `--mode validate`.
* **Assemblage Modulaire (`256×526` RGBA)** : fusion CPU 4 passes dans `DataLoader.assemble_modular_pawn()` (coins `(0,0)` et `(255,525)` transparents vérifiés).

---

## 5. Couverture de Test & Validation
* **Validation statique multi-packs (`--mode validate`)** : Contrôle **7 packs** (`couvre_feu_galaxian`, `ronde_du_canal`, `greve_citroen_aulnay`, `arene_tactique_quai`, `chroniques_citadelle`, `station_omega`, `_template_scenario`), `theme.json`/`strings.json`/`equipment_slots`/`audio.json`, pions modulaires ou mono-sprite, et `0` path cassé → **0 erreur**.
* **Smoke test automatisé Godot 4.7.2 headless ([smoke\_test\_menus.gd](file:///e:/JDR/BANLIEUE/.agents/tests/smoke_test_menus.gd))** : Teste les 4 archétypes, 8 profils, Jets `2d6`, déplacement/portées/Charges `10 s` & `energy_diff`, couverts & interactifs, bascule multi-packs (y compris `chroniques_citadelle` médiéval sans radio FM), ressources/slots/ruleset dynamiques, bornes viewport `NewGamePanel` (`1280×720`), Import A/B/C et rendu modulaire IHM → **0 erreur**.
