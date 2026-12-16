#!/usr/bin/env python3
"""Genera localization/en.po (español -> inglés).

El juego está escrito en español: el texto en español es la clave (msgid) y Godot
lo traduce solo en Labels y Buttons; el código usa tr() en los textos con formato.
Para agregar un texto: sumalo a EN y corré `python3 tools/make_po.py`.
"""
import os

EN = {
    # Duelo
    "¡YA!": "GO!",
    # Nombres de las arenas (scripts/visual/arena_theme.gd).
    "Caldera": "Caldera",
    "Laguna": "Lagoon",
    "Cantera": "Quarry",
    "Cumbre": "Summit",
    "¡La arena se achica!": "The arena is shrinking!",
    "Rival": "Rival",
    "Pausa": "Paused",
    "¿Abandonar el duelo?": "Leave the duel?",
    "Reanudar": "Resume",
    "Reiniciar": "Restart",
    "Volver al torneo": "Back to tournament",
    "Salir al menú": "Quit to menu",
    "En duelos en red no hay pausa. Si abandonás, cuenta como derrota y gana tu rival.":
        "Online duels can't be paused. If you leave, it counts as a loss and your rival wins.",
    "Seguir jugando": "Keep playing",
    "Abandonar": "Leave",
    # Torneo
    "Torneo": "Tournament",
    "%s · %d de %d rivales vencidos": "%s · %d of %d rivals beaten",
    "Vencido": "Beaten",
    "Nv %d": "Lv %d",
    "Bloqueado": "Locked",
    "Rival %d": "Rival %d",
    "%s · Nivel %d": "%s · Level %d",
    "Ganale a %s para desbloquearlo.": "Beat %s to unlock.",
    "Su kit": "Their kit",
    "Primera victoria: +%d XP extra": "First win: +%d bonus XP",
    "Ya lo venciste. Ganar sigue dando XP.": "Already beaten. Wins still give XP.",
    "Arena con pilares": "Arena with pillars",
    "PELEAR": "FIGHT",
    # Rivales
    "Chispa": "Spark",
    "Recién empieza, igual que vos. Dispara mucho y apunta poco.": "Just starting out, like you. Shoots a lot, aims a little.",
    "Gota": "Droplet",
    "Prefiere la distancia. Sus tiros doblan un poco hacia vos.": "Keeps their distance. Their shots curve a little toward you.",
    "Canto Rodado": "Pebble",
    "Pesado y directo: te busca para chocarte contra la pared.": "Heavy and direct: hunts you down to slam you into the wall.",
    "Brisa": "Breeze",
    "Rapidísima. Si te quedás quieto, te llena de tiros.": "Super fast. Stand still and you'll be covered in shots.",
    "Brasa": "Ember",
    "De cerca quema: abanico de chispas y explosiones.": "Burns up close: a fan of sparks and explosions.",
    "Marea Alta": "High Tide",
    "Se cubre con gotas que giran y te empuja con olas.": "Hides behind spinning drops and pushes you with waves.",
    "Peñasco": "Crag",
    "Pone rocas que paran tus tiros y te tira una enorme.": "Drops rocks that stop your shots, then throws a huge one.",
    "Remolino": "Whirlwind",
    "Sus tornados te persiguen y su soplo frena tus tiros.": "Their tornadoes chase you and their gust slows your shots.",
    "Volcán": "Volcano",
    "Cierra el paso con llamas y minas. Chocarlo quema.": "Blocks the way with flames and mines. Ramming them burns.",
    "Tormenta": "Storm",
    "La campeona. No regala nada.": "The champion. Gives nothing away.",
    # Segundo torneo y campos
    "Primer torneo": "First tournament",
    "Segundo torneo": "Second tournament",
    "Segundo torneo (bloqueado)": "Second tournament (locked)",
    "%s y %s": "%s and %s",
    "Campo: %s. %s": "Field: %s. %s",
    "¡Ganaste el torneo! Se abre el segundo torneo.": "You won the tournament! The second tournament is open.",
    "¡Ganaste el segundo torneo! Los rivales ahora suben con vos.": "You won the second tournament! Rivals now level up with you.",
    "Vapor": "Steam",
    "Agua que hierve: te moja de lejos y explota de cerca.": "Boiling water: soaks you from afar and explodes up close.",
    "Barro": "Mud",
    "Te encierra en el laberinto y te empuja contra las rocas.": "Traps you in the maze and shoves you into the rocks.",
    "Ceniza": "Ash",
    "En el pasillo sus tornados no te dejan escapar.": "In the corridor its tornadoes won't let you escape.",
    "Duna": "Dune",
    "Arena que gira: tornados que te siguen y un suelo que tiembla.": "Spinning sand: tornadoes that chase you and a shaking floor.",
    "Magma": "Magma",
    "Pelea entre ríos de lava. Tocarlo a él también quema.": "Fights between rivers of lava. Touching it burns too.",
    "Niebla": "Fog",
    "Se esconde detrás de los bloques que van y vienen.": "Hides behind blocks that come and go.",
    "Géiser": "Geyser",
    "Sale disparado entre los pilares que giran.": "Shoots out between the spinning pillars.",
    "Tifón": "Typhoon",
    "El campeón del segundo torneo. Chispas que giran y un centro que quema.": "Champion of the second tournament. Spinning sparks and a burning center.",
    "Abierto": "Open",
    "Sin obstáculos.": "No obstacles.",
    "Pilares": "Pillars",
    "Cuatro pilares.": "Four pillars.",
    "Pilar central": "Central pillar",
    "Un pilar grande en el medio y cuatro chicos.": "A big pillar in the middle and four small ones.",
    "Seis pilares": "Six pillars",
    "Seis pilares en hexágono.": "Six pillars in a hexagon.",
    "Estrecho": "Narrows",
    "Dos muros largos dejan un pasillo en el medio.": "Two long walls leave a corridor in the middle.",
    "Laberinto": "Maze",
    "Muros largos que cortan el paso y la línea de tiro.": "Long walls that block movement and line of fire.",
    "Pilares que queman al tocarlos.": "Pillars that burn when touched.",
    "Lava": "Lava",
    "Muros que queman y pilares.": "Burning walls and pillars.",
    "Carrusel": "Carousel",
    "Cuatro pilares que giran alrededor del centro.": "Four pillars spinning around the center.",
    "Vaivén": "Seesaw",
    "Dos pilares que suben y bajan, y uno quieto en el medio.": "Two pillars moving up and down, and a still one in the middle.",
    "Tormenta de fuego": "Firestorm",
    "Pilares que giran y un centro que quema.": "Spinning pillars and a burning center.",
    # Colección
    "Colección": "Collection",
    "Pelotitas": "Pelotitas",
    "Habilidades": "Skills",
    "Nivel %d · %s": "Level %d · %s",
    "Ataque": "Attack",
    "Defensa": "Defense",
    "Velocidad": "Speed",
    "Vida": "Health",
    "Masa": "Mass",
    "Victorias": "Wins",
    "Torneo: %d de %d": "Tournament: %d of %d",
    "En uso": "In use",
    "Usar esta": "Use this one",
    "Renombrar": "Rename",
    "Borrar": "Delete",
    "Lugar libre": "Free slot",
    "Cada pelotita nace con un elemento y stats al azar.": "Each pelotita is born with a random element and stats.",
    "+ Nueva pelotita": "+ New pelotita",
    "Cancelar": "Cancel",
    "Nueva pelotita": "New pelotita",
    "Nombre": "Name",
    "Crear": "Create",
    "Guardar": "Save",
    "¿Borrar a %s?": "Delete %s?",
    "Se pierden su nivel, sus habilidades y su avance en el torneo. No se puede deshacer. Para confirmar, escribí su nombre.":
        "Their level, skills and tournament progress will be lost. This can't be undone. To confirm, type their name.",
    "Borrar para siempre": "Delete forever",
    "Embestida (neutral): se sube con puntos de tu elemento.": "Ram (neutral): upgrade it with points of your element.",
    "Embestida (neutral): tiene su propio botón y se sube con puntos de tu elemento.": "Ram (neutral): it has its own button and you upgrade it with points of your element.",
    "Tiene su propio botón, entre el 2 y el 3.": "It has its own button, between 2 and 3.",
    "Tus botones": "Your buttons",
    "Puntos:": "Points:",
    "Botón 1": "Button 1",
    "Botón 2": "Button 2",
    "Botón 3": "Button 3",
    "Pasiva": "Passive",
    "Disparo (botón 1)": "Shot (button 1)",
    "Activable (botón 2 o 3)": "Active (button 2 or 3)",
    " · Nivel %d de %d": " · Level %d of %d",
    " · Aprendida": " · Learned",
    "Cada nivel: +20% de fuerza y 10% menos de recarga.": "Each level: +20% power and 10% shorter cooldown.",
    "Aprender": "Learn",
    "Subir a nivel %d": "Upgrade to level %d",
    " · 1 punto de %s": " · 1 %s point",
    "Usar en botón 1": "Use on button 1",
    "Poner en botón %d": "Put on button %d",
    "Quitar pasiva": "Remove passive",
    "Equipar pasiva": "Equip passive",
    "No existe": "Doesn't exist",
    "Al máximo": "Maxed out",
    "Necesita %s nivel %d": "Needs %s level %d",
    "Falta 1 punto de %s": "Needs 1 %s point",
    # Menú principal y ajustes
    "Duelos elementales de bolsillo": "Pocket-sized elemental duels",
    "JUGAR": "PLAY",
    "Duelo con amigos (WiFi)": "Duel a friend (WiFi)",
    "Ajustes": "Settings",
    "Salir": "Quit",
    "Cambiar": "Change",
    "%s · Nivel %d · %s": "%s · Level %d · %s",
    "Nivel máximo": "Max level",
    "¡Hola!": "Hi there!",
    "Tu nombre": "Your name",
    "¿Cómo te llamamos en la arena?": "What should we call you in the arena?",
    "¡Listo!": "Done!",
    "Efectos": "Sound effects",
    "Música": "Music",
    "Temblor de cámara": "Screen shake",
    "Vibración": "Vibration",
    "Idioma": "Language",
    "Listo": "Done",
    "Sí": "On",
    "No": "Off",
    # Red
    "Duelo con amigos": "Duel a friend",
    "Duelo con amigos (online)": "Duel a friend (online)",
    "Uno crea una sala y le pasa el código al otro. Hace falta internet en los dos.":
        "One of you creates a room and shares the code. Both need internet.",
    "Esta versión no trae el juego online. Probá la versión web.": "This version doesn't include online play. Try the web version.",
    "Crear sala": "Create room",
    "Unirme con un código": "Join with a code",
    "Volver": "Back",
    "‹ Volver": "‹ Back",
    "Sala nueva": "New room",
    "Creando la sala...": "Creating the room...",
    "Pasale este código a tu amigo:": "Share this code with your friend:",
    "Esperando a tu rival...": "Waiting for your rival...",
    "¡A pelear!": "Let's fight!",
    "Unirse": "Join",
    "Escribí el código que te pasó tu amigo:": "Type the code your friend shared:",
    "Faltan números": "Missing digits",
    "Buscando la sala %s...": "Looking for room %s...",
    "¡Tu rival llegó!": "Your rival is here!",
    "Tu rival se fue. Creá otra sala.": "Your rival left. Create a new room.",
    "Conectado. Esperá a que tu amigo empiece el duelo.": "Connected. Wait for your friend to start the duel.",
    "No se pudo conectar. Probá de nuevo.": "Couldn't connect. Try again.",
    "El código tiene %d números.": "The code has %d digits.",
    "Esta versión no trae el juego online.": "This version doesn't include online play.",
    "No se pudo llegar al servidor de salas.": "Couldn't reach the room server.",
    "No se pudo conectar con tu rival. Probá de nuevo.": "Couldn't connect to your rival. Try again.",
    "Tu amigo cerró la sala.": "Your friend closed the room.",
    "No existe una sala con ese código.": "There's no room with that code.",
    "Esa sala ya está completa.": "That room is already full.",
    "El servidor de salas está lleno. Probá en un rato.": "The room server is full. Try again later.",
    "El servidor de salas rechazó el pedido.": "The room server rejected the request.",
    # Resultados
    "¡EMPATE!": "DRAW!",
    "¡GANASTE!": "YOU WIN!",
    "PERDISTE": "YOU LOSE",
    "¡Ganaste el torneo! Los rivales ahora suben con vos.": "You won the tournament! Rivals now level up with you.",
    "Nivel %d": "Level %d",
    "Primera victoria contra %s: +%d XP extra": "First win against %s: +%d bonus XP",
    "Siguiente: %s": "Next: %s",
    "Reintentar": "Try again",
    "Revancha": "Rematch",
    "Menú": "Menu",
    "Se terminó el tiempo con la misma vida.": "Time ran out with equal health.",
    "Tu pelotita es la última en pie.": "Your pelotita is the last one standing.",
    "La próxima es tuya.": "You'll get the next one.",
    "+%d punto de %s": "+%d %s point",
    "¡Subiste a nivel %d!  %s": "Level up! Now level %d.  %s",
    "Nivel máximo de esta etapa.": "Max level for this stage.",
    # Elementos y habilidades
    "Fuego": "Fire",
    "Agua": "Water",
    "Tierra": "Earth",
    "Aire": "Air",
    "Disparo de Fuego": "Fire Shot",
    "Disparo de Agua": "Water Shot",
    "Disparo de Tierra": "Earth Shot",
    "Disparo de Viento": "Wind Shot",
    "Tiro recto que pega fuerte. Cada rango suma daño.": "Straight shot that hits hard. Each rank adds damage.",
    "Bola de Fuego": "Fireball",
    "Explota al tocar y quema en área.": "Explodes on contact and burns an area.",
    "Muro de Fuego": "Fire Wall",
    "Un muro de cinco llamas frente a vos que queman y frenan tiros.": "A wall of five flames in front of you that burn and block shots.",
    "Brasas": "Embers",
    "Abanico de cinco chispas de corto alcance.": "Short-range fan of five sparks.",
    "Ascuas": "Cinders",
    "+10% de ataque.": "+10% attack.",
    "Piel Ardiente": "Burning Skin",
    "Quien te choca se quema: 6 de daño.": "Whoever rams you gets burned: 6 damage.",
    "Mecha Corta": "Short Fuse",
    "Los botones 2 y 3 recargan 15% más rápido.": "Buttons 2 and 3 recharge 15% faster.",
    "Tiro que se curva hacia el rival. Cada rango lo curva más.": "Shot that curves toward the rival. Each rank curves it more.",
    "Ola": "Wave",
    "Atraviesa y empuja fuerte.": "Goes through and pushes hard.",
    "Torbellino": "Swirl",
    "Dos gotas giran a tu alrededor: pegan y te cubren.": "Two drops orbit you: they hit and protect you.",
    "Burbuja": "Bubble",
    "Burbuja lenta y pesada que persigue al rival.": "Slow, heavy bubble that chases the rival.",
    "Escudo de Agua": "Water Shield",
    "Recibís 12% menos daño.": "You take 12% less damage.",
    "Marea": "Tide",
    "Recuperás 1 de vida cada 4 segundos.": "Recover 1 health every 4 seconds.",
    "Espuma": "Foam",
    "Las paredes te hacen 40% menos daño.": "Walls deal 40% less damage to you.",
    "Tiro pesado que gana los choques. Cada rango suma masa.": "Heavy shot that wins collisions. Each rank adds mass.",
    "Temblor": "Quake",
    "Onda alrededor tuyo que golpea y aleja.": "Shockwave around you that hits and knocks back.",
    "Muro de Tierra": "Earth Wall",
    "Un muro de cinco rocas que paran los tiros enemigos.": "A wall of five rocks that stop enemy shots.",
    "Roca": "Boulder",
    "Roca lenta y enorme que arrastra al rival.": "Huge, slow boulder that drags the rival along.",
    "Armadura de Roca": "Rock Armor",
    "+20% de defensa y 5% menos velocidad.": "+20% defense and 5% less speed.",
    "Raíces": "Roots",
    "+30% de masa: te empujan menos.": "+30% mass: you get pushed less.",
    "Puño de Piedra": "Stone Fist",
    "La Embestida pega 60% más.": "Ram hits 60% harder.",
    "El tiro más rápido. Cada rango lo acelera.": "The fastest shot. Each rank speeds it up.",
    "Ráfaga": "Gust",
    "Abanico de tres tiros rápidos.": "Fan of three fast shots.",
    "Tornado": "Tornado",
    "Remolino que persigue al rival.": "Whirlwind that chases the rival.",
    "Vendaval": "Gale",
    "Soplo alrededor tuyo: frena los tiros cercanos, les saca fuerza y empuja.": "Blast around you: slows nearby shots, weakens them and pushes.",
    "Velocidad del Viento": "Wind Speed",
    "+12% de velocidad máxima.": "+12% top speed.",
    "Ojo del Viento": "Eye of the Wind",
    "Tus tiros vuelan 25% más rápido.": "Your shots fly 25% faster.",
    "Viento a Favor": "Tailwind",
    "La Embestida recarga 35% más rápido.": "Ram recharges 35% faster.",
    "Embestida": "Ram",
    "Rebote": "Bounce",
    "Corriente": "Current",
    "Charco": "Puddle",
    "Estallido": "Blast",
    "Suelta tres minas en zigzag hacia el rival que explotan al rato.": "Drops three mines zigzagging toward the rival that blow up after a moment.",
    "Tiro que rebota tres veces en paredes y obstáculos.": "A shot that bounces three times off walls and obstacles.",
    "Sale muy lenta y de golpe acelera a mucha velocidad.": "Starts very slow, then suddenly speeds up a lot.",
    "Remolino quieto delante tuyo: atrae a la pelotita rival y se traga sus tiros.": "A still whirlwind in front of you: it pulls the rival ball in and swallows its shots.",
    "Charco delante tuyo: el rival resbala encima y los golpes lo empujan más.": "A puddle in front of you: the rival slides on it and hits push it further.",
    "Salto de velocidad. Si chocás al rival en plena carga, le pegás.": "Burst of speed. Hit the rival mid-charge to damage them.",
    "Duelo por Vida": "Health Duel",
    "Combate 1 contra 1. Gana el primero en reducir la vida del rival a 0.": "1 vs 1 fight. First to bring the rival's health to 0 wins.",
}


