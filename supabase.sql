-- Horarios Cap Negret · base de datos (Supabase)
-- Pega todo esto en Supabase → SQL Editor y pulsa Run. Se puede ejecutar más de una vez.

------------------------------------------------------------
-- 1. CHAT (desactivado en esta versión)
------------------------------------------------------------
create table if not exists public.mensajes (
  id bigint generated always as identity primary key,
  creado timestamptz not null default now(),
  canal text not null check (char_length(canal) between 1 and 40),
  autor text not null check (char_length(autor) between 1 and 80),
  texto text not null check (char_length(texto) between 1 and 500)
);
create index if not exists mensajes_canal_creado on public.mensajes (canal, creado desc);
alter table public.mensajes enable row level security;
-- Chat desactivado en esta versión: la tabla existe pero nadie puede leer ni escribir desde fuera.
drop policy if exists "leer mensajes" on public.mensajes;
drop policy if exists "escribir mensajes" on public.mensajes;
do $$ begin
  alter publication supabase_realtime add table public.mensajes;
exception when others then null; end $$;

------------------------------------------------------------
-- 2. SOLICITUDES (día libre, cambio de horario, vacaciones)
--    Nadie puede leer ni tocar las tablas directamente:
--    solo a través de las funciones de abajo.
------------------------------------------------------------
create table if not exists public.config (k text primary key, v text not null);
alter table public.config enable row level security;

create table if not exists public.solicitudes (
  id bigint generated always as identity primary key,
  creado timestamptz not null default now(),
  token text not null check (char_length(token) = 64),
  nombre text not null check (char_length(nombre) between 1 and 80),
  tipo text not null check (tipo in ('libre','cambio','vac')),
  desde date not null,
  hasta date,
  horario text check (char_length(horario) <= 80),
  motivo text check (char_length(motivo) <= 400),
  estado text not null default 'pendiente' check (estado in ('pendiente','aprobada','rechazada')),
  respuesta text check (char_length(respuesta) <= 300),
  resuelto timestamptz
);
create index if not exists solicitudes_token on public.solicitudes (token, creado desc);
alter table public.solicitudes enable row level security;

create or replace function public.hcn_hash(p text) returns text
language sql immutable as $$ select encode(sha256(convert_to(p, 'UTF8')), 'hex') $$;

create or replace function public.hcn_es_admin(p_clave text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from config where k = 'admin' and v = hcn_hash(coalesce(p_clave, '')))
$$;

-- Trabajador: enviar una solicitud (máximo 10 al día por persona)
create or replace function public.crear_solicitud(p_token text, p_nombre text, p_tipo text,
  p_desde date, p_hasta date, p_horario text, p_motivo text) returns bigint
language plpgsql security definer set search_path = public as $$
declare nid bigint;
begin
  if (select count(*) from solicitudes where token = p_token and creado > now() - interval '1 day') >= 10 then
    raise exception 'Demasiadas solicitudes hoy';
  end if;
  if p_tipo = 'cambio' and coalesce(trim(p_motivo), '') = '' then
    raise exception 'El cambio de horario necesita motivo';
  end if;
  insert into solicitudes (token, nombre, tipo, desde, hasta, horario, motivo)
  values (p_token, p_nombre, p_tipo, p_desde, p_hasta, nullif(trim(p_horario), ''), nullif(trim(p_motivo), ''))
  returning id into nid;
  return nid;
end $$;

-- Trabajador: ver solo sus solicitudes
create or replace function public.mis_solicitudes(p_token text) returns setof public.solicitudes
language sql stable security definer set search_path = public as $$
  select * from solicitudes where token = p_token order by creado desc limit 50
$$;

-- Administrador: fijar la clave del servidor (solo funciona la primera vez)
create or replace function public.admin_inicializar(p_clave text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from config where k = 'admin') then
    return hcn_es_admin(p_clave);
  end if;
  if char_length(coalesce(p_clave, '')) < 8 then
    raise exception 'La clave debe tener al menos 8 caracteres';
  end if;
  insert into config (k, v) values ('admin', hcn_hash(p_clave));
  return true;
end $$;

-- Administrador: ver todas las solicitudes
create or replace function public.admin_solicitudes(p_clave text) returns setof public.solicitudes
language plpgsql stable security definer set search_path = public as $$
begin
  if not hcn_es_admin(p_clave) then raise exception 'No autorizado'; end if;
  return query select * from solicitudes
    order by (estado = 'pendiente') desc, creado desc limit 300;
end $$;

