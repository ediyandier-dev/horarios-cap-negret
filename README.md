# Horarios Cap Negret

App web para hacer el cuadrante semanal de turnos de la lavandería Cap Negret (unas 50 personas).

## Qué hace

- Cuadrante semanal por departamento: chóferes, logística, oficina, encargadas de lavandería, lavanderos y mantenimiento.
- Chóferes: entradas a las 05:00 y 06:30, carné de camión o furgoneta y control de cuántos con carné de camión trabajan cada día.
- Descansos: días libres fijos por persona, fin de semana libre cada 4 semanas (chóferes y logística) y cada 6 semanas (lavanderos).
- Domingos: solo trabajan lavanderos y encargadas de lavandería.
- Avisos: menos de 12 h de descanso entre jornadas y turnos sin la gente mínima.
- Horas: total de la semana, media de 12 semanas y horas a compensar al año (objetivo: 40 h semanales).
- Cambios a mano por día: otro turno, libre, vacaciones o baja.
- Horario por persona, listo para copiar en WhatsApp.
- Exportar a CSV e imprimir en blanco y negro.

## Cómo usarla

Abre `index.html` en el navegador. No necesita instalación ni servidor.

Los datos se guardan en el navegador donde se usa (localStorage). Para compartirlos entre varios móviles hará falta conectar una base de datos (siguiente paso).

## Publicarla gratis con GitHub Pages

1. Sube estos archivos a un repositorio de GitHub.
2. En el repositorio: Settings → Pages → Branch: `main`, carpeta `/ (root)` → Save.
3. En 1-2 minutos estará en `https://TU-USUARIO.github.io/horarios-cap-negret/`.

En el móvil, abre esa dirección y usa "Añadir a pantalla de inicio" para tenerla como una app.

## Archivos

- `index.html` — la app completa (HTML, CSS y JavaScript en un solo archivo).
- `manifest.webmanifest` e `icon.svg` — para instalarla en el móvil.
- `.nojekyll` — para que GitHub Pages sirva los archivos tal cual.
