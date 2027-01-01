"""Export the last passing run's named PetNest screenshots from the CI result bundle."""
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory


PAGES = ("01-home", "02-toss", "03-walk", "04-feed", "05-return", "06-widgets", "07-journal")
REQUIRED = {prefix + page for prefix in ("store-", "store-zh-") for page in PAGES}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("result")
    parser.add_argument("output", type=Path)
    parser.add_argument("--require", choices=["ipad"])  # Same pages on either simulator.
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)

    # release.yml supplies the filtered manifest to this exact xcresulttool command.
    with TemporaryDirectory(dir=args.output) as temp:
        folder = Path(temp) / "attachments"
        subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path", args.result,
                        "--output-path", str(folder)], check=True)
        manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
        found = {}
        for group in manifest:
            for item in group["attachments"]:
                if item.get("isAssociatedWithFailure"):
                    continue
                name = item.get("suggestedHumanReadableName") or ""
                match = re.match(r"^(store-[A-Za-z0-9-]+)(?=[_.]|$)", name)
                if not match:
                    continue
                filename = item["exportedFileName"]
                if Path(filename).name != filename or not filename.lower().endswith(".png"):
                    continue
                page = match[1]
                if page in found:
                    raise SystemExit(f"Duplicate screenshot: {page}")
                found[page] = folder / filename
        missing = REQUIRED - found.keys()
        if missing:
            raise SystemExit("Missing screenshots: " + ", ".join(sorted(missing)))
        for page, source in found.items():
            shutil.copyfile(source, args.output / (page + ".png"))
        print(f"Exported {len(found)} screenshots")


if __name__ == "__main__":
    main()