-- Administrador: aprobar o rechazar
create or replace function public.admin_resolver(p_clave text, p_id bigint, p_estado text, p_respuesta text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not hcn_es_admin(p_clave) then raise exception 'No autorizado'; end if;
  if p_estado not in ('aprobada', 'rechazada', 'pendiente') then raise exception 'Estado no válido'; end if;
  update solicitudes set estado = p_estado, respuesta = nullif(trim(p_respuesta), ''),
    resuelto = case when p_estado = 'pendiente' then null else now() end
  where id = p_id;
end $$;

revoke all on function public.hcn_es_admin(text) from public, anon, authenticated;
grant execute on function public.crear_solicitud(text, text, text, date, date, text, text) to anon;
grant execute on function public.mis_solicitudes(text) to anon;
grant execute on function public.admin_inicializar(text) to anon;
grant execute on function public.admin_solicitudes(text) to anon;
grant execute on function public.admin_resolver(text, bigint, text, text) to anon;

-- ¿Olvidaste la clave del servidor? Ejecuta esta línea sola y vuelve a conectar desde la app:
--   delete from public.config where k = 'admin';

------------------------------------------------------------
-- 3. HORARIOS PUBLICADOS (botón "Publicar horarios" del panel)
--    Se guarda el archivo cifrado; cada trabajador solo puede
--    abrir su parte con su código.
------------------------------------------------------------
create table if not exists public.publicado (
  id int primary key check (id = 1),
  datos jsonb not null,
  actualizado timestamptz not null default now()
);
alter table public.publicado enable row level security;

create or replace function public.admin_publicar(p_clave text, p_datos jsonb) returns timestamptz
language plpgsql security definer set search_path = public as $$
begin
  if not hcn_es_admin(p_clave) then raise exception 'No autorizado'; end if;
  insert into publicado (id, datos, actualizado) values (1, p_datos, now())
  on conflict (id) do update set datos = excluded.datos, actualizado = now();
  return now();
end $$;

create or replace function public.horarios_publicados() returns jsonb
language sql stable security definer set search_path = public as $$
  select datos from publicado where id = 1
$$;

grant execute on function public.admin_publicar(text, jsonb) to anon;
grant execute on function public.horarios_publicados() to anon;

------------------------------------------------------------
-- 4. AJUSTES DE SEGURIDAD
--    Las funciones solo las usa la app (rol anon). Cada una se
--    protege por dentro: las de administración exigen la clave
--    y las de los trabajadores solo devuelven lo suyo.
------------------------------------------------------------
alter function public.hcn_hash(text) set search_path = public, pg_temp;
do $$
declare f text;
begin
  foreach f in array array[
    'public.admin_inicializar(text)',
    'public.admin_publicar(text, jsonb)',
    'public.admin_resolver(text, bigint, text, text)',
    'public.admin_solicitudes(text)',
    'public.crear_solicitud(text, text, text, date, date, text, text)',
    'public.horarios_publicados()',
    'public.mis_solicitudes(text)'
  ] loop
    execute 'revoke execute on function ' || f || ' from public, authenticated';
    execute 'grant execute on function ' || f || ' to anon';
  end loop;
end $$;
------------------------------------------------------------
-- 5. DATOS DEL PANEL EN EL SERVIDOR
--    Plantilla, cuadrante, vacaciones y reglas. Solo se leen
--    y guardan con la clave de administración.
------------------------------------------------------------
create table if not exists public.panel (
  id int primary key check (id = 1),
  datos jsonb not null,
  version bigint not null default 1,
  actualizado timestamptz not null default now()
);
alter table public.panel enable row level security;

create or replace function public.admin_leer_panel(p_clave text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not hcn_es_admin(p_clave) then raise exception 'No autorizado'; end if;
  return (select jsonb_build_object('datos', datos, 'version', version, 'actualizado', actualizado) from panel where id = 1);
end $$;

-- Guarda solo si nadie ha guardado otra versión entretanto (p_version = la que tenía este ordenador)
create or replace function public.admin_guardar_panel(p_clave text, p_datos jsonb, p_version bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v bigint; t timestamptz;
begin
  if not hcn_es_admin(p_clave) then raise exception 'No autorizado'; end if;
  select version, actualizado into v, t from panel where id = 1 for update;
  if not found then
    insert into panel (id, datos, version) values (1, p_datos, 1) returning version, actualizado into v, t;
    return jsonb_build_object('ok', true, 'version', v, 'actualizado', t);
  end if;
  if p_version is distinct from v then
    return jsonb_build_object('ok', false, 'version', v, 'actualizado', t);
  end if;
  update panel set datos = p_datos, version = version + 1, actualizado = now() where id = 1
    returning version, actualizado into v, t;
  return jsonb_build_object('ok', true, 'version', v, 'actualizado', t);
end $$;

revoke execute on function public.admin_leer_panel(text) from public, authenticated;
revoke execute on function public.admin_guardar_panel(text, jsonb, bigint) from public, authenticated;
grant execute on function public.admin_leer_panel(text) to anon;
grant execute on function public.admin_guardar_panel(text, jsonb, bigint) to anon;
------------------------------------------------------------
-- 6. JUSTIFICANTES DE LAS SOLICITUDES (foto o PDF)
--    El trabajador solo puede adjuntar a sus propias solicitudes.
--    Solo el panel (con la clave de administración) puede verlos y borrarlos.
--    Pueden contener datos de salud: se borran a mano desde el panel.
------------------------------------------------------------
create table if not exists public.justificantes (
  solicitud_id bigint primary key references public.solicitudes(id) on delete cascade,
  nombre text not null check (char_length(nombre) between 1 and 120),
  tipo text not null check (tipo in ('image/jpeg','image/png','image/webp','application/pdf')),
  datos text not null check (char_length(datos) <= 4500000),
  subido timestamptz not null default now()
);
alter table public.justificantes enable row level security;

create or replace function public.adjuntar_justificante(p_token text, p_solicitud bigint, p_nombre text, p_tipo text, p_datos text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from solicitudes where id = p_solicitud and token = p_token) then
    raise exception 'No autorizado';
  end if;
  insert into justificantes (solicitud_id, nombre, tipo, datos) values (p_solicitud, p_nombre, p_tipo, p_datos)
  on conflict (solicitud_id) do update set nombre = excluded.nombre, tipo = excluded.tipo, datos = excluded.datos, subido = now();
  return true;
end $$;

create or replace function public.mis_justificantes(p_token text) returns setof bigint
language sql stable security definer set search_path = public as $$
  select j.solicitud_id from justificantes j join solicitudes s on s.id = j.solicitud_id where s.token = p_token
$$;

create or replace function public.admin_justificantes(p_clave text) returns table (solicitud_id bigint, nombre text, tipo text, subido timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if not hcn_es_admin(p_clave) then raise exception 'No autorizado'; end if;
  return query select j.solicitud_id, j.nombre, j.tipo, j.subido from justificantes j;
end $$;

create or replace function public.admin_ver_justificante(p_clave text, p_solicitud bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not hcn_es_admin(p_clave) then raise exception 'No autorizado'; end if;
  return (select jsonb_build_object('nombre', nombre, 'tipo', tipo, 'datos', datos) from justificantes where solicitud_id = p_solicitud);
end $$;

create or replace function public.admin_borrar_justificante(p_clave text, p_solicitud bigint) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if not hcn_es_admin(p_clave) then raise exception 'No autorizado'; end if;
  delete from justificantes where solicitud_id = p_solicitud;
  return found;
end $$;

do $$
declare f text;
begin
  foreach f in array array[
    'public.adjuntar_justificante(text, bigint, text, text, text)',
    'public.mis_justificantes(text)',
    'public.admin_justificantes(text)',
    'public.admin_ver_justificante(text, bigint)',
    'public.admin_borrar_justificante(text, bigint)'
  ] loop
    execute 'revoke execute on function ' || f || ' from public, authenticated';
    execute 'grant execute on function ' || f || ' to anon';
  end loop;
end $$;


-- 6) Avisos al móvil (Web Push). Se guardan por token cifrado del trabajador, sin nombres.
create table if not exists public.avisos (
  endpoint text primary key,
  token text not null,
  sub jsonb not null,
  creado timestamptz not null default now()
);
create index if not exists avisos_token on public.avisos(token);
alter table public.avisos enable row level security;

create or replace function public.guardar_aviso(p_token text, p_sub jsonb) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if p_token !~ '^[0-9a-f]{64}$' or coalesce(p_sub->>'endpoint','') !~ '^https://' or length(p_sub::text) > 4000 then return false; end if;
  insert into avisos(endpoint, token, sub) values (p_sub->>'endpoint', p_token, p_sub)
    on conflict (endpoint) do update set token = excluded.token, sub = excluded.sub, creado = now();
  delete from avisos where token = p_token and endpoint not in
    (select endpoint from avisos where token = p_token order by creado desc limit 5);
  return true;
end $$;

create or replace function public.borrar_aviso(p_token text, p_endpoint text) returns boolean
language sql security definer set search_path = public as $$
  with d as (delete from avisos where token = p_token and endpoint = p_endpoint returning 1) select exists(select 1 from d);
$$;

create or replace function public.admin_avisos_destinos(p_clave text, p_tokens text[]) returns setof jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not hcn_es_admin(p_clave) then raise exception 'clave incorrecta'; end if;
  return query select jsonb_build_object('endpoint', endpoint, 'sub', sub) from avisos where token = any(p_tokens);
end $$;

create or replace function public.admin_borrar_avisos(p_clave text, p_endpoints text[]) returns integer
language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  if not hcn_es_admin(p_clave) then raise exception 'clave incorrecta'; end if;
  delete from avisos where endpoint = any(p_endpoints); get diagnostics n = row_count; return n;
end $$;

do $$ declare f text; begin
  foreach f in array array['public.guardar_aviso(text, jsonb)','public.borrar_aviso(text, text)',
    'public.admin_avisos_destinos(text, text[])','public.admin_borrar_avisos(text, text[])'] loop
    execute 'revoke all on function ' || f || ' from public';
    execute 'revoke all on function ' || f || ' from authenticated';
    execute 'grant execute on function ' || f || ' to anon';
  end loop;
end $$;

-- Clave privada de envío: guardada en config (sin acceso público); solo se lee con la clave de administrador
create or replace function public.admin_vapid(p_clave text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not hcn_es_admin(p_clave) then raise exception 'clave incorrecta'; end if;
  return jsonb_build_object('pub', (select v from config where k = 'vapid_pub'), 'priv', (select v from config where k = 'vapid_priv'));
end $$;
revoke all on function public.admin_vapid(text) from public;
revoke all on function public.admin_vapid(text) from authenticated;
grant execute on function public.admin_vapid(text) to anon;
-- Las claves de envío (vapid_pub / vapid_priv) se guardan en la tabla config. La función de envío está en supabase/functions/avisar.

-- 7) Avisos al administrador (aplicado como migración avisos_admin_solicitudes)
alter table public.solicitudes add column if not exists avisado boolean not null default true;
alter table public.solicitudes alter column avisado set default false;

create or replace function public.admin_guardar_aviso(p_clave text, p_sub jsonb) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if not hcn_es_admin(p_clave) then raise exception 'clave incorrecta'; end if;
  if coalesce(p_sub->>'endpoint','') !~ '^https://' or length(p_sub::text) > 4000 then return false; end if;
  insert into avisos(endpoint, token, sub) values (p_sub->>'endpoint', 'admin', p_sub)
    on conflict (endpoint) do update set token = 'admin', sub = excluded.sub, creado = now();
  delete from avisos where token = 'admin' and endpoint not in
    (select endpoint from avisos where token = 'admin' order by creado desc limit 10);
  return true;
end $$;

create or replace function public.admin_borrar_aviso(p_clave text, p_endpoint text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if not hcn_es_admin(p_clave) then raise exception 'clave incorrecta'; end if;
  delete from avisos where token = 'admin' and endpoint = p_endpoint; return found;
end $$;

-- Solo la usa la función de envío del servidor (clave interna de Supabase), nunca el navegador.
-- Marca como avisadas las solicitudes recientes de ese trabajador y devuelve a quién avisar.
create or replace function public.sistema_aviso_nueva(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s jsonb;
begin
  with m as (update solicitudes set avisado = true
             where token = p_token and avisado = false and estado = 'pendiente' and creado > now() - interval '15 minutes'
             returning nombre, tipo)
  select coalesce(jsonb_agg(jsonb_build_object('nombre', nombre, 'tipo', tipo)), '[]') into s from m;
  if jsonb_array_length(s) = 0 then return jsonb_build_object('sols', s, 'subs', '[]'::jsonb); end if;
  return jsonb_build_object('sols', s,
    'subs', (select coalesce(jsonb_agg(jsonb_build_object('endpoint', endpoint, 'sub', sub)), '[]') from avisos where token = 'admin'),
    'vapid', jsonb_build_object('pub', (select v from config where k = 'vapid_pub'), 'priv', (select v from config where k = 'vapid_priv')));
end $$;

create or replace function public.sistema_borrar_avisos(p_endpoints text[]) returns integer
language plpgsql security definer set search_path = public as $$
declare n integer;
begin delete from avisos where endpoint = any(p_endpoints); get diagnostics n = row_count; return n; end $$;

do $$ declare f text; begin
  foreach f in array array['public.admin_guardar_aviso(text, jsonb)','public.admin_borrar_aviso(text, text)'] loop
    execute 'revoke all on function ' || f || ' from public';
    execute 'revoke all on function ' || f || ' from authenticated';
    execute 'grant execute on function ' || f || ' to anon';
  end loop;
  foreach f in array array['public.sistema_aviso_nueva(text)','public.sistema_borrar_avisos(text[])'] loop
    execute 'revoke all on function ' || f || ' from public';
    execute 'revoke all on function ' || f || ' from anon';
    execute 'revoke all on function ' || f || ' from authenticated';
    if exists (select 1 from pg_roles where rolname = 'service_role') then execute 'grant execute on function ' || f || ' to service_role'; end if;
  end loop;
end $$;
