#!/usr/bin/env python3
"""
Validateur neutre et agnostique de packs Monde / Scénario pour Banlieue Engine.
Usage :
  python tools/validate_world.py
  python tools/validate_world.py --world banlieue_1982
"""

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME_DIR = ROOT / "game"
WORLDS_DIR = GAME_DIR / "worlds"
SCENARIOS_DIR = GAME_DIR / "data" / "scenarios"
SCRIPTS_DIR = GAME_DIR / "scripts"

FORBIDDEN_CORE_IDS = [
    "couvre_feu_galaxian",
    "ronde_du_canal",
    "greve_citroen_aulnay",
    "arene_tactique_quai",
    "box_garage",
    "tour_b_hall",
    "quai_gare_y",
    "galaxian_mjc",
    "cousin_so",
    "so_veteran",
    "skin_nerveux",
    "karim",
    "nadia",
    "banlieue_1982",
    "chroniques_citadelle",
    "station_omega",
]


def load_json(path: Path, errors: list[str]):
    try:
        with path.open("r", encoding="utf-8") as f:
            return json.load(f)
    except Exception as exc:
        errors.append(f"JSON invalide ({path.relative_to(ROOT)}): {exc}")
        return None


def resolve_res_path(raw: str, pack_dir: Path, world_dir: Path | None) -> Path | None:
    s = raw.strip()
    if not s:
        return None
    if s.startswith("res://"):
        return GAME_DIR / s[len("res://"):]
    if s.startswith("world://") and world_dir is not None:
        return world_dir / s[len("world://"):]
    return pack_dir / s


def discover_scenarios(target_world: str | None) -> list[tuple[Path, Path | None]]:
    packs: list[tuple[Path, Path | None]] = []
    if WORLDS_DIR.is_dir():
        for wdir in sorted(WORLDS_DIR.iterdir()):
            if not wdir.is_dir():
                continue
            if target_world and wdir.name != target_world:
                continue
            wjson = wdir / "world.json"
            if wjson.is_file():
                scen_sub = wdir / "scenarios"
                if scen_sub.is_dir():
                    for sdir in sorted(scen_sub.iterdir()):
                        if sdir.is_dir() and (sdir / "scenario.json").is_file():
                            packs.append((sdir, wdir))
            elif (wdir / "scenario.json").is_file():
                packs.append((wdir, wdir))
    if not target_world and SCENARIOS_DIR.is_dir():
        for sdir in sorted(SCENARIOS_DIR.iterdir()):
            if sdir.is_dir() and (sdir / "scenario.json").is_file():
                packs.append((sdir, None))
    return packs


