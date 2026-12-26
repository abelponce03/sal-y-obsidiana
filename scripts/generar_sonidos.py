#!/usr/bin/env python3
"""Sintetiza todos los sonidos y la música del juego (composición propia). Uso: python3 scripts/generar_sonidos.py"""
import wave
from pathlib import Path

import numpy as np

F = 22050
SALIDA = Path(__file__).resolve().parent.parent / "juego" / "sonidos"
azar = np.random.default_rng(11)


def t(seg):
    return np.arange(int(seg * F)) / F


def env(n, ataque=0.004, caida=6.0):
    x = np.arange(n) / F
    return np.minimum(x / ataque, 1) * np.exp(-caida * x)


def suave(x, k):
    return np.convolve(x, np.ones(k) / k, mode="same")


def ruido(seg, k=1):
    r = suave(azar.standard_normal(int(seg * F)), k)
    return r / np.abs(r).max()


def marimba(f, seg=0.7, caida=7.0):
    x = t(seg)
    s = np.sin(2 * np.pi * f * x) + 0.28 * np.sin(2 * np.pi * 3.93 * f * x) * np.exp(-18 * x)
    return s * env(len(x), 0.003, caida)


def nota(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def poner(pista, s, seg, vol=1.0):
    i = int(seg * F)
    n = min(len(s), len(pista) - i)
    if n > 0:
        pista[i:i + n] += s[:n] * vol


def guardar(nombre, s, pico=0.8):
    s = s / max(np.abs(s).max(), 1e-9) * pico
    with wave.open(str(SALIDA / f"{nombre}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(F)
        w.writeframes((s * 32767).astype("<i2").tobytes())


def golpe(f, seg=0.18, caida=30):
    x = t(seg)
    return (np.sin(2 * np.pi * f * x * (1 - 0.25 * x)) + 0.35 * ruido(seg, 5)) * env(len(x), 0.001, caida)


def efectos():
    guardar("toque", marimba(nota(84), 0.12, 40), 0.35)
    guardar("error", np.concatenate([marimba(nota(55), 0.12, 20), marimba(nota(51), 0.25, 14)]), 0.45)

    p = np.zeros(int(1.0 * F))
    for s in [0.0, 0.07, 0.16, 0.24, 0.36, 0.50, 0.60, 0.78]:
        poner(p, golpe(azar.uniform(420, 760), 0.1, 45), s, 1 - s * 0.55)
    guardar("dados", p, 0.7)

    p = np.zeros(int(0.7 * F))
    poner(p, golpe(130, 0.3, 16), 0)
    poner(p, golpe(310, 0.15, 30), 0.13, 0.6)
    poner(p, marimba(nota(72)), 0.16, 0.35)
    guardar("construir", p)

    p = np.zeros(int(1.5 * F))
    for i, m in enumerate([60, 64, 67, 71, 74, 79]):
        poner(p, marimba(nota(m), 1.0, 4), i * 0.09, 0.8)
    guardar("faro", p, 0.7)

    p = np.zeros(int(0.8 * F))
    for i, m in enumerate([72, 76, 81]):
        poner(p, marimba(nota(m), 0.6), i * 0.06)
    guardar("recurso", p, 0.5)

    guardar("carta", ruido(0.22, 3) * np.sin(np.pi * t(0.22) / 0.22) ** 2, 0.4)

    p = np.zeros(int(0.8 * F))
    for i, m in enumerate([67, 74, 72, 79]):
        poner(p, marimba(nota(m), 0.5), i * 0.1)
    guardar("trato", p, 0.6)

    p = np.zeros(int(1.6 * F))
    for m, v in [(69, 1), (76, 0.7), (81, 0.4)]:
        poner(p, marimba(nota(m), 1.6, 2.6), 0, v)
    guardar("turno", p, 0.6)

    x = t(2.6)
    trueno = ruido(2.6, 60) * np.exp(-1.6 * x) * (1 + 0.6 * np.sin(2 * np.pi * 3.1 * x))
    trueno[: int(0.06 * F)] += 0.8 * ruido(0.06, 2)
    guardar("tormenta", trueno, 0.85)

    x = t(3.2)
    volcan = ruido(3.2, 90) * np.minimum(x / 0.5, 1) * np.exp(-0.9 * np.maximum(x - 0.7, 0))
    volcan += 0.5 * np.sin(2 * np.pi * (46 - 5 * x) * x) * np.exp(-0.9 * x)
    guardar("volcan", volcan, 0.9)

    p = np.zeros(int(3.6 * F))
    for s, acorde in [(0, [60, 64, 67]), (0.3, [62, 65, 69]), (0.6, [64, 67, 72]), (1.05, [65, 69, 74]), (1.5, [67, 72, 76, 84])]:
        for m in acorde:
            poner(p, marimba(nota(m), 2.0, 2.4), s)
    guardar("victoria", p, 0.8)


def mar():
    seg = 12
    x = t(seg)
    r = ruido(seg + 1, 14)
    n = len(x)
    c = np.linspace(0, 1, F)
    r[:F] = r[:F] * c + r[n:n + F] * (1 - c)  # el final enlaza con el principio
    ola = 0.35 + 0.65 * (0.5 - 0.5 * np.cos(2 * np.pi * x * 2 / seg)) ** 2
    guardar("mar", r[:n] * ola, 0.5)


def musica():
    """Marimba, bajo y semillas a 84 pulsos; 32 compases en re dórico que enlazan sin corte."""
    pulso = 60 / 84
    compases = 32
    dur = compases * 4 * pulso
    p = np.zeros(int((dur + 2) * F))
    acordes = [[50, 57, 62, 65], [55, 59, 62, 67], [48, 55, 64, 67], [50, 57, 60, 65],
               [46, 53, 62, 65], [48, 55, 60, 64], [53, 57, 60, 69], [57, 61, 64, 67]]
    escala = [62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79]
    patron = [0, 2, 1, 3, 2, 1, 3, 2]
    motivo = [(0, 4), (1, 5), (1.5, 7), (2.5, 5), (3, 4)]
    respuesta = [(0, 7), (0.5, 6), (1.5, 4), (2, 3), (3, 2)]
    for c in range(compases):
        ini = c * 4 * pulso
        a = acordes[c % 8]
        poner(p, marimba(nota(a[0] - 12), 1.8, 2.2), ini, 0.75)
        poner(p, marimba(nota(a[1] - 12), 1.2, 3.0), ini + 2.5 * pulso, 0.5)
        for i, k in enumerate(patron):
            poner(p, marimba(nota(a[k]), 0.8, 6), ini + i * pulso / 2 + azar.uniform(0, 0.008), 0.24 + 0.08 * (i % 4 == 0))
        if c >= 8 and c % 8 != 7:
            for s, g in (motivo if c % 2 == 0 else respuesta):
                g2 = min(len(escala) - 1, max(0, g + [0, 0, 1, 1, -1, -1, 2, 0][c % 8]))
                poner(p, marimba(nota(escala[g2] + 12), 1.0, 4.5), ini + s * pulso, 0.42 if c < 24 else 0.34)
        for i in range(8):
            poner(p, ruido(0.05, 1) * env(int(0.05 * F), 0.01, 60), ini + i * pulso / 2, 0.05 if i % 2 else 0.025)
    n = int(dur * F)
    p[:len(p) - n] += p[n:]
    guardar("musica", p[:n], 0.6)


SALIDA.mkdir(parents=True, exist_ok=True)
efectos()
mar()
musica()
print("Sonidos:", ", ".join(sorted(f.stem for f in SALIDA.glob("*.wav"))))
