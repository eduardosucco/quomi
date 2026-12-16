"""Gera release/Quomi.cmd: instalador de arquivo único com o app embutido."""
import base64
import io
import textwrap
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def payload():
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in sorted((ROOT / "src").rglob("*")):
            if path.is_file() and path.name != "size.txt":
                archive.write(path, path.relative_to(ROOT / "src").as_posix())
        for name in ("quomi.ico", "logo.svg"):
            archive.write(ROOT / "assets" / name, name)
    return "\n".join(textwrap.wrap(base64.b64encode(buffer.getvalue()).decode(), 100))


def main():
    template = (ROOT / "tools" / "installer.cmd").read_text(encoding="utf-8")
    output = ROOT / "release" / "Quomi.cmd"
    output.parent.mkdir(exist_ok=True)
    content = template.replace("__PAYLOAD__", payload())
    output.write_text(content, encoding="utf-8", newline="\r\n")
    print(f"Instalador gerado: {output} ({output.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
