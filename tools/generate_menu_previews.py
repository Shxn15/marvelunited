"""Generate compact menu thumbnails from original art, without modifying originals."""
from pathlib import Path
from PIL import Image, ImageOps

root = Path(__file__).resolve().parents[1]
output = root / "assets" / "previews"
output.mkdir(parents=True, exist_ok=True)
extensions = (".webp", ".png", ".jpg", ".jpeg")
sources = {}
for folder in sorted((root / "assets" / "heroes").iterdir()):
    if not folder.is_dir():
        continue
    for stem in ("turn", "portrait"):
        found = next((folder / (stem + ext) for ext in extensions
                      if (folder / (stem + ext)).is_file()), None)
        if found:
            sources[folder.name] = found
            break
textures = root / "assets" / "textures"
for folder in sorted(textures.iterdir()):
    if folder.is_dir() and (folder / "back.webp").is_file():
        sources.setdefault(folder.name, folder / "back.webp")
for stem in ("portraits", "turns"):
    for path in sorted((textures / stem).glob("*")):
        if path.suffix.lower() in extensions:
            if stem == "turns" and path.stem not in {p.name for p in (root / "assets" / "heroes").iterdir()}:
                sources[path.stem] = path
            else:
                sources.setdefault(path.stem, path)
for actor, path in sources.items():
    with Image.open(path) as original:
        image = ImageOps.exif_transpose(original).convert("RGBA")
        image.thumbnail((384, 512), Image.Resampling.LANCZOS)
        image.save(output / (actor + ".webp"), "WEBP", quality=86, method=4)
print(f"Generated {len(sources)} menu previews")
