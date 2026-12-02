#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

OUT_DIR="$ROOT_DIR/build/windows"
STAGE_DIR="$OUT_DIR/SwiftPiano-Windows-x64"
ZIP_PATH="$OUT_DIR/SwiftPiano-Windows-x64.zip"
EXE_PATH="$STAGE_DIR/SwiftPiano.exe"
SHA_PATH="$OUT_DIR/SHA256SUMS.txt"

if ! command -v godot >/dev/null 2>&1; then
    echo "Error: No se encontro el binario de Godot en el sistema." >&2
    exit 1
fi

GODOT_VER="$(godot --version | awk -F. '{print $1"."$2"."$3"."$4}')"
TEMPLATE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${GODOT_VER}"
if [ ! -f "$TEMPLATE_DIR/windows_release_x86_64.exe" ]; then
    echo "Error: No se encontro la plantilla de exportacion de Windows en: $TEMPLATE_DIR/windows_release_x86_64.exe" >&2
    exit 1
fi

echo "==> Preparando directorio de compilacion para Windows x64..."
rm -rf "$STAGE_DIR" "$ZIP_PATH" "$SHA_PATH"
mkdir -p "$STAGE_DIR"

echo "==> Importando recursos del proyecto en modo headless..."
godot --headless --path "$ROOT_DIR" --editor --quit

echo "==> Exportando ejecutable autocontenido (SwiftPiano.exe con PCK embebido)..."
godot --headless --path "$ROOT_DIR" --export-release "Windows Desktop" "$EXE_PATH"

if [ ! -f "$EXE_PATH" ]; then
    echo "Error: La exportacion no genero $EXE_PATH" >&2
    exit 1
fi

echo "==> Verificando cabecera PE32+ y paquete GDPC embebido..."
python3 - "$EXE_PATH" <<'PY'
import struct, sys

path = sys.argv[1]
with open(path, "rb") as f:
    mz = f.read(2)
    assert mz == b"MZ", f"Cabecera MZ invalida: {mz!r}"
    f.seek(0x3C)
    pe_offset = struct.unpack("<I", f.read(4))[0]
    f.seek(pe_offset)
    pe_sig = f.read(4)
    assert pe_sig == b"PE\x00\x00", f"Firma PE invalida: {pe_sig!r}"
    machine = struct.unpack("<H", f.read(2))[0]
    assert machine == 0x8664, f"Arquitectura inesperada: 0x{machine:x} (esperado x86_64 0x8664)"
    f.seek(-4, 2)
    tail = f.read(4)
    assert tail == b"GDPC", f"Paquete PCK embebido no detectado al final del ejecutable (tail={tail!r})"
    f.seek(-12, 2)
    pck_size = struct.unpack("<Q", f.read(8))[0]
    f.seek(0, 2)
    total_size = f.tell()
    print(f"    OK: PE32+ x86_64 ({total_size / (1024*1024):.1f} MB totales, PCK embebido {pck_size / (1024*1024):.1f} MB)")
PY

echo "==> Agregando lanzador de compatibilidad y licencias..."
printf '@echo off\r\nstart "" "%%~dp0SwiftPiano.exe" --rendering-method gl_compatibility\r\n' > "$STAGE_DIR/SwiftPiano-Compatibilidad.bat"
cp "$ROOT_DIR/LICENSE" "$STAGE_DIR/LICENSE.txt"
cp "$ROOT_DIR/assets/grand_piano/ATTRIBUTION.md" "$STAGE_DIR/ATTRIBUTION-Salamander.md"
cat <<'EOF' > "$STAGE_DIR/LEEME.txt"
SwiftPiano para Windows (64 bits)
=================================

Ejecucion:
1. Descomprime toda la carpeta en tu equipo.
2. Ejecuta SwiftPiano.exe.
3. Si tu equipo no soporta Vulkan o ves problemas graficos, ejecuta
   SwiftPiano-Compatibilidad.bat (inicia con OpenGL Compatibility).

Nota de Windows SmartScreen:
Al ser una aplicacion independiente sin certificado comercial de firma,
Windows puede mostrar un aviso la primera vez. Pulsa "Mas informacion"
y luego "Ejecutar de todas formas".

Requisitos:
- Windows 10 o Windows 11 (64 bits).
- No requiere Python, Godot ni conexion a Internet.
EOF

echo "==> Empaquetando archivo ZIP distribuible..."
python3 - "$STAGE_DIR" "$ZIP_PATH" <<'PY'
import os, sys, zipfile

stage_dir, zip_path = sys.argv[1], sys.argv[2]
base_name = os.path.basename(stage_dir)
with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
    for root, _, files in os.walk(stage_dir):
        for fn in sorted(files):
            full = os.path.join(root, fn)
            rel = os.path.join(base_name, os.path.relpath(full, stage_dir))
            zf.write(full, rel)
print(f"    ZIP generado: {zip_path} ({os.path.getsize(zip_path) / (1024*1024):.1f} MB)")
PY

(cd "$OUT_DIR" && sha256sum "$(basename "$ZIP_PATH")" > "$SHA_PATH")
echo "==> Suma SHA-256:"
cat "$SHA_PATH"
echo "==> Exportacion para Windows completada con exito."
