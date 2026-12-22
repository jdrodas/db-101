-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 4: Lógica almacenada
-- Archivo: 02_functions.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de esta unidad.

-- Propósito:
-- Crear las funciones que expresan las reglas del negocio y que reutilizan los
-- triggers (03) y los procedimientos (04).
--      - Una función escalar retorna un único valor.
--      - Una función de tabla retorna filas y se usa en la cláusula FROM.
--
-- stable indica que la función solo lee datos y no los modifica.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Funciones escalares
-- -----------------------------------------------------------------------------

-- 1.1. Cuenca donde ocurre una faena. Retorna NULL si la faena no existe.
create or replace function f_cuenca_de_faena(p_faena_id integer)
returns integer
language sql
stable
as $$
    select m.cuenca_id
    from faenas f
        join municipios m on m.id = f.municipio_id
    where f.id = p_faena_id;
$$;


-- 1.2. Especie por cuenca: ¿la especie está registrada en la cuenca?
create or replace function f_especie_en_cuenca(p_especie_id integer, p_cuenca_id integer)
returns boolean
language sql
stable
as $$
    select exists (
        select 1
        from especies_cuencas
        where especie_id = p_especie_id
          and cuenca_id = p_cuenca_id
    );
$$;


-- 1.3. Veda vigente: ¿la especie está en veda en esa cuenca y en esa fecha?
-- Aplican las vedas de la cuenca y las nacionales (cuenca_id nulo).
create or replace function f_esta_en_veda(p_especie_id integer, p_cuenca_id integer, p_fecha date)
returns boolean
language sql
stable
as $$
    select exists (
        select 1
        from vedas
        where especie_id = p_especie_id
          and (cuenca_id is null or cuenca_id = p_cuenca_id)
          and p_fecha between fecha_inicio and fecha_fin
    );
$$;


-- 1.4. Faena cerrada: ¿la faena está cerrada? Retorna NULL si la faena no existe.
create or replace function f_faena_cerrada(p_faena_id integer)
returns boolean
language sql
stable
as $$
    select fecha_retorno is not null
    from faenas
    where id = p_faena_id;
$$;


-- 1.5. Capacidad de personas: cuántas que todavía caben en la embarcación de una faena.
-- Un valor negativo indica que la capacidad se superó.
create or replace function f_calcula_cupos_disponibles(p_faena_id integer)
returns integer
language plpgsql
stable
as $$
declare
    v_capacidad integer;
    v_ocupados  integer;
begin
    select te.capacidad_personas
    into v_capacidad
    from faenas f
        join embarcaciones     e  on e.id = f.embarcacion_id
        join tipos_embarcacion te on te.id = e.tipo_embarcacion_id
    where f.id = p_faena_id;

    if not found then
        raise exception 'La faena % no existe.', p_faena_id;
    end if;

    select count(*)
    into v_ocupados
    from faenas_pescadores
    where faena_id = p_faena_id;

    return v_capacidad - v_ocupados;
end;
$$;


-- 1.6. Capacidad de carga: kg que todavía puede cargar la embarcación de una faena.
-- Un valor negativo indica que la capacidad se superó.
create or replace function f_calcula_capacidad_disponible(p_faena_id integer)
returns numeric
language plpgsql
stable
as $$
declare
    v_capacidad numeric(8,2);
    v_cargado   numeric;
begin
    select te.capacidad_carga_kg
    into v_capacidad
    from faenas f
        join embarcaciones     e  on e.id = f.embarcacion_id
        join tipos_embarcacion te on te.id = e.tipo_embarcacion_id
    where f.id = p_faena_id;

    if not found then
        raise exception 'La faena % no existe.', p_faena_id;
    end if;

    select coalesce(sum(cantidad_kg), 0)
    into v_cargado
    from capturas
    where faena_id = p_faena_id;

    return v_capacidad - v_cargado;
end;
$$;


