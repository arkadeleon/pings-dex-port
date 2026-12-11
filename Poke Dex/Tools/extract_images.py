#!/usr/bin/env python3
"""Extract Poke Dex's embedded images into Xcode asset catalogs.

Sources:
- `Windows/PokeDex.exe`:
  - `PokeDex.Resource Image.resources`: Poké Balls (`PokeBall_01..27`), `IT_TM_01`, flags, and
    small UI icons. Localized status text bitmaps (`Stat_*`) are skipped in favor of native views.
  - `a.resources`: module button icons (`Module_<Key>`) and game version icons (`GameID_<N>`).
- `Windows/System.Data.SQLite.EF6.dll` (disguised assembly `Image_PokeDex_ImgFile`):
  - Small icons & diagrams go into `GameImages.xcassets`:
    `PM_Small` (1,051), `IT_Small` (753), `PM_Shape` (14), `IT_Bag` (8), `MV_Category` (3),
    `MV_Range` (9).
  - Full-size artwork goes into `ArtworkImages.xcassets` (`--artwork`):
    `PM_Big` (1,051), `IT_Big` (501).
  - Localized bitmap text packs (`Type`, `PM_BSEV`) are skipped in favor of native Retina views.

Usage (from the dex folder, `Poke Dex/`):
    python3 -I Tools/extract_images.py "Windows/PokeDex.exe" "Windows/System.Data.SQLite.EF6.dll" "Xcode/Poke Dex/Resources/GameImages.xcassets"
    python3 -I Tools/extract_images.py --artwork "Windows/System.Data.SQLite.EF6.dll" "Xcode/Poke Dex/Resources/ArtworkImages.xcassets"
"""
import json
import os
import re
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dotnet_resources import embedded_image, manifest_resources, read_resources  # noqa: E402

GAME_EF6_RESOURCES = {
    "PM_Small",
    "IT_Small",
    "PM_Shape",
    "IT_Bag",
    "MV_Category",
    "MV_Range",
}

ARTWORK_EF6_RESOURCES = {
    "PM_Big",
    "IT_Big",
}


def write_json(path: str, obj) -> None:
    with open(path, "w", encoding="utf-8") as f:
        json.dump(obj, f, indent=2)
        f.write("\n")


def init_catalog(catalog: str) -> dict:
    if os.path.exists(catalog):
        shutil.rmtree(catalog)
    os.makedirs(catalog)
    info = {"info": {"author": "xcode", "version": 1}}
    write_json(os.path.join(catalog, "Contents.json"), info)
    return info


def write_imageset(catalog: str, folder: str, name: str, payload: bytes, ext: str, info: dict, counts: dict) -> None:
    folder_path = os.path.join(catalog, folder)
    if folder not in counts:
        os.makedirs(folder_path)
        write_json(os.path.join(folder_path, "Contents.json"), info)
        counts[folder] = 0
    imageset = os.path.join(folder_path, f"{name}.imageset")
    os.makedirs(imageset)
    filename = f"{name}.{ext}"
    with open(os.path.join(imageset, filename), "wb") as f:
        f.write(payload)
    write_json(os.path.join(imageset, "Contents.json"), {
        "images": [{"filename": filename, "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
    })
    counts[folder] += 1


def folder_for_exe_image(name: str) -> str:
    if name.startswith("PokeBall_"):
        return "PokeBalls"
    if name.startswith("Flag_"):
        return "Flags"
    if name.startswith("Module_"):
        return "Modules"
    if name.startswith("GameID_"):
        return "GameVersions"
    return "Misc"


def main_game(exe_path: str, ef6_path: str, catalog: str) -> None:
    info = init_catalog(catalog)
    counts = {}
    size = 0

    exe_res = manifest_resources(open(exe_path, "rb").read())
    exe_images = {}
    for name, value in read_resources(exe_res["PokeDex.Resource Image.resources"]).items():
        if name.startswith("Stat_"):
            continue  # Replaced by native StatusBadgeView
        exe_images[name] = value

    for name, value in read_resources(exe_res["a.resources"]).items():
        m = re.fullmatch(r"_Button_(\w+)\.Image", name)
        if m:
            exe_images[f"Module_{m.group(1)}"] = value
            continue
        m = re.fullmatch(r"_Menu_GameID(\d+)\.Image", name)
        if m:
            exe_images[f"GameID_{m.group(1)}"] = value

    for name, value in sorted(exe_images.items()):
        found = embedded_image(value[2]) if isinstance(value, tuple) else None
        if not found:
            print(f"warning: no image payload in {name}", file=sys.stderr)
            continue
        payload, ext = found
        write_imageset(catalog, folder_for_exe_image(name), name, payload, ext, info, counts)
        size += len(payload)

    ef6_res = manifest_resources(open(ef6_path, "rb").read())
    for resource, blob in sorted(ef6_res.items()):
        folder = resource.rsplit(" ", 1)[-1].removesuffix(".resources")
        if folder not in GAME_EF6_RESOURCES:
            continue
        for name, value in sorted(read_resources(blob).items()):
            found = embedded_image(value[2]) if isinstance(value, tuple) else None
            if not found:
                print(f"warning: no image payload in {folder}/{name}", file=sys.stderr)
                continue
            payload, ext = found
            write_imageset(catalog, folder, name, payload, ext, info, counts)
            size += len(payload)

    print(f"wrote {sum(counts.values())} images ({size / 1e6:.2f} MB) to {catalog}")
    for folder, n in sorted(counts.items()):
        print(f"  {folder:14} {n}")


def main_artwork(ef6_path: str, catalog: str) -> None:
    info = init_catalog(catalog)
    counts = {}
    size = 0

    ef6_res = manifest_resources(open(ef6_path, "rb").read())
    for resource, blob in sorted(ef6_res.items()):
        folder = resource.rsplit(" ", 1)[-1].removesuffix(".resources")
        if folder not in ARTWORK_EF6_RESOURCES:
            continue
        for name, value in sorted(read_resources(blob).items()):
            found = embedded_image(value[2]) if isinstance(value, tuple) else None
            if not found:
                print(f"warning: no image payload in {folder}/{name}", file=sys.stderr)
                continue
            payload, ext = found
            write_imageset(catalog, folder, name, payload, ext, info, counts)
            size += len(payload)

    print(f"wrote {sum(counts.values())} artwork images ({size / 1e6:.2f} MB) to {catalog}")
    for folder, n in sorted(counts.items()):
        print(f"  {folder:14} {n}")


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "--artwork":
        main_artwork(sys.argv[2], sys.argv[3])
    elif len(sys.argv) == 4:
        main_game(sys.argv[1], sys.argv[2], sys.argv[3])
    else:
        sys.exit(__doc__)
