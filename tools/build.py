"""Gera release/Quomi-Setup.exe com NSIS, o SHA-256 e os manifestos do winget."""
import hashlib
import os
import shutil
import subprocess
from pathlib import Path

VERSION = "0.5.2"
ROOT = Path(__file__).resolve().parent.parent
RELEASE = ROOT / "release"
STAGE = RELEASE / "stage"
SETUP = RELEASE / "Quomi-Setup.exe"
IGNORED = {"size.txt", "options"}


def stage():
    shutil.rmtree(STAGE, ignore_errors=True)
    shutil.copytree(ROOT / "src", STAGE, ignore=lambda folder, names: [n for n in names if n in IGNORED])
    for name in ("quomi.ico", "logo.svg"):
        shutil.copy(ROOT / "assets" / name, STAGE)
    shutil.copy(ROOT / "LICENSE", STAGE)


def compile_setup():
    makensis = os.environ.get("MAKENSIS") or shutil.which("makensis")
    if not makensis:
        raise SystemExit("makensis não encontrado: instale o NSIS ou defina MAKENSIS")
    subprocess.run(
        [makensis, "-V2", f"-DVERSION={VERSION}", f"-DOUTFILE={SETUP}", f"-DSTAGE={STAGE}",
         f"-DASSETS={ROOT / 'assets'}", str(ROOT / "tools" / "installer.nsi")],
        check=True,
    )


def write_manifests(digest):
    target = ROOT / "winget" / "manifests" / "e" / "EduardoSucco" / "Quomi" / VERSION
    shutil.rmtree(target.parent, ignore_errors=True)
    target.mkdir(parents=True)
    values = {"VERSION": VERSION, "SHA256": digest.upper()}
    for template in (ROOT / "tools" / "winget").glob("*.yaml"):
        text = template.read_text(encoding="utf-8")
        for key, value in values.items():
            text = text.replace(f"__{key}__", value)
        (target / template.name).write_text(text, encoding="utf-8")


def main():
    stage()
    compile_setup()
    shutil.rmtree(STAGE)
    digest = hashlib.sha256(SETUP.read_bytes()).hexdigest()
    SETUP.with_name(SETUP.name + ".sha256").write_text(f"{digest}  {SETUP.name}\n", encoding="utf-8")
    write_manifests(digest)
    print(f"Instalador gerado: {SETUP} ({SETUP.stat().st_size} bytes)\nSHA-256: {digest}")


if __name__ == "__main__":
    main()
