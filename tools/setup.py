"""Install the verified Godot dependency without replacing an existing add-on."""
import argparse
import hashlib
import io
import shutil
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.request import urlopen
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
URL = "https://github.com/btfranklin/seedpath/releases/download/v0.1.0/seedpath-godot-0.1.0.zip"
SHA256 = "c4bbf4190830b251b68d5f33cfd6ed3283bdebd2335cb81baeab63efa522785e"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, help="Local copy of the official Seedpath 0.1.0 ZIP")
    args = parser.parse_args()
    target = ROOT / "addons/seedpath"
    if (target / "seedpath.gd").is_file():
        print("Using existing Seedpath. BTFaces requires 0.1.0 or later.")
        return
    if target.exists():
        raise SystemExit(f"An incomplete installation exists at {target}. Check it before continuing.")
    data = args.archive.read_bytes() if args.archive else urlopen(URL, timeout=60).read()
    if hashlib.sha256(data).hexdigest() != SHA256:
        raise SystemExit("Seedpath release checksum mismatch")
    with TemporaryDirectory(prefix="btfaces-setup-") as tmp, ZipFile(io.BytesIO(data)) as package:
        package.extractall(tmp)
        shutil.copytree(Path(tmp) / "addons/seedpath", target)
    print("Installed Seedpath for Godot.")


if __name__ == "__main__":
    main()
