---
name: post-session-doc
description: >
  Workflow automatisé de documentation post-session de coding. Se déclenche quand
  l'utilisateur tape "/doc" ou demande de documenter les changements, mettre à jour
  la doc, faire le bilan de la session, synchroniser la documentation, ou finaliser
  la session. Exécute une séquence d'étapes automatisées pour mettre à jour tous
  les artefacts documentaires du projet.
---

# Workflow : /doc — Documentation Post-Session

Tu vas exécuter un workflow automatisé en **6 étapes séquentielles** pour documenter les changements effectués pendant la session de coding. Chaque étape produit des mises a jour ciblées sur les artefacts du projet et le code.

> **Règle absolue** : Ce workflow ne modifie JAMAIS la logique du code source. Les seules modifications autorisées sur les fichiers source (js/, css/, etc.) sont des ajouts ou des mises à jour de commentaires (JSDoc, inline comments). Pour le reste, il ne touche qu'aux fichiers de documentation (docs/, .agents/artefacts/).

---

## Étape 1 — Détecter les changements de la session

**But** : Comprendre ce qui a changé pendant la session pour savoir quoi documenter.

**Actions** :
1. Executer `git status` pour voir les fichiers modifies, ajoutes ou supprimés
2. Executer `git diff --stat` pour mesurer l'ampleur des changements (lignes ajoutées/supprimées par fichier)
3. Executer `git diff --name-only` pour lister les fichiers impactés
4. Si pas de Git ou si le diff est vide, consulter le transcript de la conversation pour identifier les fichiers modifiés
5. Classer les changements par catégorie :
   - **Structure** : Nouveaux fichiers/modules, fichiers supprimés, renommages
   - **Feature** : Nouvelles fonctionnalités ajoutées
   - **Fix** : Bugs corriges
   - **Refactor** : Code réorganisé sans changement de comportement
   - **Style** : Changements CSS/UI uniquement
   - **Config** : Changements de configuration

**Résultat** : Liste classifiée des changements avec les fichiers impactés.

---

## Étape 2 — Mettre à jour la JSDoc et les commentaires du code

**But** : S'assurer que le code source modifié pendant la session est bien documenté en interne.

**Actions** :
1. Parcourir la liste des fichiers sources modifiés ou créés (`.js`).
2. Pour chaque fichier, vérifier si les nouvelles fonctions, classes ou blocs de logique complexe possèdent des commentaires JSDoc ou inline.
3. Utiliser les outils d'édition de fichier pour rajouter la JSDoc manquante sur les nouvelles fonctions (description, @param, @returns) ou expliquer les blocs complexes nouvellement créés.
4. **Attention :** Ne modifier que les commentaires. Ne JAMAIS toucher à la logique du code.

**Résultat** : Les fichiers sources modifiés sont documentés avec de la JSDoc à jour.

---

## Étape 3 — Mettre à jour le CHANGELOG

**But** : Ajouter une entrée dans l'historique des changements.

**Actions** :
1. Lire le debut de `docs/CHANGELOG.md` pour identifier le format et la dernière version
2. Déterminer le numéro de version :
   - **Patch** (x.y.Z+1) : corrections de bugs, refactoring, optimisations
   - **Minor** (x.Y+1.0) : nouvelle feature, changement d'UI significatif
   - **Sous-version** (x.y.z.N) : micro-changements dans la meme session
   - Demander a l'utilisateur si le choix est ambigu
3. Générer l'entrée CHANGELOG en respectant le format existant :

```markdown
## [VERSION] - YYYY-MM-DD
### catégorie (Feature / Fix / Refactor / UI-UX / Performance)
- **Titre court** : Description détaillée du changement.
  - Sous-detail si necessaire.
  - Fichiers impactes : `fichier1.js`, `fichier2.js`.
```

4. Insérer la nouvelle entrée en HAUT du fichier (après le titre et la description)
5. S'assurer que le style est cohérent avec les entrees existantes (même niveau de détail, mêmes catégories)

**Résultat** : CHANGELOG mis a jour avec la nouvelle version.

---

## Étape 4 — Mettre à jour PROJECT_KNOWLEDGE

**But** : Garder la documentation technique de reference synchronisée avec le code.

**Actions** :
1. Lire `docs/PROJECT_KNOWLEDGE.md` (ou `.agents/artefacts/PROJECT_KNOWLEDGE.md`)
2. Vérifier si les changements de la session impactent :
   - **Section 1 (Stack)** : Nouvelle librairie ajoutée ? Dependance retirée ?
   - **Section 2 (Architecture)** : Nouveau module créé ? Fichier supprimé ? Reorganisation ?
   - **Sections Modules** : Nouveau comportement dans un module existant ? Nouveau sous-module ?
3. Si des changements sont necessaires :
   - mettre à jour les sections concernees
   - mettre à jour la ligne de version en tête de document : `> **Version courante : X.Y.Z** --- Mise a jour : YYYY-MM-DD`
