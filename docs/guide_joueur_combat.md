# Guide du Joueur — Comprendre & Maîtriser le Combat Tactique (`v0.12.0`)

> **En bref** : Le moteur de *Banlieue* utilise un **système symétrique C2 à 3 jauges** (PJ = PNJ) où chaque caractéristique possède sa jauge (`Max = Carac × 2`). Dès qu'**une seule** des 3 jauges tombe à `0`, l'unité est **hors-combat (`💀`)** — avant que l'**Horloge Globale** (CRS, Fourgon, Sécurité) n'atteigne `0`, ou en validant l'**Objectif Sortie**.

---

## 1. Architecture d'un combat & Modèle C2 à 3 jauges

Tout affrontement oppose deux camps sur un plateau isométrique `8×8` (les règles *Banlieue 1982* étant factorisées dans `data/shared_rules/banlieue_1982/`) :

1. **3 jauges symétriques C2 (`Max = Carac × 2`) — PJ et PNJ** :
   * **Esprit / Tactique / Intellect** : encaisse les attaques sociales/tactiques (*Tchatche*, *Brise-Garde*, *Moquerie*).
   * **Corps / Impact / Vigueur** : encaisse les chocs physiques (*Corps à corps*, *Lancer*, *Charge*).
   * **Énergie / Vitesse / Réact** : régit l'ordre à cran égal, les `PM` et la fenêtre de contre-Charge.
   * **Caractéristique effective** = `ceil(Jauge / 2)` : être entamé affaiblit progressivement l'unité.
2. **État Critique (`🔥`) & Hors-combat (`💀 KO à 0`)** :
   * Côté escouade, si l'une des 3 jauges tombe à **`<= 2`** (`> 0`), l'unité entre en préavis de **Crise d'autonomie (`🔥`)** (`2` crans sur la Frise).
   * Dès qu'une jauge (PJ ou PNJ) atteint **`0`**, l'unité est **hors-combat (`💀`)** pour la fin de la rencontre (après le combat, toute jauge à `0` remonte à `2`).
3. **Anti-projection PNJ (`CRAN +4` & `⚓ En appui`)** :
   * Une cible non assommée ne peut pas être repoussée au-delà de **`CRAN +4`**.
   * Un PNJ avec `Corps / Impact >= 4` réduit la projection subie de **`-1` cran** (sauf Coup d'éclat).
   * Dès qu'un PNJ subit un recul sur la Frise, il gagne **`⚓ En appui`** (immunité à toute nouvelle projection jusqu'à son prochain tour).
4. **IA PNJ pondérée par caractéristiques** :
   * Forte **Énergie / Vitesse** → harcèlement rapide (`+1c`), reste dans les bas crans.
   * Fort **Esprit / Tactique** → tir à distance, recherche de couvert `🛡` et Garde active `⚠`.
   * Fort **Corps / Impact** → mêlée lourde (`+2c`) ou Charge (`+3c`).
5. **Horloge Globale & Objectif Sortie** : l'Horloge descend cran par cran à chaque avancée du rail. À `0`, la partie bascule sur *Timeout / Repli forcé*. À l'inverse, dès que l'**Objectif Sortie** atteint son seuil, l'escouade peut décrocher proprement.

---

## 2. Lire l'écran de combat & maîtriser la caméra

```text
+-----------------------------------------------------------------------------+
| [HAUT] FRISE CHRONOLOGIQUE — Tour · Horloge · Sortie · Cartes verticales    |
+-----------------------------------------------------------------------------+
|   [Bandeau alerte rouge ⚡ si un adversaire lance une Charge (5 s+)]        |
|                                                                             |
|             [CENTRE] PLATEAU ISOMÉTRIQUE 3D 8×8 (Molette / Clic droit)      |
|   • Unités alliées (bas-gauche) face aux Cibles (haut-droite)               |
|   • Cases bleues     = déplacement possible (PM : 2 ou 3, 4 directions)     |
|   • Cases vertes 🛡  = couverts (+DD à distance et -2 dégâts Vitalité)      |
|   • Cases ambre  ⚙   = interactifs de terrain à déclencher (≤ portée max)   |
+------------------------+-------------------------+--------------------------+
| [BAS-GAUCHE]           | [BAS-CENTRE]            | [BAS-DROITE]             |
| FICHE UNITÉ ACTIVE     | MINUTES DU COMBAT       | FICHE SURVOLÉE           |
| Stats, PM, Actions,    | Dernière réplique,      | Fiche miroir du pion ou  |
| Interactifs ⚙, Fin +1c | Journal déroulant,      | de la carte survolée +   |
| Réactions hors-frise ⚡| Bouton [Espace] Beat ▶  | distance & aperçu 🎲 %   |
+------------------------+-------------------------+--------------------------+
```

