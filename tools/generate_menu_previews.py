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

# Storyline uses a 137 x 41 logical pixel strip. Generate a separate high-DPI
# crop instead of holding each entire full-resolution card in memory.
strip_count = 0
for folder in sorted((root / "assets" / "heroes").iterdir()):
    if not folder.is_dir():
        continue
    for path in sorted((folder / "cards").glob("*")):
        if path.suffix.lower() not in extensions:
            continue
        target = output / "strips" / folder.name / "cards" / (path.stem + ".webp")
        target.parent.mkdir(parents=True, exist_ok=True)
        with Image.open(path) as original:
            image = ImageOps.exif_transpose(original).convert("RGBA")
            width, height = image.size
            top = round(height * 0.79)
            bottom = min(height, top + round(height * 0.21))
            image = image.crop((0, top, width, bottom))
            image.thumbnail((384, 384), Image.Resampling.LANCZOS)
            image.save(target, "WEBP", quality=94, method=4)
        strip_count += 1
print(f"Generated {strip_count} compact storyline strips")
