# Horarios Cap Negret

App web para hacer el cuadrante semanal de turnos de la lavandería Cap Negret (unas 50 personas).

## Qué hace

- Cuadrante semanal por departamento: chóferes, logística, oficina, encargadas de lavandería, lavanderos y mantenimiento.
- Chóferes: entradas a las 05:00 y 06:30, carné de camión o furgoneta y control de cuántos con carné de camión trabajan cada día.
- Descansos: días libres fijos por persona, fin de semana libre cada 4 semanas (chóferes y logística) y cada 6 semanas (lavanderos).
- Domingos: solo trabajan lavanderos y encargadas de lavandería.
- Suplentes automáticos: cuando un puesto se queda sin nadie (libra una encargada, mantenimiento o logística), la app pone a un suplente marcado en "Puede cubrir", respetando 12 h de descanso y el mínimo de su propio puesto.
- Avisos: menos de 12 h de descanso entre jornadas y turnos sin la gente mínima.
- Horas: total de la semana, media de 12 semanas y horas a compensar al año (objetivo: 40 h semanales).
- Cambios a mano por día: otro turno, libre, vacaciones o baja.
- Horario por persona, listo para copiar en WhatsApp.
- App de trabajadores aparte (mi-horario-cap-negret): cada persona tiene un código y solo ve su horario. Desde Plantilla se genera `horarios.json` cifrado y la lista de códigos.
- Exportar a CSV e imprimir en blanco y negro.
- Chat con canales (General, Cambios de turno, Chóferes, Lavandería, Logística y oficina), en tiempo real con Supabase.

## Contraseña de administrador

- La primera vez la app pide crear una contraseña y muestra un **código de recuperación**. Guárdalo.
- Si olvidas la contraseña: "He olvidado la contraseña" → código de recuperación → contraseña nueva.
- En Turnos y reglas puedes cambiar la contraseña y generar un código de recuperación nuevo.
- Los códigos de los trabajadores están en Plantilla, debajo de cada nombre, con el botón "Nuevo código" para regenerarlos.

## Cómo usarla

Abre `index.html` en el navegador. No necesita instalación ni servidor.

Los datos se guardan en el navegador donde se usa (localStorage). Para compartirlos entre varios móviles hará falta conectar una base de datos (siguiente paso).

## Publicarla gratis con GitHub Pages

1. Sube estos archivos a un repositorio de GitHub.
2. En el repositorio: Settings → Pages → Branch: `main`, carpeta `/ (root)` → Save.
3. En 1-2 minutos estará en `https://TU-USUARIO.github.io/horarios-cap-negret/`.

En el móvil, abre esa dirección y usa "Añadir a pantalla de inicio" para tenerla como una app.

## Conectar el chat (una sola vez)

1. Crea un proyecto gratis en supabase.com.
2. En **SQL Editor**, pega el contenido de `supabase.sql` y pulsa **Run**.
3. En **Project Settings → API**, copia la **Project URL** y la clave **anon public**.
4. Pégalas en la pestaña **Chat** de la app, o ponlas en `CHAT_CFG` dentro de `index.html` para que todos los móviles se conecten sin configurar nada.

Nota: en esta versión cualquiera con el enlace puede leer y escribir en el chat, y cada persona elige su nombre de la lista. Para algo más cerrado hará falta añadir inicio de sesión.

## Archivos

- `index.html` — la app completa (HTML, CSS y JavaScript en un solo archivo).
- `logo.svg` — logo de Cap Negret en vectorial (nítido a cualquier tamaño).
- `manifest.webmanifest`, `icon-*.png`, `apple-touch-icon.png` y `favicon.png` — iconos para instalarla en el móvil.
- `supabase.sql` — tabla y permisos del chat para Supabase.
- `.nojekyll` — para que GitHub Pages sirva los archivos tal cual.