* **Frise chronologique en règle graduée (haut)** : la Frise affiche chaque cran (`CRAN 0`, `CRAN +1`, `CRAN +2`… jusqu'à l'**Horloge Globale**), y compris les crans vides (`—`) pour matérialiser les écarts de temps réels.
  * **Égalité sur un même cran — Premier arrivé, premier servi (FIFO)** : quand plusieurs cartes (alliés ou cibles) partagent un même cran, elles sont regroupées dans la boîte de ce cran de gauche à droite avec un badge **`1er`**, **`2e`**, **`3e`**.
  * Toute unité qui termine son tour (`+2c`, `+1c`…) ou qui est repoussée arrive sur son nouveau cran **derrière** les cartes déjà présentes sur ce cran (`2e`, `3e`…). Quand ce cran remonte à **`CRAN 0`**, le **`1er`** agit en premier, puis le **`2e`**, quel que soit son camp (les Crises d'autonomie arrivées à `0` restent prioritaires en tête).
  * Chaque carte affiche le portrait, la pastille de cran, la jauge de Vitalité/Résistance/Horloge et les alertes `💫 ASSOMMÉ` ou `🔥`.
* **Fiche Active (bas-gauche)** : affiche les boutons `[1–9]` quand c'est le tour d'un allié, ou l'intention et la réplique quand vient le tour d'une cible adverse.
* **Fiche Survolée (bas-droite)** : apparaît au survol d'un pion sur le plateau ou d'une carte sur la Frise. Elle indique la distance exacte, le couvert (`🛡`), la Garde (`⚠`), les failles (`⚠`) et la probabilité réelle (`🎲 %`).
* **Caméra tactique** :
  * **Molette haut / bas** sur le plateau (`126 ≤ y ≤ 478`) : zoome ou dézoome (`0.55×` à `1.85×`) sans gêner le défilement des Minutes ou de la Frise.
  * **Clic droit maintenu + glisser** : déplace la carte librement sur le plan horizontal sans annuler le ciblage en cours. *(Un **clic droit court** sans glisser annule toujours le ciblage.)*
  * **`A` / `E`** : fait pivoter la caméra par crans de `45°` dans les arènes 3D modulaires (comme l'Arène standardisée *Labo Combat*).

---

## 3. Comprendre la Frise et les « Crans » (Comment fonctionnent les tours)

Imagine la **Frise en haut de l'écran** comme un **tapis roulant** composé de boîtes numérotées : `▶ CRAN 0`, `CRAN +1`, `CRAN +2`, `CRAN +3`…

### D'abord : qu'est-ce qu'un « Cran » ?
* **Un Cran = une case d'attente avant de pouvoir jouer.** *(Il n'y a rien d'autre à retenir, oublie tout jargon technique.)*
* **`▶ CRAN 0` (tout à gauche)** : c'est le présent, la case **« C'est à moi de jouer maintenant »**.
* **`CRAN +1`** : *« J'attends 1 cran avant de jouer »*.
* **`CRAN +2`** : *« J'attends 2 crans avant de jouer »*, et ainsi de suite.
* Les boîtes marquées **`—`** sont des crans vides : personne n'agit à ce moment-là, mais ils montrent l'écart de temps réel avant la carte bleue **Horloge Globale**.

---

### Comment tourne le jeu ? (Les 3 règles simples)

1. **On vide d'abord la boîte `▶ CRAN 0`**
   Tant qu'il y a au moins une carte dans `▶ CRAN 0`, le temps ne s'écoule pas : les cartes présentes dans `▶ CRAN 0` jouent leur tour l'une après l'autre, de gauche à droite (`1er`, puis `2e`, puis `3e`…).
2. **Dès qu'un personnage finit son tour, sa carte repart vers la droite (indiqué par la couleur et le tri des boutons)**
   Les actions sont triées de la plus rapide à la plus lourde et colorées par palier (`▎Rapide` · `▎Standard` · `▎Lourde`) :
   * **Marcher sur les cases bleues (`PM`)** : **reste dans `▶ CRAN 0`** (se déplacer ne termine pas ton tour).
   * **Turquoise — Actions rapides (`→ CRAN +1`)** : **`⏳ Fin`**, **`[1] Projectile`**, **`[2] Brise-Garde`** → tu rejoues dès le cran suivant !
   * **Bleu acier — Actions standard (`→ CRAN +2`)** : **`[3] Mêlée`**, **`[4] Tir`**, **`[5] Obj. Sortie`**, **`★ Modules`** et **`⚙ Interactifs`** *(et tour d'un ennemi rapide)*.
   * **Orange cuivré — Action lourde (`→ CRAN +3`)** : **`[6] Charge`** *(bond au contact + gros dégâts, mais te renvoie à `+3` ; un ennemi lourd repart lui aussi à `+3`)*.
   * **Charge interceptée (`💫 ASSOMMÉ`)** : si le personnage se fait stopper en plein élan, il prend **`+2` crans de pénalité** (soit **`CRAN +5`** pour une Charge alliée à `+3c`, ou **`CRAN +4`** pour une Charge ennemie/standard à `+2c`).
3. **Quand `▶ CRAN 0` est vide, tout le tapis roulant glisse automatiquement vers la gauche (`0,45 s`)**
   Dès qu'il n'y a plus personne dans `▶ CRAN 0`, la Frise glisse toute seule d'une case vers la gauche (sans avoir besoin d'appuyer sur `[Espace]`), jusqu'à ce qu'au moins une carte entre dans `▶ CRAN 0` :
   * Toutes les cartes de **`CRAN +1`** glissent dans **`▶ CRAN 0`** (c'est maintenant à elles de jouer !).
   * Toutes les cartes de **`CRAN +2`** glissent dans **`CRAN +1`**, etc.
   * Et la carte bleue **Horloge Globale** avance elle aussi d'une case vers `0`.
   * *Seule exception (sécurité dernier cran)* : s'il ne reste plus qu'**`1` seul cran** à l'Horloge Globale *et* qu'un allié a encore une Réaction `⚡` prête, le jeu s'arrête une dernière fois pour te laisser sauver le chrono (`⚡`) ou valider avec `[Espace]`.
   * *(La touche `[Espace]` sert surtout à valider l'action d'un **ennemi** ou d'une **Crise `🔥`** arrivés au `CRAN 0`, après t'avoir laissé lire son intention ou réagir `⚡`.)*

---

### Que se passe-t-il quand deux cartes sont dans la même boîte ? (`1er`, `2e`, `3e`)
1. **La `Vitesse` (ou `Énergie` / `Agilité`) décide d'abord** : dans une même boîte, le personnage le plus rapide passe **devant** (`1er`), même s'il vient tout juste d'y arriver ! *(Exemple : dans le Labo, **Unité 01** a `Vitesse 4`. Si elle va en `CRAN +1`, elle passe **`1er`** devant **Cible A** et **Unité 02** qui ont `Vitesse 3`.)*
2. **À `Vitesse` égale : premier arrivé, premier servi** : celui qui attendait déjà dans la boîte reste devant celui qui vient d'y arriver.
* Un petit badge sur le portrait affiche **`1er`**, **`2e`**, **`3e`** : quand cette boîte atteindra `▶ CRAN 0`, ils joueront exactement dans cet ordre, quel que soit leur camp (allié ou ennemi).

---

### À quoi sert de « repousser » un ennemi (`+1 Cran` ou `+2 Crans`) ?
* Quand une attaque (`Mêlée`, `Charge`, `⚡ Repousser`, `Module ★ Rupture`) indique **`+1 Cran`** ou **`+2 Crans`** sur la cible, **tu décales de force sa carte de 1 ou 2 boîtes vers la droite**.
* **Exemple 1** : un ennemi est dans `CRAN +1` (il allait jouer juste après). Tu le frappes en `Mêlée` (`+1 Cran`) → sa carte glisse brutalement dans `CRAN +2`.
* **Exemple 2 (le plus fort)** : un ennemi est déjà dans **`▶ CRAN 0`** (sur le point de frapper) et tu déclenches la réaction hors-tour **`⚡ Repousser (+2 Crans)`** sur lui → sa carte est éjectée dans **`CRAN +2`** : **il perd son tour immédiat !**
* *(À l'inverse, quand une action indique **`+1` ou `+2 Crans Horloge`**, tu repousses uniquement la carte bleue **Horloge Globale** vers la droite pour acheter du temps.)*

---

### Schéma visuel en 3 images (ce que tu vois à l'écran)

```text
IMAGE 1 — Départ : c'est le tour d'Unité 01 (dans CRAN 0)
[▶ CRAN 0: Unité 01 ▶]  [CRAN +1: Cible A (1er) | Unité 02 (2e)]  [CRAN +2: Cible B (1er) | Unité 03 (2e)]  ...  [+6: Horl.]

IMAGE 2 — Unité 01 attaque : sa carte repart dans CRAN +2 (en 3e, derrière Cible B et Unité 03)
[▶ CRAN 0: — (vide)]    [CRAN +1: Cible A (1er) | Unité 02 (2e)]  [CRAN +2: Cible B (1er) | Unité 03 (2e) | Unité 01 (3e)]  ...  [+6: Horl.]

IMAGE 3 — Après 0,45 s, tout le tapis roulant glisse tout seul d'une case vers la gauche !
[▶ CRAN 0: Cible A (1er) | Unité 02 (2e)]  [CRAN +1: Cible B (1er) | Unité 03 (2e) | Unité 01 (3e)]  ...  [+5: Horl.]
```

---

## 4. Les Jets `2d6`, les 4 issues & les Failles (`⚠`)

Chaque action ou manipulation d'interactif lance **`2d6` + Caractéristique + Compétence + Bonus éventuels** contre une difficulté (**DD**) :

1. **Coup d'éclat** : obtenu sur un **Double 6 (`6+6`, plancher `3 %`)** **OU** en dépassant le DD d'au moins `3` points (`total ≥ DD + 3`). Renforce l'effet (dégâts/crans augmentés, ou coupe-garde sur `Tir`).
2. **Réussite** (`total ≥ DD`) : applique l'effet nominal.
3. **Échec partiel** (`total < DD` sans Faille ni Double 1) : la tentative n'est pas perdue à vide — elle applique un effet réduit (ex. `-1 Résistance` sans recul, ou `+1 Cran` d'horloge sans Sortie).
4. **Faille qui craque / Échec critique (`1+1`, plafond `97 %`)** : si l'unité possède une compétence **négative** (bouton rouge `⚠`, ex. `Contrôle -1` sur *Unité 02*) et rate son jet — ou sur un Double 1 — le coup inflige **`0` dégât** et coûte de la **Vitalité** au lanceur (`-4` ou `-5`).

---

## 5. Combat pas-à-pas dans l'Arène standardisée (*Labo Combat — Test Complet*)

Pour observer toutes les mécaniques sans bruit narratif, lançons le scénario **`Labo Combat — Sandbox Systémique`**, rencontre **`Test Complet — 3 Cibles, Couverts, Interactifs & Horloge`** (`enc_labo_complet` sur `Grille Tactique 8×8`).

### Dispositif de départ
* **Escouade (bas-gauche)** :
  * **Unité 01 — Polyvalent** en `(5,6)`, cran `0` (`3/3/4`, `3 PM`, *Réaction : Bouclier*, démarre sans arme à distance).
  * **Unité 02 — Choc** en `(3,6)`, cran `1` (`2/4/3`, `3 PM`, `44/105` Vitalité soit juste au-dessus de son seuil critique `40`, faille **`Contrôle -1`**, *Réaction : Repousser*).
  * **Unité 03 — Distance** en `(1,6)`, cran `2` (`4/2/4`, `3 PM`, équipée d'**`Arme Distance [2-6c]`**, *Réaction : Stabiliser*).
  * **Unité 04 — Soutien** en `(6,6)`, cran `3` (`4/2/3`, `3 PM`, équipée du **`Module ★ Ralliement`**, *Réaction : Tempo*).
* **Cibles adverses (haut-droite)** :
  * **Cible A — Chargeur** en `(2,2)` (`3` Résist., cran `1`, `PM 3`, charge à `2–5c`).
  * **Cible B — Abritée** en `(5,2)` (`4` Résist., cran `2`, derrière `Obstacle (6,3)`).
  * **Cible C — Garde Active** en `(4,2)` (`5` Résist., cran `3`, **`Garde Active ⚠ prête`**).
* **Terrain** : 3 couverts `🛡` en `(2,4)` (Lourd bloquant), `(5,4)` (Bas franchissable) et `(6,3)` (Obstacle bloquant) ; 3 interactifs `⚙` en `(1,5)`, `(4,5)` et `(6,5)` ; **Horloge Globale** à `6` crans (les crans `+4` et `+5` apparaissent vides `—` sur la règle graduée).
* **Ordre initial à égalité de cran** : les cibles déjà en place sur la scène sont **`1er`** sur leur cran (`Cible A` devant *Unité 02* au `CRAN +1`, `Cible B` devant *Unité 03* au `CRAN +2`, `Cible C` devant *Unité 04* au `CRAN +3`). Si *Unité 01* choisit `⏳ Fin (+1c)`, elle arrive au `CRAN +1` **après** eux (`3e`).

---

### Scène 1 — Déplacement (`PM` en 4 directions) & Couverts (`🛡`)

C'est le tour d'**Unité 01** (`cran 0`, `3 PM`). Les cases accessibles s'illuminent en **bleu** par recherche orthogonale (4 directions, sans traverser les cases occupées ni les obstacles bloquants).

1. Juste devant elle en `(5,4)` se trouve le **Couvert Bas (`+1 DD` / franchissable)**.
2. **Tu cliques sur la case bleue `(5,4)`** : *Unité 01* dépense `2 PM` (il lui reste `1 PM`) et conserve son action du tour.
   * **Ce que le couvert apporte réellement** :
     * Sur toute attaque subie : **`-2` dégâts de Vitalité** (amortissement direct à chaque impact).
     * Sur les attaques adverses à distance (`min_range ≥ 2`) : **`+1 DD`** pour un couvert bas franchissable (`+2 DD` pour un obstacle bloquant comme `(2,4)` ou `(6,3)`, qui protège aussi les 8 cases adjacentes).

---

### Scène 2 — Portées (Chebyshev) & Ciblage

Depuis `(5,4)`, toutes les distances se mesurent en **norme de Chebyshev** (les diagonales comptent pour `1` case). **Cible B — Abritée** en `(5,2)` est donc à **`2` cases**, tandis que **Cible C — Garde Active** en `(4,2)` est aussi à **`2` cases**.

| Action (`Labo`) | Portée | Carac. + Comp. | Effet nominal / Coup d'éclat |
|---|---|---|---|
| **[1] Projectile** | `2–4c` | Tactique + Distance | `-2/-3` Résist. (`+1` cran si Coup d'éclat) |
| **[2] Brise-Garde** | `1–5c` | Tactique + Contrôle | `-2/-3` Résist. + **coupe la Garde `⚠`** (`+1` bonus Jeton/Flag) |
| **[3] Mêlée** | `1c` | Impact + Mêlée | `-2/-3` Résist. + recul `+1/+2` crans (bonus si Aura `≥ 5`) |
| **[4] Tir** | `2–6c` | Tactique + Distance | **Verrouillé (`🔒 Outil tir`)** sans `Arme Distance` ; coupe Garde si Coup d'éclat |
| **[5] Obj. Sortie** | Partout | Vitesse + Mobilité | `+2/+3` crans Horloge + `+1` Sortie (`DD 10`, `+1` DD si `Horl. ≤ 2`) |
| **[6] Charge** | `2–5c` | Impact + Mêlée | Saute sur une case adjacente libre + `-3/-4` Résist., `+1/+2` crans (**risque `⚠`**) |

1. En survolant **Cible B (5,2)**, tu vois que son obstacle adjacent `(6,3)` lui donne **`🛡 +2 DD dist`** contre `Projectile` ou `Tir`, mais **pas** contre `Brise-Garde` (car `min_range = 1 < 2`).
2. Tu appuies sur `[2]` (**Brise-Garde 🎯**) puis cliques sur **Cible B** (ou **Cible C** si tu veux déjà couper sa Garde) : la fiche passe son action (`+1` cran sur la Frise).

---

### Scène 3 — Pas-à-pas `[Espace]` & Fenêtre dynamique de Charge (`⚡`)

Dans les **Minutes du combat**, le bouton passe à **`[Espace] Action : Cible A — Chargeur ▶`**. Chaque appui sur `Espace` exécute **un seul beat** (une crise, une action ennemie, ou `+1` cran d'horloge).

Quand **Cible A `(2,2)`** agit et vise **Unité 02 `(3,6)`** (distance `4` cases, dans sa bande `2–5c`), elle déclenche une **Charge** :
* L'action s'interrompt : une **flèche rouge** pointe vers la case d'atterrissage `(3,5)` et le bandeau d'alerte s'ouvre.
* **Durée exacte de la fenêtre** :
  * En campagne *Banlieue 1982* (`mode: fixed`), la fenêtre dure **`10 s`** fixes.
  * Dans le Labo (`mode: energy_diff`), la formule est `max(5, 6 + Vitesse_défenseur + (Vitesse_défenseur - Vitesse_attaquant))` secondes (soit **`9 s`** si *Unité 02* avec `Vitesse 3` est visée par *Cible A* à `Vitesse 3`, ou **`11 s`** si c'est *Unité 01* à `Vitesse 4`).
* **Intercepter la Charge** : toutes les unités alliées présentes avec leur **Réaction prête** (non assommées) apparaissent sur le bandeau. Les unités visées ou à distance `≤ 3` cases reçoivent un bonus **`+1 En ligne`**.
* Tu cliques sur une unité prête (ex. *Unité 01* ou le pion rouge de *Cible A*) :
  * **Réussite** : *Cible A* est stoppée net (`0` dégât), reçoit **`💫 ASSOMMÉ`**, perd sa Garde éventuelle et repart au **`CRAN +4`** (au lieu de `+2`). En **Coup d'éclat**, elle encaisse en plus **`-1` Résistance**.
  * **Échec** : s'il reste un autre allié avec sa Réaction prête, la fenêtre reste ouverte pour un second essai ; sinon la Charge aboutit (`-8` Vitalité amorti par le couvert/bouclier).

*(Note : ouvrir le Menu Pause avec `Échap` met automatiquement le chronomètre de Charge en pause.)*

---

### Scène 4 — Tir longue portée (`2–6c`) & Interactifs de terrain (`⚙`)

Quand vient le tour d'**Unité 03 — Distance** en `(1,6)` :
* Elle possède **`Arme Distance [2-6c]`** : son bouton **`[4] Tir (Arme Distance)`** est débloqué et vise jusqu'à `6` cases (`Tactique 4 + Distance 3 + 1 Arme = +8` au jet !).
* Juste devant elle en `(1,5)` brille **`⚙ Interactif A (Zone)`** (`distance 1 ≤ portée max 2`).
  * **Clic gauche sur la case ambre `(1,5)`** (ou sur le bouton vert `⚙ Interactif A`) → Jet `Technique` vs `DD 9` : inflige **`-1` Résistance à toutes les cibles** et ajoute **`+1` cran à l'Horloge Globale**.
  * Les deux autres interactifs du plateau illustrent les autres familles d'effets :
    * **`⚙ Interactif B (Brise-Garde)` en `(4,5)`** : coupe la Garde de la cible sélectionnée, `-1` Résistance, `+5` Vitalité à toute l'escouade.
    * **`⚙ Interactif C (Tempo)` en `(6,5)`** : `+2` crans d'Horloge Globale et `+1` Objectif Sortie.

---

### Scène 5 — Le double piège de la Garde Active (`⚠`), Modules `★` & Charge alliée

**Cible C — Garde Active `(4,2)`** démarre avec sa **Garde Active `⚠` allumée** (et la réarme après chacune de ses attaques). Tant qu'elle est prête, elle déclenche **deux mécanismes distincts** :

1. **Interception de Charge** : si tu lances **`[6] Charge (2-5c)`** sur *Cible C*, elle tente un jet d'interception (`2d6 + 3` vs `DD`). Si elle réussit, ton unité est stoppée sur place (`0` dégât), **`💫 ASSOMMÉ`** et envoyée directement au **`CRAN +5`**.
2. **Contre-interruption sur Réactions `⚡`** : tant qu'une cible ennemie a sa Garde prête, **n'importe quelle Réaction hors-frise `⚡`** déclenche automatiquement sa Contre-attaque (**`-6` Vitalité** sur le lanceur de la Réaction, avant de consommer sa garde).

**Comment couper la Garde `⚠` proprement ?**
* **`[2] Brise-Garde (1-5c)`** (coupe la Garde sur toute réussite).
* **`⚙ Interactif B (Brise-Garde)`** en `(4,5)`.
* **`[4] Tir (2-6c)`** en **Coup d'éclat** (`total ≥ DD + 3` ou `6+6`).
* Un **`Module ★`** dédié du Coffre Modules (ex. **`Module ★ Rupture Totale`**, équipable hors-combat via `[F]`, qui coupe la Garde, inflige `-3/-4` Résist. et repousse de `+2` crans).

Une fois la Garde coupée, lance **`[6] Charge (2-5c)`** : le plateau trace une **flèche jaune** vers la case d'atterrissage exacte, ton unité bondit au contact et frappe fort (`-3/-4` Résist., `+1/+2` crans).

---

### Scène 6 — État Critique (`🔥`), Réactions hors-frise (`⚡`) & `⏳ Fin (+1c)`

* **Gérer un État Critique (`🔥`)** : *Unité 02* démarre à `44/105` de Vitalité (seuil `40`) et porte une faille **`Contrôle -1`**. Au premier choc ou raté de faille, elle passe sous `40` : sa carte tremble sur la Frise avec un préavis de **`2` crans** (`🔥`).
  * Tant que le préavis n'est pas à `0`, tu peux la sauver hors-tour avec **`🛡 Retenir`** (dépense la Réaction d'un camarade pour `+8` Vitalité et annule la crise) ou avec **`⚡ Unité 03 — Stabiliser`** (annule la crise et rend `+10` Vitalité).
* **Les 4 Réactions hors-frise (`⚡`) du Labo** (1 par cycle, rechargée au tour suivant — ou conservée dès maintenant avec **`⏳ Fin (+1c)`** si tu finis un tour sans attaquer) :
  * **`⚡ Unité 01 — Bouclier`** : génère `+2` Boucliers d'interposition (absorbe `6` dégâts de Vitalité sur les prochains coups).
  * **`⚡ Unité 02 — Repousser`** : cible un ennemi (`-1` Résist. et `+2` crans sur la Frise).
  * **`⚡ Unité 03 — Stabiliser`** : annule un État Critique allié (`+10` Vitalité) ou, sans crise active, soigne `+6` Vitalité sur soi.
  * **`⚡ Unité 04 — Tempo`** : ajoute `+2` crans à l'Horloge Globale et `+1` à l'Objectif Sortie (ou `+1` Sortie et `+4` Vitalité si l'Horloge est désactivée, comme en *Test Isolé 1v1*).
* **Module `★ Ralliement` d'Unité 04** : à son tour, restaure `+10/+14` Vitalité à toute l'escouade et retarde toutes les crises actives de `+1` cran.

---

### Scène 7 — Les 3 issues & le mode *Test Isolé 1v1*

1. **Victoire** : toutes les cibles tombent à `0` de Résistance.
2. **Sortie Tactique (`Valider Sortie !`)** : dès que l'**Objectif Sortie** atteint `2/2` (ou automatiquement au **Cran 4** via l'événement programmé du Labo), le bouton doré apparaît en fiche active et permet de clore la rencontre proprement.
3. **Timeout (`Horloge Globale` à `0`)** : toutes les unités subissent `-6` Vitalité et la manche se termine.

> **Variante *Test Isolé 1v1* (`enc_labo_duel`)** : disponible au même marqueur dans le Labo, elle désactive l'Horloge Globale et l'Objectif Sortie pour analyser en boucle les échanges de Crans, la Garde `⚠` et la Charge face à une cible unique (`5` Résist.).

---

## 6. Récapitulatif des options tactiques (*Labo standardisé*)

| Option | Portée | Où cliquer | Coût | Effet clé |
|---|---|---|---|---|
| **Déplacement (`PM`)** | `2–3` cases (BFS 4 dir.) | Case **bleue** | `0` cran | Prendre un couvert `🛡` ou entrer à portée sans perdre l'action |
| **Projectile** | `2–4` cases | `[1]` → **pion cible** | `1` cran *(Turquoise)* | Action rapide : `-2/-3` Résist. (`+1` cran en Coup d'éclat) |
| **Brise-Garde** | `1–5` cases | `[2]` → **pion cible** | `1` cran *(Turquoise)* | Action rapide : **coupe Garde `⚠`** + `-2/-3` Résist. |
| **Mêlée** | `1` case | `[3]` → **pion cible** | `2` crans *(Bleu)* | `-2/-3` Résist. + `+1/+2` crans (partiel `-1`) |
| **Tir** *(Arme Dist.)* | `2–6` cases | `[4]` → **pion cible** | `2` crans *(Bleu)* | `-2/-3` Résist. ; **coupe Garde** en Coup d'éclat |
| **Obj. Sortie** | Partout | `[5]` | `2` crans *(Bleu)* | `+2/+3` crans Horloge + `+1` Sortie |
| **Charge** | `2–5` cases | `[6]` → **pion cible** | `3` crans *(Orange)* | Action lourde : bond adjacent + `-3/-4` Résist. (`⚠` si Garde active) |
| **Module `★`** | Variable (`1×/combat`) | Bouton doré `★` | `2` crans | Effet spécial d'équipement (`Rupture`, `Tempo`, `Ralliement`) |
| **Interactif `⚙`** | `≤ max_range` (`2c`) | Case **ambre `⚙`** ou bouton `⚙` | `2` crans | Jet `2d6` sur le terrain (zone, brise-garde ou tempo) |
| **Fin tour `⏳ (+1c)`** | — | Pied fiche bas-gauche | `1` cran | Passe vite et conserve la Réaction prête |
| **Hors-frise `⚡ / 🛡`** | Variable | Pied fiche bas-gauche | Réaction | Interruption de spécialité ou retenue d'État Critique |

---

## 7. Mémo des Commandes & 5 Réflexes pour Gagner

| Commande | Action |
|---|---|
| `Clic gauche` case bleue | Déplacer l'unité active (`PM`) |
| `Clic gauche` case ambre `⚙` | Déclencher l'interactif de terrain à portée |
| `Clic gauche` sur un pion | Valider l'action ciblée ou **Intercepter** une Charge en cours |
| `Survol` pion ou carte Frise | Afficher la Fiche Survolée bas-droite + distance + `🎲 %` |
| `Molette` sur le plateau | Zoomer / dézoomer la caméra combat (`0.55×` – `1.85×`) |
| `Clic droit maintenu + glisser` | Déplacer la carte combat sans annuler le ciblage |
| `Clic droit court` ou `Échap` | Annuler le ciblage en cours (ou ouvrir Pause si aucun ciblage) |
| `A` / `E` | Pivoter la caméra par `45°` (arènes 3D modulaires) |
| `1` – `9` | Activer l'action correspondante dans la fiche bas-gauche |
| `Espace` ou `Entrée` | Déclencher l'action PNJ/Crise au `CRAN 0` (ou accélérer le glissement auto) |
| `F` *(hors combat)* | Ouvrir les Fiches d'escouade pour équiper armes et `Modules ★` |

### 5 réflexes qui font la différence :
1. **Lis la Fiche Survolée avant de valider** : vérifie la distance, le bonus de couvert (`+DD dist`), tes failles `⚠` et la présence d'une Garde adverse.
2. **Coupe la Garde `⚠` avant de Charger ou de Réagir** : utilise `Brise-Garde`, `Interactif B`, un `Module ★` ou un `Tir` en Coup d'éclat avant d'exposer une Charge ou une Réaction `⚡`.
3. **Termine tes mouvements sur un Couvert `🛡`** : `-2` dégâts de Vitalité par impact et `+1/+2 DD` contre les attaques à distance prolongent nettement la tenue de l'escouade.
4. **Conserve au moins une Réaction prête (`⚡`)** : elle permet d'intercepter une Charge ennemie au vol (`💫 ASSOMMÉ`) ou de retenir un allié en État Critique `🔥` avant le cran `0`.
5. **Surveille l'Horloge et la Sortie** : dès que l'extraction est ouverte (`2/2` ou événement programmé), `Valider Sortie !` sécurise l'escouade sans subir le timeout.