# Textos sin palabras que traducir (números, XP, versión).
SAME = {"+0 XP", "%s %d", "v%s", "%d / %d XP", "%d"}


def esc(s: str) -> str:
    return s.replace("\\", "\\\\").replace('"', '\\"')


def check(root: str) -> int:
    """Lista textos visibles del código que no tienen traducción (tr("...") y datos)."""
    import glob, re
    missing = []
    lit = re.compile(r'(?:tr|translate)\("((?:[^"\\]|\\.)*)"\)')
    data = re.compile(r'"(?:name|desc|blurb)":\s*"((?:[^"\\]|\\.)*)"')
    ui = re.compile(r'(?:Ui\.label|Ui\.button|_toggle_row|_slider_row|_dialog|_open_dialog|Ui\.screen\(self,)\(?\s*"((?:[^"\\]|\\.)*)"')
    for path in glob.glob(os.path.join(root, "scenes", "**", "*.gd"), recursive=True) + glob.glob(os.path.join(root, "scripts", "**", "*.gd"), recursive=True):
        for line in open(path, encoding="utf-8"):
            for rx in (lit, data, ui):
                for m in rx.finditer(line):
                    t = m.group(1)
                    if t and re.search(r"[A-Za-zÁÉÍÓÚáéíóúñ]", t) and t not in EN and t not in SAME and t not in missing:
                        missing.append(t)
    for t in missing:
        print("SIN TRADUCIR:", t)
    print("%d textos sin traducir" % len(missing))
    return len(missing)


def main() -> None:
    import sys
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if "--check" in sys.argv:
        raise SystemExit(1 if check(root) else 0)
    out = os.path.join(root, "localization", "en.po")
    lines = [
        'msgid ""',
        'msgstr ""',
        '"Project-Id-Version: Pelotitas\\n"',
        '"Language: en\\n"',
        '"MIME-Version: 1.0\\n"',
        '"Content-Type: text/plain; charset=UTF-8\\n"',
        '"Content-Transfer-Encoding: 8bit\\n"',
        "",
    ]
    for k, v in EN.items():
        if "%" in k and k.count("%") != v.count("%"):
            raise SystemExit("Formato distinto en: " + k)
        lines += ['msgid "%s"' % esc(k), 'msgstr "%s"' % esc(v), ""]
    with open(out, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print("%d textos -> %s" % (len(EN), out))


if __name__ == "__main__":
    main()
