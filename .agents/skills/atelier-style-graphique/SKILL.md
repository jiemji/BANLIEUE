---
name: atelier-style-graphique
description: >-
  Protocole d'interview guidée (Directeur Artistique, Solène, Marcus) pour définir la direction
  artistique complète d'un monde (style graphique, palette, typographie, ambiances lumineuses,
  post-process, format des pions/décors) et générer theme.json + charte DA.
  Activer quand l'utilisateur demande de définir un style graphique, une DA ou un thème visuel.
---

# Atelier Style Graphique — Protocole d'Interview & Génération de Charte DA

> **Principe** : Processus autonome pour doter n'importe quel monde d'une identité visuelle et d'un `theme.json` complet sans toucher au code moteur. **4 salves courtes**, **3 questions max par tour**, avec **Options A / B / C**.

## Agents mobilisés

* **🎨 Directeur Artistique** *(posture agnostique multi-mondes)* : Trait, lumière, shaders, gabarits pions/décors, prompts de génération.
* **🧭 Solène** : Références visuelles, ergonomie HUD, lisibilité des jauges et contrastes.
* **⚖️ Marcus** : Cohérence entre l'ambiance visuelle et le ton du monde.

---

## Déroulé en 4 Salves

### Salve 1 — Trait, Rendu & Références *(DA + Solène)*
1. **Famille graphique** : Quelle esthétique principale ? *(Option A : BD Ligne Claire / encrage net ; Option B : Peinture / aquarelle / gravure sombre ; Option C : Pixel-art HD / low-poly stylisé — ou autre).*
2. **Contours & ombres** : *(Option A : Trait noir marqué et aplats francs ; Option B : Lavis doux sans contour ; Option C : Néon / contraste dur).*
3. **2–3 références visuelles** (BD, films d'animation, jeux, illustrateurs).

### Salve 2 — Palette UI, Jauges & Typographie *(Solène + DA)*
1. **Dominante chromatique UI (`theme.json["colors"]`)** : *(Option A : Sombre minéral + accent chaud ; Option B : Parchemin / sépia / encre ; Option C : Terminal / néon froid — ou vos 2–3 couleurs clés).*
2. **Couleurs des jauges (`gauge_colors`) & paliers d'action (`action_tier_colors`)** : Souhaitez-vous le standard lisible (vert/bleu/orange) ou une palette thématique dédiée ?
3. **Typographie & widgets HUD (`fonts`, `features`)** : Police lisible sans-serif, serif éditoriale, ou monospace ? Quels widgets HUD afficher (`show_radio_widget`, etc.) ?

### Salve 3 — Lumière par Phase & Post-Process *(DA + Marcus)*
1. **Ambiances par phase (`theme.json["phases"]`)** : Comment évoluent soleil et ambiance entre vos phases (ex. `day` / `twilight` / `night`) ? *(Proposer 3 presets contrastés A / B / C : couleurs `sun_color`, `ambient_color`, `bg_color`, `night_mix`).*
2. **Post-traitement (`post_process`)** : *(Option A : Grain pellicule / trame légère ; Option B : Rendu net sans grain `enabled: false` ; Option C : Grain fort / rétro VHS).*

### Salve 4 — Format Pions/Décors & Planche Test *(DA)*
1. **Format des pions (`ruleset.pawn_assembly` / `PawnActor3D`)** : *(Option A : Silhouettes modulaires 3 calques ; Option B : Mono-sprite illustré ; Option C : Spritesheet animée ou modèle 3D `.glb`).*
2. **Format des décors N4 (`IsoStage3D`)** : *(Option A : `backdrop` illustré projeté en 3D ; Option B : `modular` diorama 3D ; Option C : Hybride selon les lieux).*
   * **Règle d'Échelle Universelle (`Références/Exemple_decor.png`)** : Tous les décors générés doivent respecter le ratio **1 personnage = `1,93×` la hauteur d'une case iso (`81 px` pour `84×42 px`)**. Quelle que soit la superficie (`grid_w × grid_h`), le mobilier reste à cette échelle humaine constante (portes ~`1,3×` pion, fauteuils/bureaux ~`0,5×` pion) ; le moteur active automatiquement le suivi caméra sur les grandes salles (`grid_w > 12` ou `grid_h > 10`).
3. **Planche test (optionnelle)** : Souhaitez-vous générer dès validation 1 portrait + 1 décor témoin via `image-generator` pour valider la DA sur pièce ?

---

## Livrables générés après validation

1. **Charte DA** : `docs/da_<world_id>.md` (palette hex, règles de lumière, gabarits de prompts portraits/pions/décors)
2. **Configuration moteur** :
   * `game/worlds/<world_id>/scenarios/<scen>/theme.json` (`colors`, `features`, `fonts`, `phases`, `post_process`, `gauge_colors`, `action_tier_colors`)
   * Mise à jour de `ruleset.json["pawn_assembly"]` si format modulaire personnalisé
3. **Vérification automatique** :
   ```powershell
   python "tools/validate_world.py" --world <world_id>
   ```
4. **(Optionnel)** : Génération d'une planche test (1 portrait + 1 décor) dans `game/worlds/<world_id>/assets/` si demandée en Salve 4.
