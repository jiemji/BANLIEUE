---
name: codebase-onboarding
description: >
  Workflow automatisé d'analyse de codebase. Se déclenche quand l'utilisateur tape
  "/analyse" ou demande d'analyser un projet, comprendre une codebase, faire un état
  des lieux du code, se préparer à coder, ou faire un onboarding codebase.
  Exécute une séquence d'étapes automatisées pour produire un rapport structuré.
---

# Workflow : /analyse — Onboarding Codebase

Tu vas exécuter un workflow automatisé en **6 étapes séquentielles**. Chaque étape produit des données qui alimentent la suivante. Ne saute aucune étape. Exécute les actions de chaque étape sans demander la permission.

> **Règle absolue** : NE MODIFIE AUCUN FICHIER du projet pendant ce workflow. Tu es en mode **lecture seule**.

---

## Étape 1 — Vérifier les connaissances existantes

**But** : Ne pas refaire un travail déjà fait.

**Actions** :
1. Chercher dans le workspace un dossier `.agents/` ou `docs/` contenant de la documentation existante
2. Vérifier s'il existe un `README.md`, `ARCHITECTURE.md`, `CHANGELOG.md`, `PROJECT_KNOWLEDGE.md`, `codebase_analysis.md` ou tout document équivalent
3. Lire les fichiers de documentation trouvés (partiellement si très longs, en se concentrant sur les sections d'architecture et de conventions)
4. Vérifier les Knowledge Items (KI) disponibles dans le contexte

**Résultat** : Liste des connaissances déjà documentées à ne pas redécouvrir, et liste des lacunes à combler.

---

## Étape 2 — Scanner la structure du projet

**But** : Cartographier l'arborescence et identifier la stack technique.

**Actions** :
1. `list_dir` sur la racine du projet
2. `list_dir` sur chaque sous-dossier majeur identifié (src/, js/, lib/, components/, config/, etc.)
3. Identifier le point d'entrée (`package.json` → `main`/`scripts`, ou `index.html`, ou `main.js`)
4. Lire le `package.json` (si présent) pour extraire les dépendances et scripts
5. Identifier les fichiers de configuration (tsconfig, .eslintrc, vite.config, etc.)
6. Si c'est un projet sans package.json (vanilla), identifier les dépendances CDN dans l'index.html

**Résultat** : Arbre de fichiers annoté + fiche d'identité technique.

---

## Étape 3 — Analyser l'architecture et le flux de données

**But** : Comprendre comment les modules communiquent entre eux.

**Actions** :
1. Lire le fichier point d'entrée principal (main.js, App.js, index.js, etc.)
2. `grep_search` les patterns d'import/export pour cartographier les dépendances entre modules :
   - `import` (ES Modules)
   - `require` (CommonJS)
3. Identifier le pattern de gestion d'état :
   - `grep_search` pour : `store`, `state`, `dispatch`, `subscribe`, `emit`, `on(`, `addEventListener`, `localStorage`, `sessionStorage`
4. Lire les fichiers core/state en diagonale pour comprendre le flux de données
5. Identifier les points de persistance (localStorage, IndexedDB, fichiers, API)
6. Identifier les appels externes (fetch, XMLHttpRequest, axios)

**Résultat** : Graphe de dépendances + description du flux de données principal.

---

## Étape 4 — Identifier les conventions et patterns

**But** : Comprendre le "style maison" pour s'y conformer lors de futures interventions.

**Actions** :
1. Ouvrir 3 à 5 fichiers représentatifs de différentes couches (un core, un module, un composant, un utilitaire)
2. Observer et noter pour chaque fichier :
   - Convention de nommage (variables, fonctions, classes, fichiers)
   - Style d'export (default vs named, un export vs multiple)
   - Gestion des erreurs (try/catch, return null, throw)
   - Commentaires (JSDoc, inline, aucun)
   - Pattern async (callbacks, promises, async/await)
3. `grep_search` pour les patterns récurrents :
   - `class ` → OOP ou composants ?
   - `function ` vs `const.*=>` → style fonctionnel ou déclaratif ?
   - `console.log` → debug restant ?
   - `TODO|FIXME|HACK|XXX|TEMP` → dette technique ?
4. Si CSS présent : ouvrir 1-2 fichiers CSS pour identifier la méthodologie (variables, BEM, etc.)

**Résultat** : Liste de conventions à suivre + patterns identifiés.

---

## Étape 5 — Évaluer la qualité et les risques

**But** : Identifier les zones fragiles et la dette technique.

**Actions** :
1. `grep_search` sur tout le projet pour les marqueurs de dette :
   - `TODO`, `FIXME`, `HACK`, `XXX`, `WORKAROUND`, `TEMP`
2. Identifier les fichiers les plus volumineux (potentiels God Objects) :
   - Utiliser `list_dir` récursivement et repérer les fichiers > 500 lignes estimées par la taille en bytes
3. Identifier les fichiers avec le plus d'imports entrants (couplage fort) :
   - `grep_search` sur le nom de chaque module core pour voir qui l'importe
4. Vérifier l'existence de tests :
   - Chercher les dossiers `test/`, `tests/`, `__tests__/`, `spec/`
   - `grep_search` pour `describe(`, `it(`, `test(`, `expect(`
5. Vérifier la présence de validation de données :
   - `grep_search` pour `typeof`, `instanceof`, `schema`, `validate`, `assert`
6. Attribuer un score de maintenabilité :
   - Lisibilité (1-5)
   - Séparation des responsabilités (1-5)
   - Cohérence des conventions (1-5)
   - Documentation (1-5)
   - Testabilité (1-5)
   - Extensibilité (1-5)

**Résultat** : Cartographie des risques + score de maintenabilité.

---

## Étape 6 — Produire le rapport final

**But** : Consolider toutes les découvertes dans un artefact structuré exploitable.

**Action** : Créer (ou mettre à jour) le fichier `codebase_analysis.md` **dans le workspace du projet analysé**, au chemin `.agents/artefacts/codebase_analysis.md`.

> **Pourquoi dans le workspace ?**
> - Le rapport **persiste** entre les conversations
> - Il est **versionné** avec le projet (Git)
> - Les **futurs agents** peuvent le lire automatiquement via les Knowledge Items
> - Il reste **attaché au projet** même si la conversation est fermée
>
> Si le dossier `.agents/artefacts/` n'existe pas, le créer.
> Si un fichier `codebase_analysis.md` existe déjà, le **remplacer** avec les données fraîches (l'ancien sera dans l'historique Git).

Le rapport doit suivre la structure suivante :

```markdown
# 📋 Rapport d'Analyse — [Nom du Projet]

> Généré le [date] — Version [version du projet]

## 1. Fiche d'Identité

| Propriété | Valeur |
|-----------|--------|
| **Type** | [webapp / API / CLI / lib / monorepo] |
| **Stack** | [langages, frameworks, libs principales] |
| **Version** | [version actuelle] |
| **Taille estimée** | [nombre de fichiers JS/TS, estimation lignes] |
| **Build system** | [oui/non — quel outil] |
| **Tests** | [oui/non — framework, couverture estimée] |
| **Persistance** | [localStorage / IndexedDB / API / fichiers] |
| **Point d'entrée** | [chemin du fichier principal] |

## 2. Architecture

### Diagramme

[Diagramme Mermaid graph TD montrant les couches et leurs relations]

### Description des couches

[Pour chaque couche : responsabilité, fichiers clés, dépendances]

## 3. Flux de Données

[Schéma du flux principal : action utilisateur → traitement → persistence → UI update]

## 4. Conventions du Projet

> [!IMPORTANT]
> Respecter ces conventions pour toute future intervention.

| Aspect | Convention |
|--------|-----------|
| **Nommage variables** | [camelCase / snake_case / etc.] |
| **Nommage fichiers** | [PascalCase / kebab-case / etc.] |
| **Modules** | [ES Modules / CommonJS] |
| **Exports** | [default / named / mixte] |
| **Async** | [async/await / Promises / callbacks] |
| **Erreurs** | [try/catch / return null / throw] |
| **Commentaires** | [JSDoc / inline / aucun] |
| **CSS** | [BEM / variables CSS / Tailwind / etc.] |

### Patterns Architecturaux Identifiés
[Liste des design patterns utilisés avec exemples de fichiers]

## 5. Dépendances Clés

| Dépendance | Rôle | Type |
|-----------|------|------|
| [nom] | [ce qu'elle fait] | [npm / CDN / vendored] |

## 6. Points d'Attention

> [!WARNING]
> Zones à risque identifiées

### Dette Technique
[TODO/FIXME trouvés, avec localisation]

### Zones Fragiles
[Fichiers volumineux, couplage fort, God Objects]

### Absences Notables
[Tests manquants, validation absente, documentation lacunaire]

## 7. Score de Maintenabilité

| Critère | Score | Justification |
|---------|-------|---------------|
| Lisibilité | ⭐⭐⭐⭐☆ | [raison] |
| Séparation des responsabilités | ⭐⭐⭐⭐☆ | [raison] |
| Cohérence des conventions | ⭐⭐⭐⭐☆ | [raison] |
| Documentation | ⭐⭐⭐☆☆ | [raison] |
| Testabilité | ⭐⭐☆☆☆ | [raison] |
| Extensibilité | ⭐⭐⭐⭐☆ | [raison] |

## 8. Guide d'Intervention Rapide

### Pour ajouter une feature
1. Créer le fichier dans `[dossier approprié]`
2. Suivre le pattern de `[fichier modèle à copier]`
3. Enregistrer le module dans `[point d'entrée/routeur]`
4. Connecter au store via `[méthode de connexion]`

### Pour corriger un bug
1. Identifier le module responsable via `[stratégie]`
2. Vérifier les effets de bord dans `[modules liés]`
3. Tester la correction avec `[méthode de test]`

### Pour refactorer
> [!CAUTION]
> Zones prioritaires pour un refactoring (par ordre d'impact) :

1. [Zone 1 — raison]
2. [Zone 2 — raison]
3. [Zone 3 — raison]

## 9. Checklist Pré-Intervention

- [ ] J'ai lu et compris l'architecture du projet
- [ ] J'ai identifié les modules impactés par mon changement
- [ ] Je respecte les conventions du projet (nommage, patterns, style)
- [ ] J'ai un plan pour valider mes changements (tests, vérification manuelle)
- [ ] J'ai identifié les effets de bord potentiels
- [ ] Je ne mélange pas refactoring et ajout de feature
```

---

## Consignes de Comportement

1. **Exécute les 6 étapes dans l'ordre** sans demander de confirmation entre les étapes
2. **Affiche un message de progression** au début de chaque étape : `### 🔍 Étape X/6 — [Nom de l'étape]`
3. **Adapte la profondeur** à la taille du projet :
   - Petit projet (< 20 fichiers) : passe moins de temps sur les étapes 3 et 5
   - Gros projet (> 100 fichiers) : concentre-toi sur les modules core et les plus gros fichiers
4. **Ne duplique pas** les connaissances déjà présentes dans la documentation existante — référence-les
5. **Sois concret** : donne toujours des noms de fichiers, des numéros de ligne, des exemples de code
6. **Termine par un résumé oral** des 3 points les plus importants à retenir avant d'intervenir sur ce projet

