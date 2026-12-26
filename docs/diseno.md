# Diseño del MVP

Fecha: 2026-12-26

## Para qué

Un juego de mesa digital para jugar en familia, en casa: bonito, fluido y sin cuentas, anuncios, pagos ni internet. Es un **juego original** del género de colonizar una isla de hexágonos: el nombre, el mundo, las reglas escritas, el arte y el sonido son propios.

## Qué entra

- Partidas de 2 a 4 con cualquier mezcla de personas e IA (fácil, normal, difícil).
- Cada persona con su móvil en la misma wifi; también en solitario contra la IA.
- Tablero 3D con cámara libre, dados, piezas y efectos animados, y sonido.
- Reconexión: si alguien se cae, la IA juega por esa persona hasta que vuelva.

## Qué no entra

Servidor en internet, cuentas, compras, anuncios y tienda. Después del MVP: 5 y 6 jugadores, tableta como mesa central, pasar un solo dispositivo y expansiones.

## Lo que sería un fracaso aunque funcione

Tirones en un móvil modesto, no saber qué toca hacer, perder una partida por un corte de wifi, o que alguien vea las cartas de otro.

## Cómo

| Vía | A favor | En contra |
|---|---|---|
| **Godot 4 (elegida)** | 3D, animación, sonido y red integrados; exporta el APK sin Gradle | Herramienta nueva en el equipo |
| Flutter | Ya instalado | 3D aún experimental |
| Unity | Muy completo | Descarga enorme y licencia propietaria |

- **Núcleo puro** (`juego/nucleo`): reglas sin nodos ni pantalla. Recibe órdenes, las valida y devuelve sucesos. Es determinista con una semilla, así que se prueba y simula sin dispositivo.
- **Un solo camino:** personas, IA y red envían las mismas órdenes. La pantalla solo anima sucesos.
- **Manda el anfitrión:** quien crea la partida valida todo. A cada móvil le llega una *vista* sin las cartas ajenas ni el mazo.
- **Render de compatibilidad** (OpenGL ES 3) para que vaya fluido en gama baja.
- **Modelos** descritos en texto (`arte/modelos`) y generados con Sculta; sonidos sintetizados por script. Todo se regenera desde el repositorio.

## Expansiones

Las formas de isla, los costes y las cartas son datos del núcleo. Cada expansión será un conjunto de datos y sucesos nuevos que se activa al crear la partida.
