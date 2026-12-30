-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 5: Transacciones, concurrencia y pruebas
-- Archivo: 02_functions.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de esta unidad.

-- Propósito:
-- Crear las reglas reutilizables de las cuotas, que usan los triggers y los
-- procedimientos:
--      - f_kg_capturados       lo que ya se ha capturado
--      - f_cuota_disponible    lo que todavía se puede capturar
-- Se declaran stable porque solo leen datos.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Kg capturados de una especie en un período
-- Con cuenca nula suma las capturas de todo el país.
-- -----------------------------------------------------------------------------

create or replace function f_kg_capturados(
    p_especie_id    integer,
    p_cuenca_id     integer,
    p_fecha_inicio  date,
    p_fecha_fin     date
)
returns numeric
language sql
stable
as $$
    select coalesce(sum(c.cantidad_kg), 0)
    from capturas c
        join faenas     f on f.id = c.faena_id
        join municipios m on m.id = f.municipio_id
    where c.especie_id = p_especie_id
      and (p_cuenca_id is null or m.cuenca_id = p_cuenca_id)
      and cast(c.fecha_hora as date) between p_fecha_inicio and p_fecha_fin;
$$;


-- -----------------------------------------------------------------------------
-- 2. Saldo disponible para una captura
-- A una captura le aplican la cuota nacional y la de su cuenca. El saldo
-- disponible es el menor de los dos. Retorna NULL cuando no hay cuota.
-- -----------------------------------------------------------------------------

create or replace function f_cuota_disponible(
    p_especie_id    integer,
    p_cuenca_id     integer,
    p_fecha         date
)
returns numeric
language sql
stable
as $$
    select min(kg_restante)
    from cuotas_especies
    where especie_id = p_especie_id
      and (cuenca_id is null or cuenca_id = p_cuenca_id)
      and p_fecha between periodo_inicio and periodo_fin;
$$;


comment on function f_kg_capturados(integer, integer, date, date) is 'Kg capturados de una especie en un período, en una cuenca o en todo el país.';
comment on function f_cuota_disponible(integer, integer, date) is 'Menor saldo entre las cuotas que aplican. NULL si no hay cuota.';


-- -----------------------------------------------------------------------------
-- Ejemplos de uso
-- -----------------------------------------------------------------------------

-- Bocachico capturado en agosto de 2026
-- Resultado esperado: país 100, Caribe 40, Magdalena 60
select
    f_kg_capturados(e.id, null, date '2026-08-01', date '2026-08-31') as pais,
    f_kg_capturados(e.id, ca.id, date '2026-08-01', date '2026-08-31') as caribe,
    f_kg_capturados(e.id, ma.id, date '2026-08-01', date '2026-08-31') as magdalena
from especies e
    cross join cuencas ca
    cross join cuencas ma
where e.nombre_comun = 'Bocachico'
  and ca.nombre = 'Caribe'
  and ma.nombre = 'Magdalena';

-- Saldo de bocachico en el Caribe. Resultado esperado: NULL, porque todavía no
-- hay cuotas registradas.
select f_cuota_disponible(e.id, c.id, date '2026-08-03') as disponible
from especies e
    cross join cuencas c
where e.nombre_comun = 'Bocachico'
  and c.nombre = 'Caribe';
