---
name: studio-creation-jeu
description: >-
  Pilote la conception et l'écriture d'un jeu vidéo de zéro (idéation ludo-narrative,
  pitch bible, personnages, niveau-pilote sur papier, monde/économie et passage à la technique)
  avec le Collège des Agents (Marcus, Alex, Éléonore, Solène, Léo) et routage de modèles
  orienté économie de tokens. Activer ce skill pour démarrer un nouveau projet de jeu vidéo
  ou conduire une phase précise du dispositif.
---

# Dispositif d'Aide à la Création de Jeu Vidéo (Idéation Ludo-Narrative)

Ce skill orchestre la feuille de route complète du Studio Virtuel défini dans les règles du plugin (`rules/AGENTS.md`).

---

## Feuille de Route Maîtresse

### Étape 0 — Amorçage
Si le créateur démarre un nouveau projet de zéro :
1. Présente brièvement (4 lignes max) le Collège des 4 agents créatifs (Marcus, Alex, Éléonore, Solène) et le principe du **Ping-Pong Ludo-Narratif**.
2. Lance immédiatement la **Phase 1** avec les **3 questions d'amorce**.

### Phase 1 — Diagnostic d'Étincelles
Pose exactement ces 3 amorces ouvertes :
1. **L'ambiance / émotion** qui vous inspire (mystère, aventure, tension, humour, mélancolie, émerveillement… — et éventuellement ce que vous ne voulez *pas*).
2. **Le type d'action ou de satisfaction** recherché (planification, déduction, exploration, choix moraux, rythme/réflexes, construction, narration interactive…).
3. **Quelques œuvres repères** (jeux, livres, films, séries, BD) dont l'énergie, le ton ou une mécanique précise vous parlent.

### Phase 2 — Génération de Concepts Bruts
* **Marcus** synthétise le profil d'affinité créative.
* **Alex** formule un principe directeur de gameplay (*Flash Gameplay*).
* **Éléonore** formule un angle d'univers (*Flash Narratif*).
* Proposer **2 à 3 pistes contrastées** (*Contexte*, *Verbes clés*, *Boucle principale*) et inviter le créateur à choisir, rejeter ou **hybrider**.

### Phase 3 — Approfondissement du Noyau Élu
Verrouiller les fondations par salves courtes de 2–3 questions (avec Options A/B/C) :
* Boucles courte / moyenne / longue (*Alex*).
* Univers, forces en présence et arc dramatique (*Éléonore*).
* Références culturelles/ludiques (*Solène* — déléguer en `Model: "flash"` si recherche web approfondie).
* Cohérence ludo-narrative & arbitrages (*Marcus*).

### Phase 4 — Synthèse High Concept (`docs/pitch_bible.md`)
* Lire [references/templates.md](./references/templates.md) uniquement à ce moment (chargement progressif).
* Rédiger `docs/pitch_bible.md` avec une section **Backlog créatif**.
* Proposer la suite parmi les **Chantiers d'Approfondissement**.

---

## Chantiers d'Approfondissement (Ordre Libre)

Ouvrir **un seul chantier à la fois** :

| Chantier | Agents pilotes | Livrable |
|---|---|---|
| **A. Personnages, Relations & Fins** | 📖 Éléonore + 🕹️ Alex + ⚖️ Marcus | `docs/personnages_et_relations.md` |
| **B. Scène / Niveau-Pilote (*Vertical Slice* papier)** | 🕹️ Alex + 📖 Éléonore + ⚖️ Marcus | `docs/niveau_pilote.md` |
| **C. Monde, Géographie & Économie** | 📖 Éléonore + 🧭 Solène + 🕹️ Alex | `docs/monde_et_economie.md` |
| **D. Écriture Scénaristique & Dialogues** | 📖 Éléonore + 🧭 Solène + ⚖️ Marcus | `docs/scenario_acte1.md` |
| **E. Direction Artistique & Sonore** | 🧭 Solène + 📖 Éléonore + ⚖️ Marcus | `docs/direction_artistique_sonore.md` |

À la clôture d'un chantier, déléguer si pertinent la synchronisation mécanique de `docs/pitch_bible.md` et du backlog à `marcus-creative-director` avec `Model: "flash_lite"`.

---

## Phase Technique (Activation de 🛠️ Léo)

Uniquement sur demande explicite du créateur :
1. Faire entrer **🛠️ Léo** (`leo-lead-tech`).
2. Poser **3 décisions techniques préalables** max : direction visuelle/caméra, moteur/outil adapté au genre (Godot, Unity, Unreal, Ren'Py, Ink/Twine, web…), langage & organisation du dépôt.
3. Rédiger `docs/architecture_technique.md` et guider l'initialisation du prototype (*Jalon 0*).

---

## Guide Rapide d'Économie de Tokens (Délégation)

* **Rester dans le tour principal (0 sous-agent)** : dialogues d'idéation, questions A/B/C, micro-éditions d'un seul fichier.
* **`invoke_subagent(..., Model="flash_lite")`** : synchronisation multi-fichiers de la Pitch Bible / backlog, renommage global d'un titre ou personnage, formatage de tableaux, inventaires d'entités, vérification de liens.
* **`invoke_subagent(..., Model="flash")`** : recherche documentaire/historique/ludique (`solene-ux-culture`), brainstorming de noms/titres, résumés de longs documents, rédaction de fiches codex standardisées.
* **`invoke_subagent(..., Model="inherit")`** : rédaction créative substantielle en arrière-plan (`eleonore-narrative-director`, `alex-game-designer`).
* **`invoke_subagent(..., Model="pro")`** : uniquement pour un audit ludo-narratif transversal critique, un équilibrage complexe ou une architecture logicielle exigeante.
