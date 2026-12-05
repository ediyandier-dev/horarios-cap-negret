-- Chat de Horarios Cap Negret
-- Pega esto en Supabase → SQL Editor y pulsa Run (solo una vez).

create table if not exists public.mensajes (
  id bigint generated always as identity primary key,
  creado timestamptz not null default now(),
  canal text not null check (char_length(canal) between 1 and 40),
  autor text not null check (char_length(autor) between 1 and 80),
  texto text not null check (char_length(texto) between 1 and 500)
);

create index if not exists mensajes_canal_creado on public.mensajes (canal, creado desc);

alter table public.mensajes enable row level security;

drop policy if exists "leer mensajes" on public.mensajes;
create policy "leer mensajes" on public.mensajes for select to anon using (true);

drop policy if exists "escribir mensajes" on public.mensajes;
create policy "escribir mensajes" on public.mensajes for insert to anon
  with check (canal in ('general','cambios','choferes','lavanderia','logistica'));

-- Mensajes en tiempo real
alter publication supabase_realtime add table public.mensajes;