-- 1.7. Pescador ocupado: ¿el pescador está en otra faena que se solapa con el período?
-- Dos períodos se solapan cuando cada uno empieza antes de que termine el otro.
-- Una faena abierta (fecha_retorno nula) se trata como si no terminara.
-- p_faena_excluida evita comparar una faena consigo misma; es NULL para una
-- faena que todavía no existe.
create or replace function f_pescador_tiene_solape(
    p_pescador_id     integer,
    p_fecha_salida    timestamp,
    p_fecha_retorno   timestamp,
    p_faena_excluida  integer
)
returns boolean
language sql
stable
as $$
    select exists (
        select 1
        from faenas_pescadores fp
            join faenas f on f.id = fp.faena_id
        where fp.pescador_id = p_pescador_id
          and f.id is distinct from p_faena_excluida
          and f.fecha_salida < coalesce(p_fecha_retorno, 'infinity')
          and p_fecha_salida < coalesce(f.fecha_retorno, 'infinity')
    );
$$;


-- 1.8. Embarcación ocupada: ¿la embarcación está en otra faena que se solapa con el período?
create or replace function f_embarcacion_tiene_solape(
    p_embarcacion_id  integer,
    p_fecha_salida    timestamp,
    p_fecha_retorno   timestamp,
    p_faena_excluida  integer
)
returns boolean
language sql
stable
as $$
    select exists (
        select 1
        from faenas f
        where f.embarcacion_id = p_embarcacion_id
          and f.id is distinct from p_faena_excluida
          and f.fecha_salida < coalesce(p_fecha_retorno, 'infinity')
          and p_fecha_salida < coalesce(f.fecha_retorno, 'infinity')
    );
$$;


-- -----------------------------------------------------------------------------
-- 2. Funciones de tabla
-- A diferencia de una vista, aceptan parámetros.
-- -----------------------------------------------------------------------------

-- 2.1. Detalle de las capturas de una faena
create or replace function f_capturas_de_faena(p_faena_id integer)
returns table (
    captura_id   integer,
    pescador_id  integer,
    especie      varchar,
    metodo       varchar,
    cantidad_kg  numeric,
    fecha_hora   timestamp
)
language sql
stable
as $$
    select c.id, c.pescador_id, e.nombre_comun, mp.nombre, c.cantidad_kg, c.fecha_hora
    from capturas c
        join especies      e  on e.id = c.especie_id
        join metodos_pesca mp on mp.id = c.metodo_id
    where c.faena_id = p_faena_id
    order by c.fecha_hora, c.id;
$$;


-- 2.2. Pescadores que pueden sumarse a una faena
-- Retorna vacío si la faena está cerrada o no tiene cupos. Excluye a quienes ya
-- participan y a quienes están en otra faena en el mismo período.
create or replace function f_pescadores_disponibles_para_faena(p_faena_id integer)
returns table (
    pescador_id     integer,
    municipio_base  varchar
)
language plpgsql
stable
as $$
declare
    v_faena faenas%rowtype;
begin
    select * into v_faena from faenas where id = p_faena_id;

    if not found then
        raise exception 'La faena % no existe.', p_faena_id;
    end if;

    if v_faena.fecha_retorno is not null or f_calcula_cupos_disponibles(p_faena_id) <= 0 then
        return;
    end if;

    return query
    select p.id, m.nombre
    from pescadores p
        join municipios m on m.id = p.municipio_id
    where not exists (
            select 1
            from faenas_pescadores fp
            where fp.faena_id = p_faena_id
              and fp.pescador_id = p.id
          )
      and not f_pescador_tiene_solape(p.id, v_faena.fecha_salida, v_faena.fecha_retorno, p_faena_id)
    order by p.id;
end;
$$;


