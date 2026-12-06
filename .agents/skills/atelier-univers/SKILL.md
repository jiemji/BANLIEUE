---
name: atelier-univers
description: >-
  Protocole d'interview guidée par les agents du Studio (Éléonore, Alex, Solène, Marcus)
  pour définir un nouvel univers de zéro et générer sa structure monde compatible moteur
  (world.json, ruleset.json, resources.json, ai_profiles.json, locales, scenario.json).
  Activer quand l'utilisateur demande de définir un univers, créer un monde ou lancer l'atelier univers.
---

# Atelier Univers — Protocole d'Interview & Génération de Monde

> **Principe** : Interview en **4 salves courtes** dans le fil principal (zéro sous-agent pendant le dialogue pour économiser les tokens). **3 questions max par tour**, toujours accompagnées d'**Options A / B / C** concrètes.

## Agents mobilisés

* **📖 Éléonore** *(pilote principal)* : Cadre, époque, tonalité, conflit central, factions, thèmes.
* **🕹️ Alex** : Traduction immédiate en règles (`ruleset.json`, dés, jauges, ressources, combat).
* **🧭 Solène** : Références culturelles/ludiques, lexique diégétique (`locales/fr.json`).
* **⚖️ Marcus** : Arbitrage ludo-narratif, synthèse finale et génération des fichiers.

---

## Déroulé en 4 Salves

### Salve 1 — Étincelle, Époque & Tonalité *(Éléonore + Solène)*
1. **Cadre & époque** : Quel type de monde voulez-vous explorer ? *(Option A : Contemporain / rétro-historique ancré ; Option B : Fantasy / uchronie / mystère ; Option C : Sci-fi / post-apo / orbital — ou votre idée libre).*
2. **Émotion dominante & tabous** : Quelle sensation doit dominer les scènes ? *(Ex. tension feutrée, débrouille solidaire, horreur cosmique, satire politique… + ce que vous refusez).*
3. **2–3 œuvres repères** (jeux, livres, films, BD) dont l'atmosphère vous parle.

### Salve 2 — Conflit, Factions, Géographie & Temps *(Éléonore + Alex)*
1. **Conflit central & 2–4 factions** : Qui détient le pouvoir, qui résiste, qui profite du chaos ?
2. **Échelle de la carte (`map_stack` / `max_map_zoom_level`)** : *(Option A : Un bâtiment / huis clos à 1–2 niveaux ; Option B : Un quartier / ville à 3 niveaux ; Option C : Un continent / secteur spatial à 4+ niveaux).*
3. **Cycle temporel (`phases`)** : Quelles phases rythment le jeu ? *(Ex. `day` / `twilight` / `night`, ou `veille` / `alerte` / `couvre_feu`, ou personnalisé).*

### Salve 3 — Moteur de Règles (`ruleset.json` & `resources.json`) *(Alex + Marcus)*
1. **Système de dés (`dice.mode`)** : *(Option A : `sum` `2d6` + stat ; Option B : `d100_under` façon BRP/Cthulhu ; Option C : `pool` de d6 à succès).*
2. **Jauges & vulnérabilité (`gauges.mode`)** : *(Option A : `per_stat` multi-jauges Corps/Esprit/etc. ; Option B : `single_pool` barre de PV unique).*
3. **Ressources clés (`resources.json`)** : Quelles 2–3 ressources l'équipe gère-t-elle ? *(Ex. Crédits + Réputation + Oxygène, ou Or + Vivres + Faveurs).*

### Salve 4 — Identité, Lexique & Feu Vert *(Solène + Marcus)*
1. **Titre & `world_id`** (snake_case, ex. `station_omega`, `cites_brume`).
2. **Premier scénario** : Quel titre et point de départ pour le scénario d'ouverture ?
3. **Validation** : Marcus présente le résumé complet (Univers + Règles + Lexique) et demande le feu vert pour écrire les fichiers.

---

## Livrables générés après validation

1. **Documentation créative** : `docs/univers_<world_id>.md`
2. **Pack Monde moteur** sous `game/worlds/<world_id>/` :
   * `world.json` (`id`, `title`, `subtitle`, `default_scenario`, `scenarios_dir`)
   * `shared_rules/ruleset.json`, `shared_rules/resources.json`, `shared_rules/ai_profiles.json`
   * `scenarios/<first_scenario>/scenario.json` & `locales/fr.json`
3. **Vérification automatique** :
   ```powershell
   python "tools/validate_world.py" --world <world_id>
   ```
4. **Enchaînement suggéré** : Proposer d'ouvrir `atelier-personnages` ou `atelier-style-graphique` (ou d'enchaîner directement).
