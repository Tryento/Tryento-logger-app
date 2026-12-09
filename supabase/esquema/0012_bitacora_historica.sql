begin;

-- Mediciones históricas de solo lectura para Resumen. Las notas originales
-- se conservan en historico y quedan fuera de la sincronización.
create table if not exists app.bitacora_historica (
  id uuid primary key,
  fecha date not null,
  modulo text not null,
  categoria text not null,
  peso_confirmado_g numeric(12,3) check (peso_confirmado_g >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index if not exists ix_bitacora_historica_updated on app.bitacora_historica (updated_at, id);
drop trigger if exists t_updated_at on app.bitacora_historica;
create trigger t_updated_at before update on app.bitacora_historica
  for each row execute function app.touch_updated_at();

alter table app.bitacora_historica enable row level security;
drop policy if exists app_leer on app.bitacora_historica;
create policy app_leer on app.bitacora_historica for select to anon, authenticated using (true);
revoke all on app.bitacora_historica from public, anon, authenticated;
grant select on app.bitacora_historica to anon, authenticated;
grant select on app.bitacora_historica to service_role;

commit;

notify pgrst, 'reload schema';
