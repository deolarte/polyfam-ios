#!/usr/bin/env python3
"""Generate and package PolyFam card artwork without storing media in the repo.

Hybrid mode uses Microsoft Fluent Emoji 3D PNGs for common nouns and Gemini
transparent image generation for culturally specific cards. The workflow runs
this in an ephemeral GitHub Actions runner and publishes only release assets.
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
import re
import shutil
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

from PIL import Image

FLUENT_RAW = "https://raw.githubusercontent.com/microsoft/fluentui-emoji/main/assets/{folder}/3D/{file}_3d.png"
CULTURAL_TERMS = {
    "food-bbq-pork-bun", "food-shrimp-dumpling", "food-dumpling",
    "food-tea", "food-soup", "food-noodles", "food-cake",
}
FLUENT_OVERRIDES = {
    "food-ice-cream": "ice-cream",
    "home-phone": "mobile-phone",
    "home-chopsticks": "chopsticks",
}


def slug_for(card: dict) -> str:
    return FLUENT_OVERRIDES.get(card["id"], re.sub(r"[^a-z0-9]+", "-", card["englishText"].lower()).strip("-"))


def fluent_image(card: dict) -> bytes | None:
    if card["id"] in CULTURAL_TERMS:
        return None
    slug = slug_for(card)
    folder = urllib.parse.quote(slug.replace("-", " ").capitalize())
    file_slug = slug.replace("-", "_")
    request = urllib.request.Request(
        FLUENT_RAW.format(folder=folder, file=file_slug),
        headers={"User-Agent": "PolyFam-pack-builder"},
    )
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return response.read()
    except (urllib.error.HTTPError, urllib.error.URLError):
        return None


def gemini_image(card: dict, model: str) -> bytes:
    api_key = os.environ.get("GEMINI_API_KEY")
    if not api_key:
        raise RuntimeError(f"GEMINI_API_KEY is required for cultural card {card['id']}")
    from google import genai

    client = genai.Client(api_key=api_key)
    prompt = (
        "Create a friendly, accurate 3D children's language-learning illustration of "
        f"{card['englishText']} ({card['mandarinCharacters']}). Include the culturally correct object, "
        "centered, isolated, transparent background, no text, no letters, no watermark."
    )
    response = client.models.generate_content(
        model=model,
        contents=prompt,
        config={"response_modalities": ["IMAGE"]},
    )
    for candidate in response.candidates or []:
        for part in candidate.content.parts or []:
            if getattr(part, "inline_data", None):
                return part.inline_data.data
    raise RuntimeError(f"Gemini returned no image for {card['id']}")


def to_webp(data: bytes) -> bytes:
    image = Image.open(io.BytesIO(data)).convert("RGBA")
    image.thumbnail((512, 512), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    canvas.alpha_composite(image, ((512 - image.width) // 2, (512 - image.height) // 2))
    output = io.BytesIO()
    canvas.save(output, format="WEBP", quality=85, method=6)
    return output.getvalue()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--seed-dir", default="Sources/PolyFamCore/Resources/SeedPacks")
    parser.add_argument("--output-dir", default="dist/media-packs")
    parser.add_argument("--release-base-url", default="https://github.com/deolarte/polyfam-ios/releases/download/packs-latest")
    parser.add_argument("--budget-model", action="store_true", help="Use the lower-cost Gemini image model")
    args = parser.parse_args()

    seed_dir = Path(args.seed_dir)
    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    model = "gemini-3.1-flash-lite-image" if args.budget_model else "gemini-nano-banana-2.1"
    manifest = {"schemaVersion": 1, "packs": []}

    with tempfile.TemporaryDirectory() as temp_name:
        temp_root = Path(temp_name)
        for seed_path in sorted(seed_dir.glob("*.json")):
            bundle = json.loads(seed_path.read_text())
            topic_dir = temp_root / bundle["topicId"]
            images_dir = topic_dir / "images"
            images_dir.mkdir(parents=True)
            (topic_dir / "cards.json").write_text(json.dumps(bundle, ensure_ascii=False, indent=2) + "\n")

            for card in bundle["cards"]:
                raw = fluent_image(card) or gemini_image(card, model)
                (images_dir / f"{card['id']}.webp").write_bytes(to_webp(raw))

            archive_name = f"{bundle['topicId']}-v{bundle['version']}.zip"
            archive_path = output_dir / archive_name
            with zipfile.ZipFile(archive_path, "w", zipfile.ZIP_DEFLATED) as archive:
                for file_path in topic_dir.rglob("*"):
                    if file_path.is_file():
                        archive.write(file_path, file_path.relative_to(topic_dir))
            archive_sha = hashlib.sha256(archive_path.read_bytes()).hexdigest()
            manifest["packs"].append({
                "id": bundle["topicId"], "title": bundle["title"], "iconName": bundle["iconName"],
                "version": bundle["version"], "sizeBytes": archive_path.stat().st_size,
                "downloadURL": f"{args.release_base_url}/{archive_name}",
                "sha256": archive_sha, "cardCount": len(bundle["cards"]),
            })

    (output_dir / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
    print(f"Generated {len(manifest['packs'])} packs in {output_dir}")


if __name__ == "__main__":
    main()
