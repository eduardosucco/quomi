"""Gera release/Quomi.zip com um único Quomi.cmd, que instala sem extrair o zip.

Os arquivos do app vão em texto puro dentro do .cmd, cada um depois de uma linha
#QUOMI-FILE# <caminho>; só o ícone vai em base64.
"""
import base64
import hashlib
import textwrap
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IGNORED = {"size.txt", "interval.txt", "options", "gemini-account", "reload", "theme.txt", "labels.json", "transparency.txt", "topmost.txt", "settings-changed", "refresh"}


def app_files():
    for path in sorted((ROOT / "src").rglob("*")):
        relative = path.relative_to(ROOT / "src")
        if path.is_file() and not IGNORED & set(relative.parts):
            yield path, relative.as_posix()
    yield ROOT / "assets" / "logo.svg", "logo.svg"
    yield ROOT / "LICENSE", "LICENSE"


def entries():
    for path, name in app_files():
        text = path.read_text(encoding="utf-8").replace("\r\n", "\n")
        assert "#QUOMI-" not in text, f"marcador dentro de {name}"
        yield f"#QUOMI-FILE# {name}\n{text if text.endswith(chr(10)) else text + chr(10)}"
    icon = base64.b64encode((ROOT / "assets" / "quomi.ico").read_bytes()).decode()
    yield "#QUOMI-FILE# quomi.ico.b64\n" + "\n".join(textwrap.wrap(icon, 100)) + "\n"


def main():
    template = (ROOT / "tools" / "installer.cmd").read_text(encoding="utf-8").replace("\r\n", "\n")
    script = (template + "".join(entries())).replace("\n", "\r\n").encode("utf-8")
    output = ROOT / "release" / "Quomi.zip"
    output.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr("Quomi.cmd", script)
    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    output.with_name("Quomi.zip.sha256").write_text(f"{digest}  Quomi.zip\n", encoding="utf-8")
    print(f"Instalador gerado: {output} ({output.stat().st_size} bytes)\nSHA-256: {digest}")


if __name__ == "__main__":
    main()
