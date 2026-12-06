# Charte Direction Artistique — Néo-New-York 2077 (`neo_new_york_2077`)

> **Décisions validées** : **1B** (*Portraits picturaux + Pions modulaires 3 couches*), **2A** (*Décors `backdrop` illustrés isométriques 2:1*), **3A** (*HUD Cyber-Noir + Grain léger `0.35`*).  
> **Références** : [Brooklyn.png](file:///e:/JDR/BANLIEUE/Références/cyberpunk/World/Brooklyn.png), [Trump\_tower.png](file:///e:/JDR/BANLIEUE/Références/cyberpunk/World/Trump_tower.png), et comparatif validé [comparatif\_da\_ryker.md](file:///C:/Users/jmjou/.gemini/antigravity/brain/23b0f781-d36a-455c-bc8a-bdd20bfd22a8/comparatif_da_ryker.md).

---

## 1. Identité Visuelle & Palette (`theme.json`)

* **Esthétique** : Néo-noir cyberpunk pictural, atmosphère humide et brumeuse, ombres bleu pétrole profondes, éclairage de découpe néon.
* **Règle d'Échelle Universelle ([Exemple\_decor.png](file:///e:/JDR/BANLIEUE/Références/Exemple_decor.png))** :
  * **1 case iso `2:1`** = `84×42 px` (~`1,5 m × 1,5 m`), **1 personnage debout** = `81 px` (~`1,80 m`) = **`1,93×` la hauteur d'une case** (`PAWN_TO_TILE_H_RATIO_BACKDROP`).
  * Le mobilier et l'architecture gardent cette échelle humaine constante quelle que soit la superficie de la salle (`grid_w × grid_h` : petite cellule `5×5`, salle moyenne `10×8`, grand hangar `20×16`) : portes ~`1,3×` hauteur pion, fauteuils/bureaux ~`0,5×` hauteur pion. Dans les grandes salles (`grid_w > 12` ou `grid_h > 10`), la caméra suit automatiquement l'équipe (`follow_squad = true`) sans jamais réduire les pions.
* **Couleurs UI & Signaux** :
  * Fond panneau / carte : `#080D14` (`bg_panel`), `#0B121C` (`bg_side`), `#0F1824` (`bg_card`)
  * Bordure primaire / secondaire : `#00E5FF` (cyan électrique) / `#24384D`
  * Accents : `#FF2A5F` (magenta alerte), `#00E5FF` (cyan)
  * Jauges : `esprit` `#00E5FF` · `corps` `#FF2A5F` · `energie` `#FF7A00`
  * Paliers d'action : `fast` `#00E5FF` · `standard` `#5B8CFF` · `heavy` `#FF7A00`
* **Post-Process** : `enabled: true`, `grain_scale: 0.35`.

### Ambiances par Phase (`theme.json["phases"]`)

| Phase | `night_mix` | `sun_color` | `sun_energy` | `bg_color` |
|---|---|---|---|---|
| `day` *(Alarme Cryo)* | `0.20` | `#7EC8E3` | `1.15` | `#080D14` |
| `twilight` *(Coupure Secteur)* | `0.60` | `#D94F6D` | `0.85` | `#12090E` |
| `night` *(Confinement Rouge)* | `1.00` | `#FF2A5F` | `0.72` | `#0D0407` |

---

## 2. Gabarits de Production d'Assets

### A. Portraits Picturaux (`1024×1024`)
* **Prompt type** :  
  `Painterly neo-noir cyberpunk bust portrait of [PERSONNAGE & BRIEF], dark petrol-blue background (#080D14), electric cyan (#00E5FF) and magenta (#FF2A5F) rim lighting, wet atmospheric glow, no text, no frame.`

### B. Pions Modulaires 3 Couches (`256×526` RGBA) — Option 1B
* **Pipeline** : Générer le personnage en pied sur fond uni `#FF00FF` (sans socle, sans ombre portée), détourer avec `process_banlieue_assets.py --mode clean_pawn`, puis découper en `head` / `top` / `bottom` avec `--mode split_pawn`.
* **Prompt type** :  
  `Full-body standing character sprite of [PERSONNAGE & TENUE], three-quarter isometric RPG pawn pose, painterly neo-noir cyberpunk style with crisp readable silhouette, flat solid pure magenta #FF00FF background, NO base, NO pedestal, NO floor shadow, NO border.`

### C. Décors `backdrop` Isométriques 2:1 (`1200×896`) — Option 2A
* **Contrainte moteur** : Vue isométrique `2:1` (sol praticable centré pour grille `10×8` à `84×42` px), rapport d'échelle pièce/personnages identique à `da_q3_hud_comparatif`, aucun personnage dans l'image, et déclaration des `occluders[]` (`baseline_px`) dans le JSON de la salle.
* **Prompt type** :  
  `Isometric 2:1 painted neo-noir cyberpunk interior of [SALLE SS-3], wet metal floor, liquid nitrogen mist, deep petrol-blue shadows (#080D14), cyan monitor glow (#00E5FF) and red emergency alarm reflections (#FF2A5F), human-scale furniture matching tactical RPG pawns, NO characters, NO UI, 4:3 framing.`
