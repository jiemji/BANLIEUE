---
name: atelier-personnages
description: >-
  Protocole d'interview guidée par les agents du Studio (Éléonore, Alex, Marcus)
  pour concevoir des personnages (PJ leader, compagnons, PNJ alliés ou ennemis/boss)
  et générer leurs fiches narratives + JSON moteur dans un monde existant.
  Activer quand l'utilisateur demande de créer des personnages, définir le casting ou lancer l'atelier personnages.
---

# Atelier Personnages — Protocole d'Interview & Génération de Casting

> **Principe** : Processus autonome utilisable sur n'importe quel monde existant (`game/worlds/<world_id>/`). **4 salves courtes**, **3 questions max par tour**, avec **Options A / B / C**. Lire d'abord le `ruleset.json` et les personnages déjà présents dans le monde cible pour calibrer les questions.

## Agents mobilisés

* **📖 Éléonore** *(pilote narratif)* : Identité, rôle dramatique, faille, relations, Crises d'autonomie, répliques (*barks*).
* **🕹️ Alex** : Caractéristiques, compétences, spécialité hors-tour ou profil IA (`ai_profiles.json`), équipement de départ.
* **⚖️ Marcus** : Complémentarité avec le reste de la bande et cohérence ludo-narrative.

---

## Déroulé en 4 Salves

### Salve 1 — Cible, Rôle & Tension Dramatique *(Éléonore + Marcus)*
1. **Monde & Scénario cible** *(si non précisé)* + **Catégorie** : *(Option A : Archétype PJ Leader ; Option B : Compagnon recrutable ; Option C : Antagoniste / Boss / PNJ clé).*
2. **Rôle & Archétype** : Qui est-il/elle en une phrase, et quelle est sa **force** principale ?
3. **Faille dramatique** : Quel défaut ou blessure complique ses choix ? *(Option A : Impulsif/orgueilleux ; Option B : Méfiant/calculateur ; Option C : Rattrapé par son passé / loyauté divisée).*

### Salve 2 — Profil Mécanique & Équipement *(Alex)*
*(Calibré sur les caractéristiques, jauges et compétences du `ruleset.json` du monde)*
1. **Répartition des caractéristiques & 2–3 compétences phares** : *(Proposer 3 archétypes chiffrés prêts à choisir A / B / C adaptés au monde).*
2. **Spécialité / Réaction hors-tour (si PJ) ou Profil IA (si Ennemi)** : *(Ex. Interposition, Moquerie, Sang-froid — ou `aggressor`, `tactician`, `defender` issu de `ai_profiles.json`).*
3. **Objet / outil signature de départ** (et capacité tactique `★` éventuelle).

### Salve 3 — Relations, Crise & Voix *(Éléonore)*
1. **Liens avec le casting existant** : Qui respecte-t-il, qui soupçonne-t-il, envers qui a-t-il une dette ?
2. **Crise d'autonomie (si PJ)** : Que fait ce personnage quand sa jauge critique tombe sous le seuil ? *(Option A : Fuit/se replie ; Option B : Charge sans réfléchir ; Option C : Règle ses comptes / sabote).*
3. **2–3 répliques signature (*barks*)** ou tics de langage.

### Salve 4 — Apparence & Rendu Pion *(Éléonore + Marcus)*
1. **Silhouette & tenue** (description concise réutilisable ensuite par `atelier-style-graphique` ou `banlieue-asset-artist`).
2. **Mode de rendu dans le moteur** : *(Option A : Modulaire 3 couches `head/top/bottom` ; Option B : Mono-sprite `sprite` ; Option C : Spritesheet ou `model_3d`).*
3. **Feu vert** avant écriture.

---

## Livrables générés après validation

1. **Fiche narrative** : ajout/mise à jour dans `docs/personnages_<world_id>.md`
2. **Données moteur** :
   * Entrée dans `game/worlds/<world_id>/scenarios/<scen>/characters/characters.json`
   * Si archétype jouable : entrée dans `player_profiles.json`
3. **Vérification automatique** :
   ```powershell
   python "tools/validate_world.py" --world <world_id>
   ```
