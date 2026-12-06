# 🏰 MEGADUNGEON : LA PRISON DE HAUTE SÉCURITÉ DE RYKER

> **Campagne** : Cyberpunk Saison 2 - Néo-New-York 2077  
> **Format** : Arc en 2 Épisodes (Épisode 1 : L'Under-Ryker (-3 à 0) | Épisode 2 : La Forteresse & La Fuite (0 à Toit/Pont))  
> **Opérateur** : Patriot Security Solutions (P.S.S.)  
> **Structure** : Donjon multi-niveaux non-linéaire avec embranchements, risques évolutifs et sécurité réactive.

---

## 🗺️ VUE D'ENSEMBLE DE L'INFRASTRUCTURE (CARTOGRAPHIE VERTICALE)

```mermaid
graph TD
    Toit["🚁 TOIT : Héliport VIP, Antenne Truth.Net & Tourelles DCA"]
    E2["🔒 ÉTAGE 2 : Bloc de Max-Sec (Isolement & Cyborgs)"]
    E1["🏢 ÉTAGE 1 : Bloc Cellulaire Principal & Réfectoire des Détenus"]
    E0["🏛️ ÉTAGE 0 (RDC) : Administration, Cour de Promenade, Pont de sortie"]
    SS1["⚙️ SOUS-SOL -1 : Blanchisserie, Usine d'Énergie & Traitement d'Eau"]
    SS2["☣️ SOUS-SOL -2 : Morgue, Réserve d'Organes & Armurerie Lourde"]
    SS3["❄️ SOUS-SOL -3 : Cyber-Clinique & Cryostase (Point de départ)"]

    Toit --- E2
    E2 --- E1
    E1 --- E0
    E0 --- SS1
    SS1 --- SS2
    SS2 --- SS3
```

---

## 📅 DÉCOUPAGE EN 2 ÉPISODES

### 🎬 ÉPISODE 1 : L'Ombre des Bas-Fonds (Niveaux -3 à 0)
* **Objectifs des PJ** : S'éveiller du coma cryogénique, survivre sans augmentations, fouiller le complexe médical et technique pour s'équiper (armes de fortune, soins, accès), et remonter jusqu'à la surface (Niveau 0).
* **Ambiance** : Horreur médicale, conduits inondés, clignotement d'urgence, patrouilles de nettoyage et drones de maintenance.
* **Climax Épisode 1** : L'arrivée à l'Étage 0 au moment où l'alarme générale déclenche le confinement du niveau médical !

### 🎬 ÉPISODE 2 : Le Grand Confinement & L'Envol (Niveaux 0 à 2 / Toit / Pont)
* **Objectifs des PJ** : Traverser la zone carcérale en plein chaos/émeute, trouver le moyen d'ouvrir la porte principale ou de s'échapper par le pont/toit, et affronter la garnison de P.S.S.
* **Ambiance** : Émeute carcérale, tirs de tourelles automatisées, sirènes, affrontement de boss.
* **Climax Épisode 2** : L'activation d'urgence des implants sous l'effet de la fréquence de Lil' Z-RO et l'évasion héroïque (via l'hydroglisseur du pont, l'hélicoptère du toit ou la brèche du mur).

---

## 📑 DESCRIPTION DÉTAILLÉE NIVEAU PAR NIVEAU

---

### ❄️ SOUS-SOL -3 : LA CYBER-CLINIQUE & CRYOSTASE (Point de Départ)

* **Rôle** : Zone de quarantaine médicale secret-défense.
* **Connexions** : Ascenseur sécurisé vers SS-2 (bloqué), Cage d'escalier de service A, Conduit d'évacuation de vapeur vers SS-1.

```mermaid
graph LR
    SS3_1[SS3-A : Fauteuils Cryo] --> SS3_2[SS3-B : Bloc Opératoire Goldfinger]
    SS3_2 --> SS3_3[SS3-C : Bureau du Médecin Chef]
    SS3_1 --> SS3_4[SS3-D : Tunnel de Vapeur vers SS1]
    SS3_3 --> SS3_5[SS3-E : Cage d'escalier vers SS2]
```

* **Pièce SS3-A : La Salle des Fauteuils Cryo** (Départ des PJ)
  * *Épreuve* : Sortir du coma sans se blesser (Test de Vigueur DD 10).
  * *Loot* : Combinaisons de prisonniers, 3 Stims anti-cryo, 2 scalpels thermiques.
* **Pièce SS3-B : Bloc Opératoire Goldfinger**
  * *Épreuve* : 2 Drones de désinfection automatisés (nettoyeurs au laser) attaquent ce qui bouge.
  * *Loot* : Kit médical, poches de sang synthétique, pistolet à seringues hypodermiques.
* **Pièce SS3-C : Bureau du Médecin Chef**
  * *Épreuve* : Ordinateur crypté (Hack DD 12).
  * *Révélation* : Fiches médicales montrant le coût des greffes cybernétiques de chaque PJ payées par la Secrétaire d'État **Sarah.Exe**.
  * *Loot* : Pass biométrique Niveau 1, Pistolet 9mm de garde (12 balles).

---

### ☣️ SOUS-SOL -2 : LA MORGUE & L'ARMURERIE SECRÈTE

* **Rôle** : Conservation des sujets d'expérience décédés et dépôt d'armes de la garnison médicale.
* **Connexions** : Escalier A (vers SS-3 et SS-1), Monte-charge lourd (vers SS-1 et Étage 0).

```mermaid
graph LR
    SS2_1[SS2-A : Chambre Froide & Morgue] --> SS2_2[SS2-B : Incinérateur à Déchets]
    SS2_1 --> SS2_3[SS2-C : Armurerie de Secours P.S.S.]
    SS2_3 --> SS2_4[SS2-D : Monte-charge Lourd]
```

* **Pièce SS2-A : La Chambre Froide**
  * *Épreuve* : Des Scavs infiltrés de la **Bratva** (2 Scavs du Dr. Butcher) sont en train d'extraire des organes sur des cadavres. Ils peuvent être affrontés, trompés ou convaincus de s'allier temporairement.
  * *Loot* : Pistolet tranquillisant, couteaux de boucher en acier monofilament.
* **Pièce SS2-C : L'Armurerie de Secours**
  * *Épreuve* : Porte blindée à reconnaissance faciale de garde (nécessite le pass de SS3-C ou un Hack DD 14).
  * *Loot* : 2 Gilets pare-balles P.S.S. (SP 9), 2 Fusils à pompe (3d6), 4 Grenades flashbang.

---

### ⚙️ SOUS-SOL -1 : CENTRALE TECHNIQUE & BLANCHISSERIE

* **Rôle** : Infrastructures lourdes, gestion des eaux inondées et énergie de la prison.
* **Connexions** : Escalier A, Escalier B (vers Étage 0), Conduit d'égout vers l'extérieur (verrouillé par une grille).

```mermaid
graph LR
    SS1_1[SS1-A : Usine de Traitement de l'Eau Inondée] --> SS1_2[SS1-B : Générateur Principal P.S.S.]
    SS1_1 --> SS1_3[SS1-C : La Blanchisserie Industrielle]
    SS1_3 --> SS1_4[SS1-D : Escalier d'accès Étage 0]
```

* **Pièce SS1-A : Traitement d'Eau (Inondée)**
  * *Épreuve* : L'eau monte jusqu'à la poitrine. Risque d'électrocution à cause de câbles dénudés (Test de Réflexes / ATH DD 12).
  * *Loot* : Lampes étanches, coupe-boulon lourd.
* **Pièce SS1-B : Le Générateur Principal**
  * *Épreuve* : Possibilité de saboter l'alimentation de la prison pour plonger les étages supérieurs dans le noir et couper les tourelles (Hack/Tech DD 13).
  * *Conséquence* : Facilite l'Épisode 2 mais active les protocoles de confinement manuel.

---

### 🏛️ ÉTAGE 0 (REZ-DE-CHAUSSÉE) : LA ZONE D'ADMINISTRATION & PROMENADE

* **Rôle** : Centre névralgique de la prison, accès au Pont et aux blocs de détenus.
* **Connexions** : Escalier B (depuis SS-1), Escalier Principal (vers Étage 1 & 2), Porte d'accès au Pont suspendu, Cour de promenade.

```mermaid
graph LR
    E0_1[E0-A : Réfectoire du Personnel] --> E0_2[E0-B : Poste de Contrôle Sécurité]
    E0_2 --> E0_3[E0-C : Cour de Promenade Fortifiée]
    E0_2 --> E0_4[E0-D : Accès au Pont suspendu vers Manhattan]
```

* **Pièce E0-B : Le Poste de Contrôle Sécurité (Le Cœur du Donjon)**
  * *Épreuve* : Guard Captain Vance (Un sergent P.S.S. armé d'un bouclier et 3 miliciens).
  * *Enjeu de l'Épisode 1* : C'est ici que se termine le premier épisode, au moment où la sirène d'émeute générale résonne dans toute la prison !

---

### 🔒 ÉTAGES 1, 2 & TOIT (Contenu de l'Épisode 2)

* **Étage 1** : Les Blocs cellulaires A et B. Libération d'autres prisonniers pour créer une émeute massive et faire diversion.
* **Étage 2** : Le Bloc de Haute Sécurité. Rencontre avec des cyborgs de défense lourds et découverte du terminal central de reconditionnement.
* **Le Toit / Le Pont** : Zone de fuite finale sous la pluie acide avec le grand affrontement de Boss (Cyborg Heavy-MkII) et l'activation explosive des implants !
