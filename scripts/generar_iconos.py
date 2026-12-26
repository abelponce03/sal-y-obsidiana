#!/usr/bin/env python3
"""Escribe los iconos SVG originales del juego y el icono de la aplicación. Uso: python3 scripts/generar_iconos.py"""
from pathlib import Path

J = Path(__file__).resolve().parent.parent / "juego"
T = "#17313B"  # tinta
L = f'stroke="{T}" stroke-width="5" stroke-linejoin="round" stroke-linecap="round"'
B = "#FBF0D6"


def P(d, f, extra=L):
    return f'<path d="{d}" fill="{f}" {extra}/>'


def C(x, y, r, f, extra=L):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}" {extra}/>'


def R(x, y, w, h, f, rx=4, extra=L):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{f}" {extra}/>'


N = "none"
SIN = ""
ICONOS = {
    # Recursos
    "bambu": R(38, 14, 20, 24, "#C9C24E") + R(36, 40, 22, 26, "#B4B23F") + R(34, 68, 24, 26, "#C9C24E") + R(68, 34, 15, 26, "#A9B13C") + R(68, 62, 16, 30, "#C0BD49")
        + P("M58 26 Q80 4 104 14 Q86 34 58 26Z", "#4FA44E") + P("M36 52 Q14 36 6 54 Q20 68 36 52Z", "#69B95A") + P("M84 60 Q106 46 116 62 Q100 74 84 60Z", "#4FA44E"),
    "coral": P("M54 106 L54 74 Q30 72 28 44 L28 30 Q36 22 42 30 L42 46 Q44 56 54 58 L54 20 Q62 10 70 20 L70 50 Q82 48 82 34 L82 26 Q90 18 97 26 L97 38 Q96 64 70 70 L70 106Z", "#F2694E")
        + C(35, 28, 5, "#FFC3AE", SIN) + C(62, 18, 5, "#FFC3AE", SIN) + C(90, 25, 5, "#FFC3AE", SIN) + P("M36 106 L88 106", N),
    "cacao": P("M60 10 Q98 34 92 74 Q86 104 60 112 Q34 104 28 74 Q22 34 60 10Z", "#D9742B") + P("M60 14 L60 108 M44 28 Q34 64 48 102 M76 28 Q86 64 72 102", N, f'stroke="#9C4A17" stroke-width="5" stroke-linecap="round"')
        + P("M60 12 Q58 4 70 4", N),
    "sal": P("M14 100 Q30 58 60 26 Q90 58 106 100Z", "#FFFFFF") + P("M60 26 Q74 60 72 100 L106 100 Q90 58 60 26Z", "#E3DBE8", SIN) + P("M14 100 Q30 58 60 26 Q90 58 106 100Z", N)
        + R(34, 76, 12, 12, "#F6C7CB", 2, SIN) + R(54, 58, 10, 10, "#F6C7CB", 2, SIN) + R(76, 82, 10, 10, "#CDBFD6", 2, SIN),
    "obsidiana": P("M52 8 L78 40 L74 108 L36 108 L28 52Z", "#2B2340") + P("M52 8 L78 40 L56 54Z", "#7E5BB5") + P("M56 54 L78 40 L74 108Z", "#463670") + P("M78 66 L100 84 L94 108 L74 108Z", "#5A4390"),
    # Construcciones
    "sendero": "".join(R(14 + i * 19, 62 - [0, 7, 11, 7, 0][i] * -1, 16, 34, "#B98754", 3) for i in range(5)) + P("M12 62 L12 30 M108 62 L108 30", N, f'stroke="{T}" stroke-width="8" stroke-linecap="round"') + P("M12 36 Q60 72 108 36", N, 'stroke="#E8C98A" stroke-width="6" stroke-linecap="round"'),
    "aldea": P("M30 92 L30 108 M90 92 L90 108", N) + R(18, 82, 84, 12, "#B98754") + R(32, 50, 56, 34, B) + P("M16 56 L60 16 L104 56Z", "currentColor") + R(52, 60, 16, 24, "#6B482F", 2),
    "faro": P("M42 104 L48 44 L72 44 L78 104Z", B) + P("M45 78 L75 78 L73 60 L47 60Z", "currentColor") + R(48, 26, 24, 18, "#FFD66E", 2) + P("M42 28 L60 8 L78 28Z", "currentColor") + R(40, 42, 40, 8, "#6B482F", 2)
        + P("M84 34 L108 26 M84 42 L108 48 M36 34 L12 26 M36 42 L12 48", N, 'stroke="#F2B84B" stroke-width="6" stroke-linecap="round"') + P("M28 108 L92 108", N),
    "hallazgo": R(28, 14, 64, 92, "#2C7F8C", 8) + C(60, 60, 20, "#F2B84B") + P("M60 46 L64 56 L74 60 L64 64 L60 74 L56 64 L46 60 L56 56Z", B, SIN),
    "comercio": P("M14 42 L70 42 L70 26 L104 50 L70 74 L70 58 L14 58Z", "#F2B84B") + P("M106 84 L56 84 L56 70 L20 92 L56 114 L56 100 L106 100Z", "#58B9B4"),
    "dado": R(20, 20, 80, 80, B, 16) + C(42, 42, 8, T, SIN) + C(78, 78, 8, T, SIN) + C(60, 60, 8, "#D8402F", SIN) + C(78, 42, 8, T, SIN) + C(42, 78, 8, T, SIN),
    "fin": P("M30 20 L88 60 L30 100Z", B) + R(88, 22, 12, 76, B, 3),
    # Honores y marcadores
    "ruta": P("M20 96 Q52 96 50 70 Q48 44 76 46 Q100 48 98 22", N, 'stroke="#F2B84B" stroke-width="15" stroke-linecap="round" stroke-dasharray="16 20"') + C(20, 96, 9, "#F2694E") + C(98, 22, 9, "#58B9B4"),
    "mapa": P("M14 30 L44 18 L76 30 L106 18 L106 92 L76 104 L44 92 L14 104Z", B) + P("M44 18 L44 92 M76 30 L76 104", N, f'stroke="#C9AE7C" stroke-width="5"') + P("M26 76 L40 58 L58 70 L78 48", N, 'stroke="#58B9B4" stroke-width="6" stroke-linecap="round" stroke-dasharray="4 11"') + P("M82 40 L96 54 M96 40 L82 54", N, 'stroke="#D8402F" stroke-width="8" stroke-linecap="round"'),
    "punto": P("M60 12 L74 44 L108 48 L82 70 L90 104 L60 86 L30 104 L38 70 L12 48 L46 44Z", "#F2B84B"),
    "mano": R(20, 26, 44, 66, "#E8D4A8", 6) + R(40, 20, 44, 66, B, 6) + R(56, 30, 44, 66, "#FFFFFF", 6),
    "volcan": P("M10 104 L44 42 L76 42 L110 104Z", "#6B4B48") + P("M44 42 L76 42 L70 60 L64 50 L56 74 L50 54Z", "#F2694E") + P("M52 30 Q46 18 56 10 M68 30 Q64 20 72 12", N, 'stroke="#F2B84B" stroke-width="6" stroke-linecap="round"'),
    # Cartas
    "viento": P("M12 46 L72 46 Q90 46 90 32 Q90 18 76 20 M12 64 L94 64 Q110 64 108 80 Q104 94 90 88 M12 82 L56 82 Q70 82 68 96 Q62 106 52 100", N, 'stroke="#58B9B4" stroke-width="10" stroke-linecap="round"'),
    "marea": P("M6 86 Q20 30 64 28 Q100 28 102 58 Q84 46 74 60 Q70 86 114 86 L114 108 L6 108Z", "#2FA3AE") + P("M22 84 Q34 46 66 42", N, f'stroke="{B}" stroke-width="7" stroke-linecap="round"'),
    "sendas": P("M20 100 Q30 60 60 60 Q90 60 100 20", N, 'stroke="#B98754" stroke-width="16" stroke-linecap="round"') + P("M20 24 Q34 60 60 60 Q86 62 98 100", N, 'stroke="#4FA44E" stroke-width="16" stroke-linecap="round" stroke-dasharray="14 20"'),
    "tributo": P("M60 104 Q14 92 14 50 Q22 34 36 30 L42 22 L78 22 L84 30 Q98 34 106 50 Q106 92 60 104Z", "#F6C7CB") + P("M60 100 L60 26 M60 100 L34 36 M60 100 L86 36 M60 100 L18 56 M60 100 L102 56", N, 'stroke="#D98B95" stroke-width="5" stroke-linecap="round"') + C(60, 88, 9, "#FFFFFF"),
    "reliquia": P("M36 18 L84 18 L84 40 Q104 56 96 82 Q86 108 60 108 Q34 108 24 82 Q16 56 36 40Z", "#D9742B") + P("M22 66 L98 66 M26 84 L94 84", N, f'stroke="{B}" stroke-width="7"') + P("M36 18 L84 18", N),
    # Interfaz
    "menu": P("M24 34 L96 34 M24 60 L96 60 M24 86 L96 86", N, f'stroke="{B}" stroke-width="13" stroke-linecap="round"'),
    "centrar": P("M20 44 L20 20 L44 20 M76 20 L100 20 L100 44 M100 76 L100 100 L76 100 M44 100 L20 100 L20 76", N, f'stroke="{B}" stroke-width="11" stroke-linecap="round" stroke-linejoin="round"') + C(60, 60, 13, B, SIN),
    "si": P("M22 62 L48 88 L98 32", N, f'stroke="{B}" stroke-width="17" stroke-linecap="round" stroke-linejoin="round"'),
    "no": P("M30 30 L90 90 M90 30 L30 90", N, f'stroke="{B}" stroke-width="17" stroke-linecap="round"'),
    "ayuda": P("M38 42 Q40 20 62 20 Q86 22 84 44 Q82 58 62 64 L62 76", N, f'stroke="{B}" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"') + C(62, 99, 8, B, SIN),
}
JUGADOR = ["#E04B3A", "#2F6FD0", "#F2B728", "#8E50BE"]