comment on function f_cuenca_de_faena(integer) is 'Cuenca del municipio de salida de una faena.';
comment on function f_especie_en_cuenca(integer, integer) is 'Indica si la especie está registrada en la cuenca.';
comment on function f_esta_en_veda(integer, integer, date) is 'Indica si la especie está en veda en la cuenca y la fecha.';
comment on function f_faena_cerrada(integer) is 'Indica si la faena tiene fecha de retorno.';
comment on function f_calcula_cupos_disponibles(integer) is 'Personas que todavía caben en la embarcación de la faena.';
comment on function f_calcula_capacidad_disponible(integer) is 'Kg que todavía puede cargar la embarcación de la faena.';
comment on function f_pescador_tiene_solape(integer, timestamp, timestamp, integer) is 'Indica si el pescador está en otra faena que se solapa con el período.';
comment on function f_embarcacion_tiene_solape(integer, timestamp, timestamp, integer) is 'Indica si la embarcación está en otra faena que se solapa con el período.';
comment on function f_capturas_de_faena(integer) is 'Detalle de las capturas de una faena.';
comment on function f_pescadores_disponibles_para_faena(integer) is 'Pescadores que pueden sumarse a una faena abierta.';


-- -----------------------------------------------------------------------------
-- Consultas de verificación
-- El resultado esperado aparece en el nombre de cada columna.
-- -----------------------------------------------------------------------------

-- Veda por cuenca: el bocachico en abril está vedado en el Magdalena y no en el
-- Caribe. Los dos límites de la veda están incluidos.
select
    c.nombre as cuenca,
    f_esta_en_veda(e.id, c.id, date '2026-04-15') as magdalena_true_demas_false,
    f_esta_en_veda(e.id, c.id, date '2026-04-30') as ultimo_dia,
    f_esta_en_veda(e.id, c.id, date '2026-05-01') as dia_siguiente_false
from especies e
    join especies_cuencas ec on ec.especie_id = e.id
    join cuencas c on c.id = ec.cuenca_id
where e.nombre_comun = 'Bocachico'
order by c.nombre;

-- Veda nacional: la lisa en junio está vedada en todas sus cuencas
select
    c.nombre as cuenca,
    f_esta_en_veda(e.id, c.id, date '2026-06-15') as en_junio_true,
    f_esta_en_veda(e.id, c.id, date '2026-05-31') as antes_false
from especies e
    join especies_cuencas ec on ec.especie_id = e.id
    join cuencas c on c.id = ec.cuenca_id
where e.nombre_comun = 'Lisa'
order by c.nombre;

-- Capacidad, cupos y estado de la canoa STA-002. Esperado: 50.00 kg, 1 cupo, abierta
select
    f.id as faena_id,
    f_calcula_capacidad_disponible(f.id) as kg_disponibles,
    f_calcula_cupos_disponibles(f.id)    as cupos,
    f_faena_cerrada(f.id)                as cerrada
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
where e.matricula = 'STA-002'
  and f.fecha_salida = timestamp '2026-04-15 05:00:00';

-- Solape: el pescador 20 está en la faena abierta de MAG-001 desde el 10 de abril.
-- Esperado: true en mayo y false en marzo de 2025
select
    f_pescador_tiene_solape(20, timestamp '2026-05-01 05:00', timestamp '2026-05-01 12:00', null) as en_mayo,
    f_pescador_tiene_solape(20, timestamp '2025-03-01 05:00', timestamp '2025-03-01 12:00', null) as en_2025;

-- Detalle de las capturas de la canoa. Esperado: 1 fila, bocachico, 30.00 kg
select d.*
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
    cross join lateral f_capturas_de_faena(f.id) as d
where e.matricula = 'STA-002'
  and f.fecha_salida = timestamp '2026-04-15 05:00:00';

-- Pescadores que podrían sumarse a la canoa (hay 1 cupo)
select d.*
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
    cross join lateral f_pescadores_disponibles_para_faena(f.id) as d
where e.matricula = 'STA-002'
  and f.fecha_salida = timestamp '2026-04-15 05:00:00'
limit 10;
