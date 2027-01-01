"""Validate BTFaces and run the installable ZIP in an isolated exported game."""

import argparse
import os
import re
import shutil
import subprocess
import tempfile
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
ADDON = Path("addons/btfaces")
SEEDPATH = Path("addons/seedpath")
NOTICES = ("README.md", "LICENSE", "ICT-LICENSE.txt", "ICT-CREDITS.txt")
RUNTIME = {".gd", ".uid", ".res", ".tres", ".gdshader", ".gdshaderinc"}
FAILURES = re.compile(r"\bERROR:|\bassertion failed|\bleaked\b|resources? still in use|RID allocations? of type", re.I)
SIGNATURE = re.compile(r"^BTFaces mesh ([0-9a-f]{64})$", re.M)


def godot(project, *arguments, marker=None):
    command = [os.environ.get("GODOT", "godot"), "--headless", "--path", str(project)]
    try:
        result = subprocess.run(
            [*command, *map(str, arguments)],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=300,
        )
    except subprocess.TimeoutExpired as error:
        print((error.stdout or b"").decode(errors="replace"))
        raise SystemExit(f"Godot timed out in {project} ({arguments})") from error
    output = result.stdout
    if result.returncode or FAILURES.search(output) or (marker and marker not in output):
        raise SystemExit(f"Godot failed in {project} ({arguments})\n{output}")
    return output


def build_zip(project, work, tag):
    suffix = f"-{tag[1:]}" if tag else ""
    archive = work / f"btfaces-godot{suffix}.zip"
    addon = project / ADDON
    with ZipFile(archive, "w", compression=ZIP_DEFLATED) as package:
        for name in NOTICES:
            package.write(addon / name, ADDON / name)
        for path in sorted(addon.rglob("*")):
            if path.is_file() and path.suffix in RUNTIME:
                package.write(path, path.relative_to(project))
    return archive


def verify_install(archive, work, portrait=None):
    game = work / "game"
    shutil.copytree(ROOT / "tools/consumer", game, ignore=shutil.ignore_patterns(".gdignore"))
    shutil.copytree(ROOT / SEEDPATH, game / SEEDPATH)
    with ZipFile(archive) as package:
        package.extractall(game)
    godot(game, "--import")
    signature = SIGNATURE.search(godot(game))
    if not signature:
        raise SystemExit("The consumer did not produce a mesh signature.")
    player = work / "player"
    player.mkdir()
    pack = player / "game.pck"
    godot(game, "--export-pack", "Linux", pack)
    godot(player, "--main-pack", pack, marker=signature.group())
    if portrait:
        with tempfile.TemporaryDirectory(dir=work) as tmp:
            image = Path(tmp) / "portrait.png"
            result = subprocess.run([os.environ.get("GODOT", "godot"), "--path", str(player),
                                     "--main-pack", str(pack), "--audio-driver", "Dummy",
                                     "--resolution", "640x696", "--", str(image)],
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=180)
            if (result.returncode or FAILURES.search(result.stdout) or signature.group() not in result.stdout
                    or not image.is_file()):
                raise SystemExit(result.stdout)
            shutil.copyfile(image, portrait)
    print(f"Verified {archive.name} in a clean project and exported game.")
    print(signature.group())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, help="Copy the verified ZIP to this directory.")
    parser.add_argument("--tag", help="Name a release ZIP from its vX.Y.Z tag.")
    parser.add_argument("--portrait", type=Path, help="Render the exported game to a PNG on a graphical display.")
    args = parser.parse_args()
    if args.tag is not None and not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", args.tag):
        parser.error("--tag must be vX.Y.Z")
    if not shutil.which("perfect-doc"):
        raise SystemExit("Install Perfect Doc to run the offline documentation check.")
    subprocess.run(["perfect-doc", "--no-banner", "check", ".", "--offline"], cwd=ROOT, check=True)
    if not (ROOT / SEEDPATH / "seedpath.gd").is_file():
        raise SystemExit("Install Seedpath with python3 tools/setup.py before checking.")
    with tempfile.TemporaryDirectory(prefix="btfaces-check-") as temporary:
        work = Path(temporary)
        project = work / "project"
        shutil.copytree(
            ROOT, project,
            ignore=shutil.ignore_patterns(".git", ".godot", ".venv", "__pycache__", "dist"),
        )
        godot(project, "--import")
        print(godot(project, "--script", "res://tests/run.gd", marker="BTFaces tests passed"))
        print(godot(project, "--script", "res://tests/eyes.gd", marker="Eye contact passed"))
        print(godot(project, "--script", "res://tests/heads.gd", marker="Head generation passed"))
        print(godot(project, "--script", "res://tests/fittings.gd", marker="Head fittings passed"))
        print(godot(project, "--script", "res://tests/hair_age.gd", marker="Hair aging passed"))
        print(godot(project, "--script", "res://tests/history.gd", marker="Life history passed"))
        print(godot(project, "--script", "res://tests/identity.gd", marker="Resolved identities passed"))
        godot(project, "--script", "res://tests/workshop.gd", marker="Workshop checks passed")
        godot(project, "--script", "res://tests/detail.gd", marker="Detail and cache passed")
        archive = build_zip(project, work, args.tag)
        verify_install(archive, work, args.portrait)
        if args.output:
            args.output.mkdir(parents=True, exist_ok=True)
            shutil.copy2(archive, args.output / archive.name)


if __name__ == "__main__":
    main()
