-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 5: Transacciones, concurrencia y pruebas
-- Archivo: 04_stored_procedures.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar los scripts 00 a 03 de esta unidad.

-- Propósito:
-- Registrar cuotas y capturas con un mensaje claro.
--      - p_registra_cuota      nuevo
--      - p_registra_captura    reemplaza al de la unidad 4: conserva sus
--                              validaciones y agrega las cuotas
-- p_actualiza_captura y p_elimina_captura no cambian: los triggers ajustan el
-- saldo y sus rechazos llegan como mensaje.
--
-- Los procedimientos no hacen commit ni rollback: quien los llama decide si
-- confirma o revierte la transacción.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. p_registra_cuota
-- p_cuenca_id en NULL registra una cuota nacional.
-- -----------------------------------------------------------------------------

create or replace procedure p_registra_cuota(
    in  p_especie_id        integer,
    in  p_cuenca_id         integer,
    in  p_periodo_inicio    date,
    in  p_periodo_fin       date,
    in  p_kg_autorizado     numeric,
    out p_cuota_id          integer,
    out p_mensaje           varchar
)
language plpgsql
as $$
declare
    v_saldo     numeric;
begin
    if not exists (select 1 from especies where id = p_especie_id) then
        raise exception 'La especie % no existe.', p_especie_id;
    end if;

    if p_cuenca_id is not null and not exists (select 1 from cuencas where id = p_cuenca_id) then
        raise exception 'La cuenca % no existe.', p_cuenca_id;
    end if;

    if p_cuenca_id is not null and not f_especie_en_cuenca(p_especie_id, p_cuenca_id) then
        raise exception 'Especie por cuenca: la especie % no está registrada en la cuenca %.',
            p_especie_id, p_cuenca_id;
    end if;

    if p_periodo_inicio is null or p_periodo_fin is null or p_periodo_fin < p_periodo_inicio then
        raise exception 'El período debe tener inicio y fin, y el fin no puede ser anterior.';
    end if;

    if p_kg_autorizado is null or p_kg_autorizado <= 0 then
        raise exception 'El tope debe ser mayor que cero.';
    end if;

    -- El trigger revisa los cruces y calcula el saldo inicial
    insert into cuotas_especies (especie_id, cuenca_id, periodo_inicio, periodo_fin, kg_autorizado, kg_restante)
    values (p_especie_id, p_cuenca_id, p_periodo_inicio, p_periodo_fin, p_kg_autorizado, p_kg_autorizado)
    returning id into p_cuota_id;

    select kg_restante into v_saldo from cuotas_especies where id = p_cuota_id;

    p_mensaje := 'Cuota ' || p_cuota_id || ' registrada. Saldo: ' || v_saldo || ' kg.';

exception
    when raise_exception then
        p_cuota_id := null;
        p_mensaje  := 'Rechazado. ' || sqlerrm;
    when others then
        p_cuota_id := null;
        p_mensaje  := 'Error inesperado (' || sqlstate || '): ' || sqlerrm;
end;
$$;


-- -----------------------------------------------------------------------------
-- 2. p_registra_captura
-- -----------------------------------------------------------------------------

create or replace procedure p_registra_captura(
    in  p_faena_id      integer,
    in  p_pescador_id   integer,
    in  p_especie_id    integer,
    in  p_metodo_id     integer,
    in  p_cantidad_kg   numeric,
    in  p_fecha_hora    timestamp,
    in  p_observaciones varchar,
    out p_captura_id    integer,
    out p_mensaje       varchar
)
language plpgsql
as $$
declare
    v_faena         faenas%rowtype;
    v_cuenca_id     integer;
    v_disponible    numeric;
    v_cuota         cuotas_especies%rowtype;
    v_saldo         numeric;
begin
    select * into v_faena from faenas where id = p_faena_id for no key update;

    if not found then
        raise exception 'La faena % no existe.', p_faena_id;
    end if;

    if v_faena.fecha_retorno is not null then
        raise exception 'Faena cerrada: la faena % está cerrada; no admite nuevas capturas.', p_faena_id;
    end if;

    if not exists (select 1 from faenas_pescadores
                   where faena_id = p_faena_id and pescador_id = p_pescador_id) then
        raise exception 'El pescador % no participa en la faena %.', p_pescador_id, p_faena_id;
    end if;

    if p_cantidad_kg is null or p_cantidad_kg <= 0 then
        raise exception 'La cantidad debe ser mayor que cero.';
    end if;

    if p_fecha_hora is null or p_fecha_hora < v_faena.fecha_salida then
        raise exception 'Período de la faena: la captura no puede ser anterior a la salida (%).', v_faena.fecha_salida;
    end if;

    v_cuenca_id := f_cuenca_de_faena(p_faena_id);

    if not f_especie_en_cuenca(p_especie_id, v_cuenca_id) then
        raise exception 'Especie por cuenca: la especie % no está registrada en la cuenca de la faena.', p_especie_id;
    end if;

    if f_esta_en_veda(p_especie_id, v_cuenca_id, cast(p_fecha_hora as date)) then
        raise exception 'Veda vigente: la especie % está en veda el %.', p_especie_id, cast(p_fecha_hora as date);
    end if;

    v_disponible := f_calcula_capacidad_disponible(p_faena_id);

    if p_cantidad_kg > v_disponible then
        raise exception 'Capacidad de carga: se pidieron % kg y quedan % kg disponibles.', p_cantidad_kg, v_disponible;
    end if;

    -- Cuotas: se bloquean antes de decidir, en el mismo orden que los triggers.
    -- Otra transacción que necesite la misma cuota espera y revisa el saldo que
    -- quede.
    perform 1 from especies where id = p_especie_id for share;

    for v_cuota in
        select *
        from cuotas_especies
        where especie_id = p_especie_id
          and (cuenca_id is null or cuenca_id = v_cuenca_id)
          and cast(p_fecha_hora as date) between periodo_inicio and periodo_fin
        order by id
        for update
    loop
        if p_cantidad_kg > v_cuota.kg_restante then
            raise exception 'Cuota insuficiente: se pidieron % kg y la cuota % tiene % kg.',
                p_cantidad_kg,
                case when v_cuota.cuenca_id is null then 'nacional' else 'de la cuenca' end,
                v_cuota.kg_restante;
        end if;
    end loop;

    insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
    values (p_faena_id, p_pescador_id, p_especie_id, p_metodo_id, p_cantidad_kg, p_fecha_hora, p_observaciones)
    returning id into p_captura_id;

    v_saldo := f_cuota_disponible(p_especie_id, v_cuenca_id, cast(p_fecha_hora as date));

    p_mensaje := 'Captura ' || p_captura_id || ' registrada.'
                 || coalesce(' Saldo de cuota: ' || v_saldo || ' kg.', ' Sin cuota.');

exception
    when raise_exception then
        p_captura_id := null;
        p_mensaje    := 'Rechazado. ' || sqlerrm;
    when unique_violation then
        p_captura_id := null;
        p_mensaje    := 'Rechazado. Esa captura ya está registrada.';
    when foreign_key_violation then
        p_captura_id := null;
        p_mensaje    := 'Rechazado. El método de pesca ' || p_metodo_id || ' no existe.';
    when others then
        p_captura_id := null;
        p_mensaje    := 'Error inesperado (' || sqlstate || '): ' || sqlerrm;
end;
$$;


comment on procedure p_registra_cuota(integer, integer, date, date, numeric) is 'Registra una cuota e informa el motivo si se rechaza.';