(J / "iconos").mkdir(exist_ok=True)


def svg(cuerpo, lado=120):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 {lado} {lado}">{cuerpo}</svg>\n'


for n, c in ICONOS.items():
    (J / "iconos" / f"{n}.svg").write_text(svg(c.replace("currentColor", "#F2694E")))

LOGO = (
    '<defs><linearGradient id="c" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F9A24B"/><stop offset=".62" stop-color="#F2694E"/></linearGradient></defs>'
    '{fondo}<circle cx="216" cy="196" r="92" fill="#FFE3A3"/>'
    '<path d="M92 300 L178 156 L200 176 L222 160 L340 300Z" fill="#2B2340"/><path d="M178 156 L200 176 L222 160 L206 214 L194 196 L186 236Z" fill="#FF7A3C"/>'
    '<path d="M222 160 L340 300 L236 300Z" fill="#463670"/>'
    '<path d="M250 300 L292 214 Q300 204 308 214 L350 300Z" fill="#FFFFFF"/><path d="M302 208 Q306 210 308 214 L350 300 L312 300Z" fill="#E3DBE8"/>'
    '<path d="{mar1}" fill="#2FA3AE"/><path d="{mar2}" fill="#10323E"/>'
)


def ondas(y, a, fin=432):
    d = f"M0 {y}"
    for i in range(9):
        d += f" Q{i*48+12} {y-a} {i*48+24} {y} T{i*48+48} {y}"
    return d + f" L{fin} {fin} L0 {fin}Z"


def logo(fondo):
    return LOGO.replace("{fondo}", fondo).replace("{mar1}", ondas(292, 14)).replace("{mar2}", ondas(332, 12))


CIELO = '<rect width="432" height="432" fill="url(#c)"/>'
(J / "icono_origen.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432" viewBox="0 0 432 432">{logo(CIELO)}</svg>\n')
print(len(ICONOS), "iconos")
