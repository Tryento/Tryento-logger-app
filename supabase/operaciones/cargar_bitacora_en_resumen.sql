-- Pega el archivo completo en Supabase → SQL Editor y ejecútalo.
-- Lee las 80 filas de historico.bitacora_operativa_2026_08_11, crea el soporte
-- de sincronización si falta y se puede volver a ejecutar después de un vaciado.
begin;

-- Mismo esquema que 0012_bitacora_historica.sql y 0013_bitacora_desglose.sql.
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

alter table app.bitacora_historica add column if not exists desglose_g integer[];
create index if not exists ix_bitacora_historica_updated on app.bitacora_historica (updated_at, id);
drop trigger if exists t_updated_at on app.bitacora_historica;
create trigger t_updated_at before update on app.bitacora_historica
  for each row execute function app.touch_updated_at();

alter table app.bitacora_historica enable row level security;
drop policy if exists app_leer on app.bitacora_historica;
create policy app_leer on app.bitacora_historica for select to anon, authenticated using (true);
revoke all on app.bitacora_historica from public, anon, authenticated;
grant select on app.bitacora_historica to anon, authenticated, service_role;

lock table app.jaula in share row exclusive mode;

with insectarios(nombre, letra) as (values ('ICA', 'A'), ('ICB', 'B'), ('ICC', 'C'))
insert into app.jaula (id, nombre, letra, generacion_inicial, fase_inicial, nota)
select gen_random_uuid(), i.nombre,
       libre.letra,
       0, 'limpia',
       'Alta desde la bitácora de 2026. F0 y «limpia» son valores de alta provisionales. Confirmar la generación y la fase actuales en Laboratorio.'
from insectarios i
cross join lateral (
  select c.letra
  from unnest(array[i.letra, i.nombre] || array(select i.letra || s from generate_series(1, 99) s))
       with ordinality as c(letra, prioridad)
  where not exists (select 1 from app.jaula j where j.letra = c.letra and j.deleted_at is null)
  order by c.prioridad
  limit 1
) libre
where not exists (
  select 1 from app.jaula j where upper(btrim(j.nombre)) = i.nombre and j.deleted_at is null
);

insert into app.bitacora_historica (id, fecha, modulo, categoria, peso_confirmado_g, desglose_g)
select md5('tryento.bitacora_operativa_2026_08_11/' || b.fila_origen)::uuid,
       b.fecha_registro, b.modulo_id, b.categoria_evento,
       case
         when b.categoria_evento = 'COSECHA_HUEVOS' and b.unidad_medida = 'g' and b.valor_numerico > 0
           then b.valor_numerico
         when b.fila_origen in (6, 10, 29, 36, 41, 45, 53, 55, 67, 68, 72, 74, 75)
           then b.valor_numerico
         when b.fila_origen = 76 then 1820 -- Producto terminado según la observación.
       end,
       case b.fila_origen
         when 29 then array[4944, 11165, 29260]
         when 53 then array[934, 1530, 482]
         when 67 then array[1856, 472, 3372]
         when 72 then array[5980, 1680]
         when 75 then array[9600, 6410]
       end
from historico.bitacora_operativa_2026_08_11 b
on conflict (id) do update set
  peso_confirmado_g = excluded.peso_confirmado_g,
  desglose_g = excluded.desglose_g
where (app.bitacora_historica.peso_confirmado_g, app.bitacora_historica.desglose_g)
      is distinct from (excluded.peso_confirmado_g, excluded.desglose_g);

commit;

notify pgrst, 'reload schema';

select nombre, letra, fase, generacion from app.jaula
where upper(btrim(nombre)) in ('ICA', 'ICB', 'ICC') and deleted_at is null
order by nombre;

select count(*) as filas_en_resumen,
       count(peso_confirmado_g) filter (where categoria = 'COSECHA_HUEVOS') as recolectas_con_peso,
       sum(peso_confirmado_g) filter (where categoria = 'COSECHA_HUEVOS') as gramos_recolectados
from app.bitacora_historica where deleted_at is null;
