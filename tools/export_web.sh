#!/usr/bin/env bash
# Exporta la versión web a build/web/ (sin hilos: no pide encabezados COOP/COEP).
# Si export_presets.cfg no tiene un preset "Web", le agrega el de tools/web_export_preset.cfg.
# Uso: tools/export_web.sh            (necesita las plantillas de exportación de Godot instaladas)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
if ! grep -q 'platform="Web"' export_presets.cfg 2>/dev/null; then
	n=0
	if [ -f export_presets.cfg ]; then
		n=$(grep -cE '^\[preset\.[0-9]+\]$' export_presets.cfg || true)
		echo "" >> export_presets.cfg
	fi
	sed "s/preset\.0/preset.${n}/g" tools/web_export_preset.cfg >> export_presets.cfg
	echo "Agregué el preset Web a export_presets.cfg"
fi
rm -rf build/web
mkdir -p build/web
"$GODOT" --headless --path . --export-release "Web" build/web/index.html
echo "Listo: build/web/ ($(du -sh build/web | cut -f1))"
