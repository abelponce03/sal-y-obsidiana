# 0003. Lo que solo se vio en aparatos reales

Medido el 2026-12-26 en un TECNO KI7 (Mali-G52) y una Lenovo TB-X306X (PowerVR GE8320, gama baja).

- **Sin MSAA.** En el PowerVR, con MSAA la isla no llega a la pantalla, sin dar ningún error.
- **Calidad automática.** Las sombras cuestan unos 20 fotogramas por segundo en la tableta. `Isla.aplicar_calidad` baja un escalón si no se llega a 48 y lo recuerda. Con ello, unos 60 en ambos.
- **Buscar partidas va en su propio hilo.** Enviar a direcciones donde no hay nadie bloquea varios segundos; en el hilo principal impedía incluso conectarse.
- **Solo se busca en interfaces wifi o de cable.** El móvil que comparte su conexión también tiene una dirección privada en la red de datos.
- **Reconexión.** La zona wifi de un móvil puede perder una cuarta parte de los paquetes. El invitado insiste dos minutos sin salir de la partida y la IA juega por él.
