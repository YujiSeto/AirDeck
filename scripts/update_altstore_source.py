#!/usr/bin/env python3
"""Updates docs/apps.json (AltStore / SideStore source feed) for a new AirDeck release."""

import argparse
import datetime
import hashlib
import json
from pathlib import Path


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", default="docs/apps.json")
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", required=True)
    parser.add_argument("--ipa", required=True)
    parser.add_argument("--repo", default="YujiSeto/AirDeck")
    parser.add_argument("--notes", default="")
    args = parser.parse_args()

    source_path = Path(args.source)
    ipa_path = Path(args.ipa)

    version = args.version.lstrip("v")
    tag = f"v{version}"
    size = ipa_path.stat().st_size
    digest = sha256_file(ipa_path)
    now_iso = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    data = json.loads(source_path.read_text(encoding="utf-8"))
    app = data["apps"][0]
    versions = [v for v in app.get("versions", []) if v.get("version") != version]

    new_entry = {
        "version": version,
        "buildVersion": str(args.build),
        "date": now_iso,
        "localizedDescription": args.notes or f"AirDeck {tag} release.",
        "downloadURL": f"https://github.com/{args.repo}/releases/download/{tag}/{ipa_path.name}",
        "size": size,
        "sha256": digest,
        "minOSVersion": "16.0",
    }

    app["versions"] = [new_entry] + versions
    source_path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    print(f"Updated {source_path} with AirDeck {version} (build {args.build}, {size} bytes, sha256={digest[:12]}...)")


if __name__ == "__main__":
    main()
