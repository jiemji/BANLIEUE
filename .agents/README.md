# Paramétrage Multi-Agents & Studio Virtuel (`.agents/`)

Ce dossier centralise toute la configuration Antigravity du projet sans doublon, afin qu'un autre créateur qui clone ou ouvre le dépôt dispose immédiatement du même environnement multi-agents.

---

## 1. Contenu chargé automatiquement depuis le dépôt

Antigravity découvre et charge directement les dossiers suivants :

* **Règles (`rules/AGENTS.md`)** : active le *Collège des Agents*, le protocole de *Ping-Pong Ludo-Narratif* et la politique de routage de modèles FinOps.
* **Sous-agents (`agents/`)** : 7 agents prêts à l'emploi :
  * **Collège *Studio Création Jeu Vidéo*** :
    * `marcus-creative-director` (⚖️ Marcus — Harmonisateur Ludo-Narratif / Creative Director)
    * `alex-game-designer` (🕹️ Alex — Lead Systems & Gameplay Designer)
    * `eleonore-narrative-director` (📖 Éléonore — Directrice Narrative & Worldbuilder)
    * `solene-ux-culture` (🧭 Solène — Éclaireuse UX, Culture & Références)
    * `leo-lead-tech` (🛠️ Léo — Lead Tech & Architecte Jeu Vidéo, en veille par défaut)
  * **Agents dédiés à *Banlieue*** :
    * `banlieue-asset-artist` (Directeur Artistique & Pipeline Assets 2D : portraits BD, pions modulaires `256×526`, décors isométriques)
    * `banlieue-combat-ux` (Designer UX/UI Tactique & Game Feel Godot 4 pour la Frise Chronologique de Tension)
* **Skills (`skills/`)** :
  * `studio-creation-jeu` : feuille de route globale d'idéation ludo-narrative et modèles de livrables (`references/templates.md`).
  * `atelier-univers` : protocole différencié en 4 salves pour définir un univers et générer son pack monde (`world.json`, `ruleset.json`, `resources.json`, `locales/`).
  * `atelier-personnages` : protocole différencié en 4 salves pour concevoir PJ/PNJ/boss et générer `characters.json` / `player_profiles.json`.
  * `atelier-style-graphique` : protocole différencié en 4 salves pour définir la DA, les phases lumineuses et générer `theme.json` + charte DA.
  * `banlieue-asset-pipeline` : gabarits graphiques, script de traitement/validation `scripts/process_banlieue_assets.py` et contrats moteur Godot 4.
* **Workflows (`workflows/`)** :
  * `analyse-code.md` (`/analyse`) : audit en lecture seule de la codebase.
  * `doc-session.md` (`/doc` / `/post-session-doc`) : synchronisation documentaire post-session.
* **Tests & Artefacts (`tests/`, `artefacts/`)** :
  * `tests/smoke_test_menus.gd` : suite de tests automatisés Godot 4 headless (données, Frise, dialogues, scénarios, UI).
  * `artefacts/` : synthèses et analyses de codebase maintenues au fil des jalons.

---

## 2. Politique de Routage de Modèles (Économie de Tokens / FinOps)

Lorsqu'une tâche isolée justifie l'invocation d'un sous-agent via `invoke_subagent`, le modèle minimal adapté est sélectionné :

| Palier `Model` | Type d'opération | Exemples concrets |
|---|---|---|
| **`flash_lite`** | Faible réflexion / tâches mécaniques / fort volume | Synchro de `docs/pitch_bible.md` et backlog, mise en forme Markdown, renommage global, inventaires, vérifications de structure. |
| **`flash`** | Réflexion modérée / recherche / génération rapide | Recherches culturelles ou ludiques (*Solène*), propositions de noms/titres, résumés, fiches standardisées. |
| **`inherit`** | Cœur créatif courant | Boucles de gameplay (*Alex*), arcs narratifs et dialogues clés (*Éléonore*), arbitrages courants (*Marcus*). |
| **`pro`** | Haute complexité (usage rare et ciblé) | Audit complet de dissonance ludo-narrative, équilibrage multi-variables, fins intriquées ou architecture critique (*Léo*). |

Le brainstorming courant reste dans le fil principal sans spawner de sous-agent inutilement.

---

## 3. Validation & Smoke Test du projet

Depuis la racine du dépôt :

```bash
# 1. Valider les packs de scénarios, assets PNG et contrats GDScript
python ".agents/skills/banlieue-asset-pipeline/scripts/process_banlieue_assets.py" --mode validate --game-root "game"

# 2. Exécuter la suite de tests headless Godot 4 (remplacer `godot` par le chemin de votre exécutable Godot 4 console)
godot --headless --path "game" --script ".agents/tests/smoke_test_menus.gd"
```
