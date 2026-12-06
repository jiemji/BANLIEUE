# Univers — Néo-New-York 2077 (`neo_new_york_2077`)

> **Monde autonome moteur** : `game/worlds/neo_new_york_2077/`  
> **Scénario pilote d'ouverture** : `ryker_ss3_reveil` (*Évasion de Ryker — Sous-Sol -3*)

---

## 1. Cadre & Géopolitique

En **2077**, après la seconde guerre civile américaine et la partition du continent en trois blocs (Californie, Dixie Land, République Orientale d'Amérique), **Néo-New-York** forme une conurbation tentaculaire de New York à Washington. Le président à vie **Donald J. Trump** règne depuis la Trump Tower originelle — maintenu artificiellement en vie pendant que l'IA **MelanIA** pilote les arbitrages du MegaGouvernement.

* **Manhattan Sud submergé** : les rues jusqu'à East Village sont devenues des canaux ; la population circule sur des échafaudages et des passerelles de fortune.
* **Central Park & Le Réservoir** : séparation nette entre Park Avenue (élites) et Harlem / décharge à ciel ouvert au nord-est ; le lac du Réservoir abrite un bidonville sur pilotis.
* **La Baie & Prison de Ryker** : forteresse pénitentiaire sous-marine opérée par **Patriot Security Solutions (P.S.S.)**, où les condamnés à mort sont secrètement placés en cryostase pour y être reconditionnés et greffés.

---

## 2. Factions en Présence

| Faction | Rôle | Figures / Ancrage |
|---|---|---|
| **Patriot Security Solutions (P.S.S.)** | Opérateur militaire et carcéral de Ryker | Sergent Miller (corrompu), Capitaine Vance |
| **MegaGouvernement / MelanIA** | Pouvoir central, financement des greffes noires | Sarah.Exe (Secrétaire d'État), Trump Tower |
| **Bratva / Scavs du Dr. Butcher** | Trafic clandestin d'organes « Bio-Fresh » | Barges maritimes infiltrées au SS-2 |
| **Underground Bed-Stuy** | Contre-culture pirate, fréquences sub-basses | **Lil' Z-RO** (*The Cypher*), déclencheur involontaire du réveil |

---

## 3. Système de Règles (`shared_rules/`)

Le monde utilise le **système générique du moteur** :
* **Dés (`dice`)** : `2d6 + Caractéristique + Compétence` contre DD.
* **Caractéristiques & Jauges (`per_stat`)** : `esprit` (Esprit), `corps` (Corps), `energie` (Énergie).
* **Ressources (`resources.json`)** :
  * `eurodollars` (`EB`) — monnaie courante et pots-de-vin.
  * `alerte_pss` (`0–10`) — niveau d'alerte de la garnison P.S.S.
  * `cyber_sync` (`0–100%`) — synchronisation / stabilité des implants expérimentaux.
* **Emplacements (`slots.json`)** : `tenue_corps`, `arme_poing`, `outil_cyber`, `puce_memoire`.

---

## 4. Scénario Pilote — `ryker_ss3_reveil` (Sous-Sol -3)

Les PJ se réveillent brutalement d'un coma cryogénique au **Sous-Sol -3 (Cyber-Clinique & Cryostase)** suite aux infrasons pirates diffusés depuis Bed-Stuy par **Lil' Z-RO**. Sans armes lourdes ni implants activés, ils doivent :
1. Se libérer de leurs sangles dans le **Bloc Cryo (`ss3_01_cryo`)**.
2. Traverser le **Bloc Opératoire Goldfinger (`ss3_02_bloc_op`)** où deux drones de désinfection décalibrés attaquent au laser (`encounter_ss3_drones`).
3. Fouiller le **Labo Neuro-Reconditionnement (`ss3_03_labo_neuro`)** et le **Bureau du Médecin-Chef (`ss3_04_bureau_medecin`)** pour récupérer le **Pass biométrique N1** (et découvrir le financement de **Sarah.Exe**).
4. Franchir le **Sas de Décontamination (`ss3_05_sas_decontam`)** vers le Sous-Sol -2.
