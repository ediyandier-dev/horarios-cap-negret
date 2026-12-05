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

## Copia de seguridad

Los datos del panel se guardan en el navegador. En Turnos y reglas → **Copia de seguridad**: "Descargar copia" guarda un archivo con toda la plantilla, códigos y reglas; "Restaurar copia" lo recupera en cualquier ordenador. Hazla cada semana. Después de restaurar en otro navegador, vuelve a poner la clave de administración del servidor.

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

## Solicitudes de los trabajadores

Los trabajadores piden desde Mi horario un día libre, un cambio de horario (con motivo obligatorio) o vacaciones. Llegan a la pestaña **Solicitudes** de esta app, donde se aprueban o rechazan con una respuesta. Al aprobar, el día libre o las vacaciones se ponen solos en el cuadrante. Después hay que generar y subir `horarios.json`.

Las solicitudes se guardan en Supabase: las tablas no se pueden leer directamente, solo a través de funciones. Cada trabajador solo ve las suyas y solo quien tiene la clave de administración del servidor ve todas.

Los trabajadores pueden añadir un **justificante** (foto o PDF) al pedir algo o después. En el panel se abre con "Ver justificante" y se borra con "Borrar justificante" (dos clics). Pueden contener datos de salud: bórralos cuando ya no hagan falta.

WhatsApp solo se usa para enviar a cada trabajador su código (Plantilla → móvil → Enviar código).

## Conectar el servidor (una sola vez por ordenador)

1. Crea un proyecto gratis en supabase.com.
2. En **SQL Editor**, pega el contenido de `supabase.sql` y pulsa **Run**.
3. En **Project Settings → API**, copia la **Project URL** y la clave **anon public**.
4. En la app: Turnos y reglas → **Servidor**: pega los dos datos, inventa una clave de administración del servidor (mínimo 8 caracteres) y pulsa Conectar.
5. Pulsa **Publicar horarios** (arriba del panel): los trabajadores lo ven al momento en Mi horario.

Si olvidas la clave del servidor: en Supabase → SQL Editor ejecuta `delete from public.config where k = 'admin';` y vuelve a conectar con una clave nueva.

## Chat

Pendiente para una versión futura (se quitó para que nadie pueda escribir haciéndose pasar por otro). La tabla `mensajes` sigue en Supabase, sin acceso desde fuera.

## Archivos

- `index.html` — la app completa (HTML, CSS y JavaScript en un solo archivo).
- `logo.svg` — logo de Cap Negret en vectorial (nítido a cualquier tamaño).
- `manifest.webmanifest`, `icon-*.png`, `apple-touch-icon.png` y `favicon.png` — iconos para instalarla en el móvil.
- `supabase.sql` — tablas y funciones del servidor (solicitudes, horarios publicados y panel).
- `.nojekyll` — para que GitHub Pages sirva los archivos tal cual.