4. Si aucun changement n'impacte l'architecture, **ne pas toucher** au fichier (le noter dans le bilan)

**Résultat** : PROJECT_KNOWLEDGE synchronisé ou explicitement marque comme "pas d'impact".

---

## Étape 5 — Mettre à jour synthesis.md et codebase_analysis.md

**But** : Garder les artefacts agents a jour pour que les futures sessions partent sur de bonnes bases.

### 5a. synthesis.md (.agents/artefacts/synthesis.md)

1. Lire le fichier existant
2. Vérifier si les changements impactent :
   - **Section 4 (Modules)** : Nouveau module ou comportement significatif ?
   - **Section 5 (Dernières Améliorations)** : Toujours — ajouter/remplacer les changements recents
   - **Statut du Code** (derniere ligne) : mettre à jour si pertinent
3. mettre à jour la section "Dernières Améliorations" avec un resume des changements de la session
4. Ne PAS modifier les sections 1-3 sauf si l'architecture a fondamentalement change

### 5b. codebase_analysis.md (.agents/artefacts/codebase_analysis.md)

1. Lire le fichier existant
2. Évaluer si les changements justifient une mise a jour :
   - **Nouveau module/composant** : Ajouter dans la fiche d'identite, le diagramme, le guide
   - **Fichier volumineux refactoré** : mettre à jour le tableau des fichiers et le score
   - **Nouveau pattern introduit** : Ajouter dans les conventions
   - **Tests ajoutes** : mettre à jour le score de testabilite
3. Si les changements sont mineurs (fix, ajustements CSS), **ne pas toucher** au fichier
4. Si les changements sont structurels, mettre à jour les sections impactees uniquement

**Résultat** : Artefacts agents synchronises.

---

## Étape 6 — Produire le bilan de session

**But** : créér un résumé clair et exploitable de tout ce qui a été fait ET documenté.

**Action** : Afficher un bilan structure directement dans la conversation (pas d'artefact) :

```
## Bilan de Session

### Changements effectués
- [liste des changements codes]

### Fichiers sources commentés (JSDoc)
- [liste des fichiers .js dont la documentation a été mise à jour]

### Documentation mise a jour
- [ ] CHANGELOG.md : vX.Y.Z ajoute
- [ ] PROJECT_KNOWLEDGE.md : [sections mises a jour ou "pas d'impact"]
- [ ] synthesis.md : [sections mises a jour ou "pas d'impact"]
- [ ] codebase_analysis.md : [sections mises a jour ou "pas d'impact"]

### Fichiers documentés
| Document | Action | Detail |
|----------|--------|--------|
| code source (.js) | Commenté | Ajout JSDoc sur les nouveautés |
| docs/CHANGELOG.md | Mis a jour | Nouvelle entree vX.Y.Z |
| docs/PROJECT_KNOWLEDGE.md | Inchangé | Pas d'impact structurel |
| .agents/artefacts/synthesis.md | Mis a jour | Section 5 rafraichie |

### Prochaines actions suggérées
- [si applicable : tests a ecrire, refactoring a prevoir, doc manquante]
```

---

## Règles de Comportement

1. **Exécute les 6 étapes dans l'ordre** sans demander de confirmation entre les etapes
2. **Affiche un message de progression** au debut de chaque étape : `### Étape X/6 — [Nom]`
3. **Respecte le style existant** de chaque document (format CHANGELOG, structure PROJECT_KNOWLEDGE, ton de synthesis.md, conventions JSDoc)
4. **Sois conservateur** : ne mets a jour que ce qui est réellement impacte. Un changement CSS mineur ne justifie pas de réécrire PROJECT_KNOWLEDGE
5. **Garde la cohérence** : si le meme fichier existe dans `docs/` et `.agents/artefacts/`, mettre à jour la version dans `docs/` ET copier dans `.agents/artefacts/` si applicable (PROJECT_KNOWLEDGE uniquement)
6. **Pose une question** si le numéro de version est ambigu (patch vs minor)
7. **En cas de doute sur l'ampleur des changements**, privilegie la sous-documentation a la sur-documentation. Il vaut mieux un CHANGELOG precis qu'un PROJECT_KNOWLEDGE gonfle de details inutiles

---

## Cas Particuliers

### Session sans commit Git
Si `git status` ne montre rien (tout est deja commit) :
1. Consulter l'historique de la conversation pour reconstituer les changements
2. Utiliser `git log -5 --oneline` pour voir les derniers commits
3. Documenter a partir du dernier commit non-documenté

### Plusieurs features dans la meme session
créér une seule entree CHANGELOG avec des sous-sections par feature, pas une entree par feature.

### Refactoring pur (aucune feature)
créér une entree CHANGELOG sous la catégorie "Refactoring" et ne pas incrémenter la version minor.

### Documentation déjà à jour
Si les documents sont déjà à jour (la version CHANGELOG correspond aux fichiers modifies), le signaler dans le bilan et ne rien modifier.