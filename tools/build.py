"""Gera release/Quomi.zip: o instalador Instalar Quomi.cmd e o app na pasta app."""
import hashlib
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IGNORED = {"size.txt", "interval.txt", "options", "gemini-account", "reload", "theme.txt", "labels.json", "transparency.txt", "topmost.txt", "settings-changed", "refresh"}


def app_files():
    for path in sorted((ROOT / "src").rglob("*")):
        relative = path.relative_to(ROOT / "src")
        if path.is_file() and not IGNORED & set(relative.parts):
            yield path, relative.as_posix()
    for name in ("quomi.ico", "logo.svg"):
        yield ROOT / "assets" / name, name
    yield ROOT / "LICENSE", "LICENSE"
    yield ROOT / "tools" / "install.ps1", "install.ps1"


def main():
    output = ROOT / "release" / "Quomi.zip"
    output.parent.mkdir(exist_ok=True)
    installer = (ROOT / "tools" / "installer.cmd").read_text(encoding="utf-8").replace("\r\n", "\n").replace("\n", "\r\n")
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr("Quomi/Instalar Quomi.cmd", installer.encode("utf-8"))
        for path, name in app_files():
            archive.write(path, f"Quomi/app/{name}")
    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    output.with_name("Quomi.zip.sha256").write_text(f"{digest}  Quomi.zip\n", encoding="utf-8")
    print(f"Instalador gerado: {output} ({output.stat().st_size} bytes)\nSHA-256: {digest}")


if __name__ == "__main__":
    main()
