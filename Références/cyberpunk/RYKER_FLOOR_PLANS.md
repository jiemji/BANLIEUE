# 🗺️ PLANS ET CIRCULATION SÉCURISÉE DES ÉTAGES (PRISON DE RYKER)

> **Campagne** : Cyberpunk Saison 2 - Néo-New-York 2077  
> **Type de document** : Cartographie d'Architecture, Vues 3D Isométriques & Réseau de Circulation Sécurisé (7 Niveaux)  
> **Dossier d'images** : [`d:\Cyberpunk\Saison2\Maps`](file:///d:/Cyberpunk/Saison2/Maps)

---

## ❄️ SOUS-SOL -3 : COMPLEXE DE CRYOSTASE & BIOTECHNOLOGIE

![Plan 3D Isométrique du Niveau SS-3](file:///d:/Cyberpunk/Saison2/Maps/ryker_ss3_isometric_1785606844125.jpg)

### 📌 Logique de Circulation SS-3 & Voies de Sortie vers le SS-2
* Zone ultra-stérile et secrète. L'accès vers le sous-sol supérieur (SS-2) offre **4 voies tactiques distinctes** aux PJ :

1. 🚪 **Voie 1 : L'Escalier A (La Voie Principale)**
   * *Accès* : Au bout du couloir central via le **Sas de Décontamination (SS3-05)**.
   * *Débouché* : Arrive directement dans le Couloir Logistique du SS-2 (près de la Morgue SS2-01).
   * *Obstacle* : Le sas SS3-05 est verrouillé en confinement d'urgence. Nécessite le pass du garde mort, un hack du panneau ou le déverrouillage depuis le bureau SS3-04.

2. 🗝️ **Voie 2 : L'Escalier de Secours Privé du Docteur (La Voie Discrète)**
   * *Accès* : Situé à l'arrière du **Bureau du Médecin-Chef (SS3-04)**.
   * *Débouché* : Arrive dans la réserve technique du SS-2 près de la Salle d'Incinération (SS2-02).
   * *Avantage* : La porte a été laissée béante par le Médecin-Chef lors de sa fuite paniquée à T-1 min !

3. 🪜 **Voie 3 : Le Conduit d'Évacuation de Vapeur (La Voie Infiltration)**
   * *Accès* : Grille d'aération industrielle au plafond du **Bloc Cryo (SS3-01)** ou du **Bloc Opératoire (SS3-02)**.
   * *Débouché* : Remonte dans les faux-plafonds du SS-2.
   * *Obstacle* : Conduit étroit et glissant de givre. Nécessite de dévisser la grille (outil/scalpel) et un test d'Agilité (DD 11).

4. 🏗️ **Voie 4 : Le Monte-Charge Médical (La Voie Lourde)**
   * *Accès* : Cage du monte-charge entre le Bloc Opératoire (SS3-02) et le Labo Neuro (SS3-03).
   * *Débouché* : Arrive au Dépôt de Fret du SS-2 (SS2-04).
   * *Obstacle* : Fusible sauté. Nécessite un pontage électrique (Tech DD 11). Le bruit des moteurs hydrauliques alerte les Scavs du SS-2.

```mermaid
graph TD
    subgraph SS3 ["SOUS-SOL -3 : BLOC CRYO & BIOTECH"]
        SS3_1["SS3-01 : Bloc Cryo (Départ)"] --> CORR_SS3["Couloir Central (SS3-CORR)"]
        
        CORR_SS3 --> SS3_5["SS3-05 : Sas Décontamination"] -->|Voie 1 : Escalier A| SS2_CORR["SS-2 : Couloir Logistique"]
        CORR_SS3 --> SS3_4["SS3-04 : Bureau Médecin-Chef"] -->|Voie 2 : Escalier Secours| SS2_2["SS-2 : près Incinérateur SS2-02"]
        SS3_1 -->|Voie 3 : Conduit Vapeur| SS2_CEILING["SS-2 : Faux-plafond"]
        CORR_SS3 --> SS3_2["SS3-02/03 : Monte-Charge"] -->|Voie 4 : Pontage Électrique| SS2_4["SS-2 : Dépôt Fret SS2-04"]
    end
```

---

## ☣️ SOUS-SOL -2 : MORGUE, INCINÉRATEUR & DÉPÔT DE FRET

![Plan 3D Isométrique du Niveau SS-2](file:///d:/Cyberpunk/Saison2/Maps/ryker_ss2_isometric_1785606947597.jpg)

### 📌 Logique de Circulation SS-2
* Zone technique lourde et mortuaire. Le **Monte-Charge Lourd (SS2-04)** sert de hub de fret.
* Un **Couloir Logistique Blindé (SS2-CORR)** sépare la zone stérile/morgue (SS2-01) de l'armurerie (SS2-03).

```mermaid
graph TD
    subgraph SS2 ["SOUS-SOL -2 : MORGUE & FRET"]
        ESC_A["Escalier A (De SS-3 vers SS-1)"] --> CORR_SS2["Couloir Logistique (SS2-CORR)"]
        MC_SS2["SS2-04 : Monte-Charge Lourd (De SS-1/E0)"] --> CORR_SS2
        
        CORR_SS2 -->|Porte Isotherme| SS2_1["SS2-01 : Morgue & Tiroirs Froids"]
        SS2_1 -->|Trappe d'Alimentation| SS2_2["SS2-02 : Salle d'Incinération Plasma"]
        
        CORR_SS2 -->|Sas Biométrique P.S.S.| SS2_3["SS2-03 : Armurerie Secondaire"]
    end
```

---

## ⚙️ SOUS-SOL -1 : CENTRALE TECHNIQUE, BLANCHISSERIE & EAU

![Plan 3D Isométrique du Niveau SS-1](file:///d:/Cyberpunk/Saison2/Maps/ryker_ss1_isometric_1785606961272.jpg)

### 📌 Logique de Circulation SS-1 & Voies de Sortie vers l'Étage 0 (Rez-de-Chaussée)
* Niveau industriel technique. L'accès vers le Rez-de-chaussée (Étage 0) offre **4 voies tactiques distinctes** aux PJ :

1. 🚪 **Voie A : L'Escalier A (Vers le Hall d'Administration E0-HALL)**
   * *Accès* : Au bout du couloir technique via le sas de la Blanchisserie (SS1-03).
   * *Condition* : Nécessite la carte biométrique d'officier du Sergent Miller ou un hack du digicode.
   * *Débouché* : Arrive dans le Hall d'Administration du Rez-de-Chaussée (E0-HALL) près du Poste de Contrôle (E0-01).

2. 👮 **Voie B : L'Escalier B (La Voie Directe Garnison)**
   * *Accès* : Entre la Centrale Électrique (SS1-02) et la Ventilation (SS1-04).
   * *Condition* : Déverrouillage de la porte depuis le TGBT de SS1-02 ou carte de Miller.
   * *Débouché* : Arrive directement dans le Réfectoire du Personnel / Cuisine (E0-02).

3. 💨 **Voie C : La Gaine de Ventilation Principale (La Voie Infiltration / SS1-04)**
   * *Accès* : Grandes conduites d'aération de la Station de Ventilation (SS1-04).
   * *Condition* : Arrêter/inverser la turbine géante de 4m de diamètre (Tech DD 11).
   * *Débouché* : Arrive dans les faux-plafonds du Sas du Pont (E0-05) ou de la Cour (E0-04).

4. 🏗️ **Voie D : La Trappe du Monte-Charge (La Voie Armurerie / SS1-03)**
   * *Accès* : Cage du monte-charge dans la zone de stockage de la Blanchisserie (SS1-03).
   * *Condition* : Forcer le débrayage manuel de la cabine.
   * *Débouché* : Arrive directement à l'intérieur de l'Armurerie Principale de la Garnison (E0-03) !

```mermaid
graph TD
    subgraph SS1 ["SOUS-SOL -1 : CENTRALE TECHNIQUE & EAU"]
        SS1_3["SS1-03 : Blanchisserie"] -->|Voie A : Escalier A| E0_HALL["E0-HALL : Hall Administration"]
        SS1_2["SS1-02 : Centrale Électrique"] -->|Voie B : Escalier B| E0_2["E0-02 : Réfectoire Garde"]
        SS1_4["SS1-04 : Ventilation"] -->|Voie C : Gaine d'air| E0_5["E0-05 : Sas du Pont"]
        SS1_3 -->|Voie D : Monte-Charge| E0_3["E0-03 : Armurerie Principale E0"]
    end
```

---

## 🏛️ ÉTAGE 0 (REZ-DE-CHAUSSÉE) : ADMINISTRATION & POSTES DE CONTRÔLE

![Plan 3D Isométrique d'Étage 0](file:///d:/Cyberpunk/Saison2/Maps/ryker_e0_isometric_1785606976956.jpg)

### 📌 Logique de Circulation Étage 0
* **Le Cœur de Sécurité de Ryker**. Tout transit entre l'extérieur (le pont) et l'intérieur passe par le **Poste de Contrôle Sécurité (E0-01)**.
* **Le Hall Central de Distribution (E0-HALL)** distribue l'accès à la Cour de Promenade (E0-04), au Réfectoire (E0-02) et à l'Armurerie Principale (E0-03).

```mermaid
graph TD
    subgraph E0 ["ÉTAGE 0 : REZ-DE-CHAUSSÉE & ADMINISTRATION"]
        EXT_PONT["E0-05 : Sas du Pont Suspendu (Sortie)"] -->|Double Porte Marine| E0_1["E0-01 : Poste de Contrôle & Salle d'Écrans"]
        
        E0_1 -->|Sas Verre Blindé X-Ray| HALL_E0["Hall Central d'Administration (E0-HALL)"]
        
        HALL_E0 -->|Porte à Badge Agent| E0_2["E0-02 : Réfectoire du Personnel"]
        HALL_E0 -->|Biométrie Rétinienne| E0_3["E0-03 : Armurerie Principale P.S.S."]
        HALL_E0 -->|Grille Coulissante Lourde| E0_4["E0-04 : Cour de Promenade Fortifiée"]
        
        ESC_A["Escalier A (Arrivée des Sous-sols)"] --> HALL_E0
        ESC_B["Escalier B (Vers Blocs Cellulaires E1/E2)"] --> HALL_E0
        ASC_VIP["Ascenseur Express VIP"] -->|Vers E2 & Toit| E2_CMD["Étage 2 & Toit"]
    end
```

---

## 🏢 ÉTAGE 1 : BLOC CELLULAIRE PRINCIPAL & INFRASTRUCTURES DÉTENUS

![Plan 3D Isométrique de l'Étage 1](file:///d:/Cyberpunk/Saison2/Maps/ryker_e1_isometric_1785606992393.jpg)

### 📌 Logique de Circulation Étage 1 & Voies de Sortie vers l'Étage 2
* Niveau de détention sous haute surveillance. L'accès vers l'Étage 2 offre **4 voies tactiques distinctes** aux PJ :

1. 🚪 **Voie A : L'Escalier B (La Voie Principale Garde)**
   * *Accès* : Depuis les passerelles de garde E1-02.
   * *Débouché* : Arrive dans le Couloir Max-Sec (E2-CORR).

2. 🗝️ **Voie B : L'Ascenseur de Service des Parloirs (La Voie Discrète)**
   * *Accès* : Depuis le sas des parloirs visiteurs (E1-05).
   * *Débouché* : Arrive dans la Salle d'Interrogatoire (E2-02).

3. 🪜 **Voie C : La Gaine de Fluides Médicaux (La Voie Infiltration)**
   * *Accès* : Depuis l'Infirmerie Générale (E1-04).
   * *Débouché* : Arrive dans le Secteur de Maintenance Cyborgs (E2-03).

4. 🏗️ **Voie D : Le Monte-Charge Central (La Voie Lourde)**
   * *Accès* : Depuis la fosse des cellules (E1-01).
   * *Débouché* : Arrive directement au Centre de Commandement MelanIA (E2-04).

```mermaid
graph TD
    subgraph E1_E2 ["TRANSITION ÉTAGE 1 -> ÉTAGE 2"]
        E1_2["E1-02 : Passerelles de Garde"] -->|Voie A : Escalier B Continuité| E2_CORR["E2-CORR : Couloir Max-Sec"]
        E1_5["E1-05 : Parloirs Visiteurs"] -->|Voie B : Ascenseur Service Visiteurs| E2_2["E2-02 : Salle Interrogatoire"]
        E1_4["E1-04 : Infirmerie Générale"] -->|Voie C : Gaine de Fluides Médicaux| E2_3["E2-03 : Secteur Cyborgs"]
        E1_1["E1-01 : Fosse des Cellules"] -->|Voie D : Monte-Charge Central| E2_4["E2-04 : Commandement MelanIA"]
    end
```

---

## 🔒 ÉTAGE 2 : BLOC MAX-SEC & CENTRE DE COMMANDEMENT

![Plan 3D Isométrique de l'Étage 2](file:///d:/Cyberpunk/Saison2/Maps/ryker_e2_isometric_1785607010155.jpg)

### 📌 Logique de Circulation Étage 2 & Voies de Sortie vers Le Toit
* Niveau de sécurité maximale et de commandement stratégique. L'accès vers Le Toit offre **4 voies tactiques distinctes** aux PJ :

1. 🚪 **Voie A : L'Escalier VIP Blindé (Depuis E2-04)** : Mène directement à l'héliport VIP (T-01).
2. 🗝️ **Voie B : L'Ascenseur de Ravitaillement Aviation (Depuis E2-03)** : Mène au pied de l'antenne Truth.Net (T-02).
3. 🪜 **Voie C : La Gaine d'Évacuation des Fumées (Depuis E2-01)** : Émerge derrière les miradors de tir (T-03).
4. 🏗️ **Voie D : L'Échelle de Secours Extérieure (Depuis E2-02)** : Escalade la paroi extérieure vers la plateforme T-01.

```mermaid
graph TD
    subgraph E2_TOIT ["TRANSITION ÉTAGE 2 -> LE TOIT"]
        E2_4["E2-04 : Centre Commandement"] -->|Voie A : Escalier VIP Blindé| T1["T-01 : Héliport VIP / Piste AV"]
        E2_3["E2-03 : Secteur Cyborgs"] -->|Voie B : Ascenseur de Ravitaillement| T2["T-02 : Antenne Truth.Net"]
        E2_1["E2-01 : Max-Sec"] -->|Voie C : Gaine Évacuation Fumées| T3["T-03 : Miradors & Tourelles DCA"]
        E2_2["E2-02 : Interrogatoire"] -->|Voie D : Échelle de Secours Extérieure| T1_DECK["T-01 : Plateforme Héliport"]
    end
```

---

## 🚁 LE TOIT & EXTÉRIEURS FORTIFIÉS : HÉLIPORT & DCA

![Plan 3D Isométrique du Toit](file:///d:/Cyberpunk/Saison2/Maps/ryker_toit_isometric_1785607023595.jpg)

### 📌 Logique de Circulation Toit & 3 Vrais Modes de Fuite de la Prison

```mermaid
graph TD
    subgraph TOIT_ESCAPE ["LES 3 OPTIONS DE FUITE FINALE DU TOIT"]
        T1["T-01 : Héliport VIP"] -->|Option 1 : Vol de l'AV du Directeur| ESCAPE_AIR["🚁 Évasion Aérienne par le Ciel"]
        T2["T-02 : Antenne Truth.Net"] -->|Option 2 : Tyrolienne sur câble satellite| ESCAPE_ZIPLINE["🌉 Évasion par Saut/Tyrolienne sur le Pont"]
        T3["T-03 : Tourelles DCA"] -->|Option 3 : Piratage IFF DCA| ESCAPE_DCA["💥 Destruction de la Chasse P.S.S. & Fuite"]
    end
```
