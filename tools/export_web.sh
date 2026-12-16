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

# Actualización: el service worker de Godot sirve el juego desde la caché y una versión
# nueva queda esperando hasta cerrar todas las ventanas. Este script, al abrir la página,
# activa enseguida una versión nueva que ya esté descargada y recarga (solo en los primeros
# segundos, para no cortar una partida); si llega más tarde, se activa al abrir de nuevo.
python3 - build/web/index.html <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
snippet = """<script>
(function () {
	if (!('serviceWorker' in navigator)) return;
	var t0 = Date.now();
	navigator.serviceWorker.getRegistration().then(function (reg) {
		if (!reg) return;
		var apply = function (w) {
			if (w && navigator.serviceWorker.controller && Date.now() - t0 < 10000) w.postMessage('update');
		};
		if (reg.waiting) { apply(reg.waiting); return; }
		reg.addEventListener('updatefound', function () {
			var w = reg.installing;
			if (!w) return;
			w.addEventListener('statechange', function () { if (w.state === 'installed') apply(w); });
		});
		reg.update();
	}).catch(function () {});
})();
</script>
"""
if "reg.waiting" not in s:
	s = s.replace("</head>", snippet + "</head>", 1)
	open(p, "w", encoding="utf-8").write(s)
	print("Agregué el aviso de actualización a index.html")
PY