def validate_scenario(pack_dir: Path, world_dir: Path | None, errors: list[str]) -> str:
    man = load_json(pack_dir / "scenario.json", errors)
    if not isinstance(man, dict):
        return pack_dir.name
    sid = str(man.get("id", pack_dir.name))
    if not sid or not str(man.get("title", "")).strip():
        errors.append(f"[{sid}] scenario.json doit définir 'id' et 'title'")

    # Valider syntaxe de tous les JSON du pack
    for jf in pack_dir.rglob("*.json"):
        load_json(jf, errors)

    # Collecter lieux, dialogues, rencontres
    loc_ids: set[str] = set()
    locs_dir = pack_dir / "locations"
    if locs_dir.is_dir():
        for lf in locs_dir.glob("*.json"):
            ld = load_json(lf, errors)
            if isinstance(ld, dict) and ld.get("id"):
                loc_ids.add(str(ld["id"]))

    dlg_ids: set[str] = set()
    dlgs_dir = pack_dir / "dialogues"
    if dlgs_dir.is_dir():
        for df in dlgs_dir.glob("*.json"):
            dd = load_json(df, errors)
            if isinstance(dd, dict) and dd.get("id"):
                dlg_ids.add(str(dd["id"]))
                nodes = dd.get("nodes", {})
                if isinstance(nodes, dict):
                    for nid, nd in nodes.items():
                        if not isinstance(nd, dict):
                            continue
                        for ch in nd.get("choices", []) if isinstance(nd.get("choices"), list) else []:
                            if not isinstance(ch, dict):
                                continue
                            nxt = str(ch.get("next", "")).strip()
                            if nxt and nxt != "__close__" and nxt not in nodes:
                                errors.append(f"[{sid}] dialogue '{dd['id']}' nœud '{nid}': next='{nxt}' introuvable")

    enc_dir = pack_dir / "encounters"
    if enc_dir.is_dir():
        for ef in enc_dir.glob("*.json"):
            ed = load_json(ef, errors)
            if isinstance(ed, dict):
                eloc = str(ed.get("location_id", "")).strip()
                if eloc and loc_ids and eloc not in loc_ids:
                    errors.append(f"[{sid}] encounter '{ed.get('id', ef.name)}': location_id='{eloc}' inconnu")

    start_loc = str(man.get("start_location", "")).strip()
    if start_loc and loc_ids and start_loc not in loc_ids:
        errors.append(f"[{sid}] start_location='{start_loc}' inconnu")
    intro_dlg = str(man.get("intro_dialogue", "")).strip()
    if intro_dlg and dlg_ids and intro_dlg not in dlg_ids:
        errors.append(f"[{sid}] intro_dialogue='{intro_dlg}' inconnu")

    # Vérifier world_bootstrap.gd éventuel
    wb = (world_dir / "world_bootstrap.gd") if world_dir else (pack_dir / "world_bootstrap.gd")
    if wb.is_file():
        txt = wb.read_text(encoding="utf-8")
        if "register_world_extensions" not in txt:
            errors.append(f"[{sid}] {wb.name} présent mais sans méthode register_world_extensions")

    return f"{sid}({len(loc_ids)} locs, {len(dlg_ids)} dlgs)"


def audit_core_scripts(errors: list[str]) -> int:
    gd_files = list(SCRIPTS_DIR.rglob("*.gd"))
    pattern = re.compile(r'"(' + "|".join(re.escape(x) for x in FORBIDDEN_CORE_IDS) + r')"')
    for gf in gd_files:
        for lineno, line in enumerate(gf.read_text(encoding="utf-8").splitlines(), start=1):
            stripped = line.strip()
            if stripped.startswith("#"):
                continue
            m = pattern.search(line)
            if m:
                errors.append(f"ID spécifique détecté dans le cœur ({gf.relative_to(ROOT)}:{lineno}): '{m.group(1)}'")
    return len(gd_files)


def main() -> int:
    parser = argparse.ArgumentParser(description="Validateur neutre de mondes Banlieue Engine")
    parser.add_argument("--world", help="ID d'un monde spécifique dans game/worlds/", default=None)
    args = parser.parse_args()

    errors: list[str] = []
    if WORLDS_DIR.is_dir():
        for wdir in sorted(WORLDS_DIR.iterdir()):
            if wdir.is_dir() and (not args.world or wdir.name == args.world):
                wj = wdir / "world.json"
                if wj.is_file():
                    wd = load_json(wj, errors)
                    if isinstance(wd, dict) and (not wd.get("id") or not wd.get("title")):
                        errors.append(f"world.json incomplet dans {wdir.name}")
                for jf in (wdir / "shared_rules").rglob("*.json") if (wdir / "shared_rules").is_dir() else []:
                    load_json(jf, errors)

    packs = discover_scenarios(args.world)
    summaries = [validate_scenario(p, w, errors) for p, w in packs]
    n_gd = audit_core_scripts(errors)

    if errors:
        for e in errors:
            print(f"ERROR: {e}", file=sys.stderr)
        return 1

    print(f"WORLD VALIDATION PASSED: {len(summaries)} scenario(s) [{', '.join(summaries)}], {n_gd} GDScript files, 0 errors.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
