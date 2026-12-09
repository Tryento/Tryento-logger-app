-- Pesos parciales observados de un soplado agrupado. Permiten reconocer
-- separaciones ya registradas en la app sin contar esos gramos dos veces.
alter table app.bitacora_historica add column if not exists desglose_g integer[];

notify pgrst, 'reload schema';
