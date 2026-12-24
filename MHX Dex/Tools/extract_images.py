#!/usr/bin/env python3
"""Extract the exe's embedded images into an asset catalog.

Sources:
- `MHX_Dex.Resource Image.resources`: 2,581 game images (items, weapons, monsters, ...).
- `l.resources` (main window): the 21 module button icons, exported as `Module_<Key>`.
- `v.resources` (Meownster Hunters form): the monster checkbox's icon, exported as
  `PeliTeam_000` beside the zone pictures `PeliTeam_901`…`910`.

With `--equipment`, it reads the equipment pictures instead: `System.Data.SQLite.EF6.dll`
(assembly `Image_MHX_ImgFile`), whose six resources (`WpnImg`, `AmrImgM`, `AmrImgF`,
`PeliWpnImg`, `PeliAmrImg`, `KinsectImg`) hold the equipment pictures.

Usage (from the dex folder, `MHX Dex/`):
    python3 -I Tools/extract_images.py "Windows/MHX Dex.exe" "Xcode/MHX Dex/Resources/GameImages.xcassets"
    python3 -I Tools/extract_images.py --equipment "Windows/System.Data.SQLite.EF6.dll" "Xcode/MHX Dex/Resources/EquipmentImages.xcassets"
"""
import json
import os
import re
import shutil
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(REPO_ROOT, "MHXX Dex", "Tools"))
from dotnet_resources import embedded_image, manifest_resources, read_resources  # noqa: E402

FOLDERS = [
    (r"^Itm_GetType", "Gathering"),
    (r"^Itm_", "Items"),
    (r"^Wpn_", "Weapons"),
    (r"^Amr_", "Armor"),
    (r"^Mon_[BS]_", "Monsters"),
    (r"^MonPart_", "MonsterParts"),
    (r"^Awd_", "Awards"),
    (r"^Loc_", "Locations"),
    (r"^(Qst_Type|QstIcon)", "Quests"),
    (r"^PeliTeam_", "Prowler"),
    (r"^HHNote_", "HuntingHorn"),
    (r"^Flag_", "Flags"),
    (r"^Module_", "Modules"),
    (r".", "Misc"),
]


def folder_for(name: str) -> str:
    return next(f for pattern, f in FOLDERS if re.match(pattern, name))


def write_json(path: str, obj) -> None:
    with open(path, "w", encoding="utf-8") as f:
        json.dump(obj, f, indent=2)
        f.write("\n")


def main(exe_path: str, catalog: str) -> None:
    resources = manifest_resources(open(exe_path, "rb").read())

    images = {}
    for name, value in read_resources(resources["MHX_Dex.Resource Image.resources"]).items():
        images[name] = value
    for name, value in read_resources(resources["l.resources"]).items():
        m = re.fullmatch(r"_Button_(\w+)\.Image", name)
        if m:
            images[f"Module_{m.group(1)}"] = value
    images["PeliTeam_000"] = read_resources(resources["v.resources"])["_CheckBox_Icon000.Image"]

    if os.path.exists(catalog):
        shutil.rmtree(catalog)
    os.makedirs(catalog)
    info = {"info": {"author": "xcode", "version": 1}}
    write_json(os.path.join(catalog, "Contents.json"), info)

    counts = {}
    for name, value in sorted(images.items()):
        found = embedded_image(value[2]) if isinstance(value, tuple) else None
        if not found:
            print(f"warning: no image payload in {name}", file=sys.stderr)
            continue
        payload, ext = found
        folder = folder_for(name)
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
            "properties": {"preserves-vector-representation": False},
        })
        counts[folder] += 1

    total = sum(counts.values())
    print(f"wrote {total} images to {catalog}")
    for folder, n in sorted(counts.items()):
        print(f"  {folder:13} {n}")


def main_equipment(assembly_path: str, catalog: str) -> None:
    resources = manifest_resources(open(assembly_path, "rb").read())
    if os.path.exists(catalog):
        shutil.rmtree(catalog)
    os.makedirs(catalog)
    info = {"info": {"author": "xcode", "version": 1}}
    write_json(os.path.join(catalog, "Contents.json"), info)

    counts = {}
    size = 0
    for resource, blob in sorted(resources.items()):
        folder = resource.rsplit(" ", 1)[-1].removesuffix(".resources")
        os.makedirs(os.path.join(catalog, folder))
        write_json(os.path.join(catalog, folder, "Contents.json"), info)
        counts[folder] = 0
        for name, value in sorted(read_resources(blob).items()):
            found = embedded_image(value[2]) if isinstance(value, tuple) else None
            if not found:
                print(f"warning: no image payload in {folder}/{name}", file=sys.stderr)
                continue
            payload, ext = found
            imageset = os.path.join(catalog, folder, f"{name}.imageset")
            os.makedirs(imageset)
            filename = f"{name}.{ext}"
            with open(os.path.join(imageset, filename), "wb") as f:
                f.write(payload)
            write_json(os.path.join(imageset, "Contents.json"), {
                "images": [{"filename": filename, "idiom": "universal"}],
                "info": {"author": "xcode", "version": 1},
            })
            counts[folder] += 1
            size += len(payload)

    print(f"wrote {sum(counts.values())} pictures ({size / 1e6:.1f} MB) to {catalog}")
    for folder, n in sorted(counts.items()):
        print(f"  {folder:11} {n}")


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "--equipment":
        main_equipment(sys.argv[2], sys.argv[3])
    elif len(sys.argv) == 3:
        main(sys.argv[1], sys.argv[2])
    else:
        sys.exit(__doc__)
