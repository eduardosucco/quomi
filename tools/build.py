"""Gera release/Quomi.cmd: instalador de arquivo único com o app embutido."""
import base64
import hashlib
import io
import textwrap
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IGNORED = {"size.txt", "interval.txt", "options", "gemini-account", "reload", "theme.txt", "labels.json", "transparency.txt", "topmost.txt", "settings-changed", "refresh"}


def payload():
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in sorted((ROOT / "src").rglob("*")):
            relative = path.relative_to(ROOT / "src")
            if path.is_file() and not IGNORED & set(relative.parts):
                archive.write(path, relative.as_posix())
        for name in ("quomi.ico", "logo.svg"):
            archive.write(ROOT / "assets" / name, name)
        archive.write(ROOT / "LICENSE", "LICENSE")
    return "\n".join(textwrap.wrap(base64.b64encode(buffer.getvalue()).decode(), 100))


def main():
    template = (ROOT / "tools" / "installer.cmd").read_text(encoding="utf-8")
    output = ROOT / "release" / "Quomi.cmd"
    output.parent.mkdir(exist_ok=True)
    output.write_text(template.replace("__PAYLOAD__", payload()), encoding="utf-8", newline="\r\n")
    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    output.with_name("Quomi.cmd.sha256").write_text(f"{digest}  Quomi.cmd\n", encoding="utf-8")
    print(f"Instalador gerado: {output} ({output.stat().st_size} bytes)\nSHA-256: {digest}")


if __name__ == "__main__":
    main()
