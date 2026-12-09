-- Ejecuta primero supabase/esquema/0012_bitacora_historica.sql en esta base.
-- Lee la carga de 80 filas ya guardada por el SQL anterior, incluso si se
-- vaciaron las tablas operativas después. Se puede ejecutar varias veces.
begin;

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

insert into app.bitacora_historica (id, fecha, modulo, categoria, peso_confirmado_g)
select md5('tryento.bitacora_operativa_2026_08_11/' || b.fila_origen)::uuid,
       b.fecha_registro, b.modulo_id, b.categoria_evento,
       case
         when b.categoria_evento = 'COSECHA_HUEVOS' and b.unidad_medida = 'g' and b.valor_numerico > 0
           then b.valor_numerico
         when b.fila_origen in (6, 10, 29, 36, 41, 45, 53, 55, 67, 68, 72, 74, 75)
           then b.valor_numerico
         when b.fila_origen = 76 then 1820 -- Producto terminado según la observación.
       end
from historico.bitacora_operativa_2026_08_11 b
on conflict (id) do nothing;

commit;

select nombre, letra, fase, generacion from app.jaula
where upper(btrim(nombre)) in ('ICA', 'ICB', 'ICC') and deleted_at is null
order by nombre;

select count(*) as filas_en_resumen,
       count(peso_confirmado_g) filter (where categoria = 'COSECHA_HUEVOS') as recolectas_con_peso,
       sum(peso_confirmado_g) filter (where categoria = 'COSECHA_HUEVOS') as gramos_recolectados
from app.bitacora_historica where deleted_at is null;
