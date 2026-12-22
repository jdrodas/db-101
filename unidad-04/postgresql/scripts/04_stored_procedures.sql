-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 4: Lógica almacenada
-- Archivo: 04_stored_procedures.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Ejecutar los scripts 00 a 03 de esta unidad.

-- Propósito:
-- Orquestar los procesos del negocio: validar antes de actuar, agrupar pasos y
-- responder con un mensaje claro. Las validaciones usan las mismas funciones que
-- los triggers, que siguen siendo la garantía.
--
-- Manejo de excepciones
--   raise exception          interrumpe la ejecución (condición raise_exception)
--   exception when ... then  captura el error y decide cómo responder
--   sqlerrm / sqlstate       mensaje y código del error capturado
--
-- Un bloque con exception deshace TODO lo que hizo antes del error: por eso, si
-- falla un pescador, no queda una faena a medias.
--
-- Los parámetros de salida indican el resultado: el identificador creado (NULL si
-- se rechazó) y el mensaje.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. p_registra_faena: faena y tripulación en una sola operación
-- p_pescadores es una lista de identificadores separados por comas: '23,9'
-- -----------------------------------------------------------------------------

create or replace procedure p_registra_faena(
    in  p_embarcacion_id    integer,
    in  p_municipio_id      integer,
    in  p_fecha_salida      timestamp,
    in  p_pescadores        varchar,
    out p_faena_id          integer,
    out p_mensaje           varchar
)
language plpgsql
as $$
declare
    v_lista         integer[];
    v_pescador_id   integer;
begin
    v_lista := string_to_array(trim(p_pescadores), ',')::integer[];

    if coalesce(cardinality(v_lista), 0) = 0 then
        raise exception 'Tripulación requerida: una faena necesita al menos un pescador.';
    end if;

    if not exists (select 1 from embarcaciones where id = p_embarcacion_id) then
        raise exception 'La embarcación % no existe.', p_embarcacion_id;
    end if;

    if not exists (select 1 from municipios where id = p_municipio_id) then
        raise exception 'El municipio % no existe.', p_municipio_id;
    end if;

    if f_embarcacion_tiene_solape(p_embarcacion_id, p_fecha_salida, null, null) then
        raise exception 'Embarcación ocupada: la embarcación % ya está en otra faena en ese período.',
            p_embarcacion_id;
    end if;

    insert into faenas (embarcacion_id, municipio_id, fecha_salida)
    values (p_embarcacion_id, p_municipio_id, p_fecha_salida)
    returning id into p_faena_id;

    foreach v_pescador_id in array v_lista
    loop
        if not exists (select 1 from pescadores where id = v_pescador_id) then
            raise exception 'El pescador % no existe.', v_pescador_id;
        end if;

        if exists (select 1 from faenas_pescadores
                   where faena_id = p_faena_id and pescador_id = v_pescador_id) then
            raise exception 'El pescador % está repetido en la lista.', v_pescador_id;
        end if;

        if f_calcula_cupos_disponibles(p_faena_id) <= 0 then
            raise exception 'Capacidad de personas: la tripulación supera la capacidad de la embarcación.';
        end if;

        if f_pescador_tiene_solape(v_pescador_id, p_fecha_salida, null, p_faena_id) then
            raise exception 'Pescador ocupado: el pescador % ya está en otra faena en ese período.',
                v_pescador_id;
        end if;

        insert into faenas_pescadores (faena_id, pescador_id)
        values (p_faena_id, v_pescador_id);
    end loop;

    p_mensaje := 'Faena ' || p_faena_id || ' registrada.';

exception
    when raise_exception then
        p_faena_id := null;
        p_mensaje  := 'Rechazado. ' || sqlerrm;
    when invalid_text_representation then
        p_faena_id := null;
        p_mensaje  := 'Rechazado. La lista de pescadores solo admite números separados por comas.';
    when others then
        p_faena_id := null;
        p_mensaje  := 'Error inesperado (' || sqlstate || '): ' || sqlerrm;
end;
$$;


-- -----------------------------------------------------------------------------
-- 2. p_registra_participante: sumar un pescador a una faena abierta
-- -----------------------------------------------------------------------------

create or replace procedure p_registra_participante(
    in  p_faena_id      integer,
    in  p_pescador_id   integer,
    out p_mensaje       varchar
)
language plpgsql
as $$
declare
    v_faena faenas%rowtype;
begin
    select * into v_faena from faenas where id = p_faena_id;

    if not found then
        raise exception 'La faena % no existe.', p_faena_id;
    end if;

    if v_faena.fecha_retorno is not null then
        raise exception 'Faena cerrada: la faena % está cerrada; no cambia su tripulación.', p_faena_id;
    end if;

    if f_calcula_cupos_disponibles(p_faena_id) <= 0 then
        raise exception 'Capacidad de personas: la faena % no tiene cupos.', p_faena_id;
    end if;

    if f_pescador_tiene_solape(p_pescador_id, v_faena.fecha_salida, null, p_faena_id) then
        raise exception 'Pescador ocupado: el pescador % ya está en otra faena en ese período.', p_pescador_id;
    end if;

    insert into faenas_pescadores (faena_id, pescador_id)
    values (p_faena_id, p_pescador_id);

    p_mensaje := 'Pescador ' || p_pescador_id || ' agregado a la faena ' || p_faena_id || '.';

exception
    when raise_exception then
        p_mensaje := 'Rechazado. ' || sqlerrm;
    when unique_violation then
        p_mensaje := 'Rechazado. El pescador ya participa en la faena.';
    when foreign_key_violation then
        p_mensaje := 'Rechazado. El pescador ' || p_pescador_id || ' no existe.';
    when others then
        p_mensaje := 'Error inesperado (' || sqlstate || '): ' || sqlerrm;
end;
$$;


-- -----------------------------------------------------------------------------
-- 3. p_cierra_faena: registrar el retorno
-- -----------------------------------------------------------------------------

create or replace procedure p_cierra_faena(
    in  p_faena_id          integer,
    in  p_fecha_retorno     timestamp,
    out p_mensaje           varchar
)
language plpgsql
as $$
declare
    v_faena faenas%rowtype;
begin
    select * into v_faena from faenas where id = p_faena_id for no key update;

    if not found then
        raise exception 'La faena % no existe.', p_faena_id;
    end if;

    if v_faena.fecha_retorno is not null then
        raise exception 'Faena cerrada: la faena % ya está cerrada.', p_faena_id;
    end if;

    if p_fecha_retorno is null or p_fecha_retorno <= v_faena.fecha_salida then
        raise exception 'El retorno debe ser posterior a la salida (%).', v_faena.fecha_salida;
    end if;

    if not exists (select 1 from faenas_pescadores where faena_id = p_faena_id) then
        raise exception 'Tripulación requerida: la faena % no tiene pescadores.', p_faena_id;
    end if;

    if exists (select 1 from capturas
               where faena_id = p_faena_id and fecha_hora > p_fecha_retorno) then
        raise exception 'Período de la faena: hay capturas posteriores al retorno indicado.';
    end if;

    update faenas
    set fecha_retorno = p_fecha_retorno
    where id = p_faena_id;

    p_mensaje := 'Faena ' || p_faena_id || ' cerrada.';

exception
    when raise_exception then
        p_mensaje := 'Rechazado. ' || sqlerrm;
    when others then
        p_mensaje := 'Error inesperado (' || sqlstate || '): ' || sqlerrm;
end;
$$;


-- -----------------------------------------------------------------------------
-- 4. p_registra_captura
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

    insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
    values (p_faena_id, p_pescador_id, p_especie_id, p_metodo_id, p_cantidad_kg, p_fecha_hora, p_observaciones)
    returning id into p_captura_id;

    p_mensaje := 'Captura ' || p_captura_id || ' registrada.';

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


-- -----------------------------------------------------------------------------
-- 5. p_actualiza_captura: corregir peso o especie (también en faenas cerradas)
-- Un parámetro en NULL conserva el valor actual.
-- -----------------------------------------------------------------------------

create or replace procedure p_actualiza_captura(
    in  p_captura_id        integer,
    in  p_cantidad_kg_nueva numeric,
    in  p_especie_id_nueva  integer,
    out p_mensaje           varchar
)
language plpgsql
as $$
declare
    v_captura       capturas%rowtype;
    v_cuenca_id     integer;
    v_maximo        numeric;
begin
    select * into v_captura from capturas where id = p_captura_id for update;

    if not found then
        raise exception 'La captura % no existe.', p_captura_id;
    end if;

    if p_cantidad_kg_nueva is null and p_especie_id_nueva is null then
        raise exception 'No se indicó ningún cambio.';
    end if;

    if p_cantidad_kg_nueva <= 0 then
        raise exception 'La cantidad debe ser mayor que cero.';
    end if;

    if p_cantidad_kg_nueva > v_captura.cantidad_kg then
        -- El máximo incluye el peso que ya ocupa esta captura
        v_maximo := f_calcula_capacidad_disponible(v_captura.faena_id) + v_captura.cantidad_kg;

        if p_cantidad_kg_nueva > v_maximo then
            raise exception 'Capacidad de carga: esta captura puede pesar máximo % kg.', v_maximo;
        end if;
    end if;

    if p_especie_id_nueva <> v_captura.especie_id then
        v_cuenca_id := f_cuenca_de_faena(v_captura.faena_id);

        if not f_especie_en_cuenca(p_especie_id_nueva, v_cuenca_id) then
            raise exception 'Especie por cuenca: la especie % no está registrada en la cuenca de la faena.',
                p_especie_id_nueva;
        end if;

        if f_esta_en_veda(p_especie_id_nueva, v_cuenca_id, cast(v_captura.fecha_hora as date)) then
            raise exception 'Veda vigente: la especie % está en veda el %.',
                p_especie_id_nueva, cast(v_captura.fecha_hora as date);
        end if;
    end if;

    update capturas
    set cantidad_kg = coalesce(p_cantidad_kg_nueva, cantidad_kg),
        especie_id  = coalesce(p_especie_id_nueva, especie_id)
    where id = p_captura_id;

    p_mensaje := 'Captura ' || p_captura_id || ' actualizada.';

exception
    when raise_exception then
        p_mensaje := 'Rechazado. ' || sqlerrm;
    when unique_violation then
        p_mensaje := 'Rechazado. La corrección duplicaría otra captura.';
    when others then
        p_mensaje := 'Error inesperado (' || sqlstate || '): ' || sqlerrm;
end;
$$;


-- -----------------------------------------------------------------------------
-- 6. p_elimina_captura: borrar en una faena abierta
-- No hay totales que restaurar: la capacidad disponible se calcula y vuelve sola
-- a su valor anterior. El borrado queda en la auditoría.
-- -----------------------------------------------------------------------------

create or replace procedure p_elimina_captura(
    in  p_captura_id    integer,
    out p_mensaje       varchar
)
language plpgsql
as $$
declare
    v_faena_id  integer;
    v_antes     numeric;
begin
    select faena_id into v_faena_id from capturas where id = p_captura_id for update;

    if not found then
        raise exception 'La captura % no existe.', p_captura_id;
    end if;

    if f_faena_cerrada(v_faena_id) then
        raise exception 'Faena cerrada: la faena % está cerrada. Corrija la captura con p_actualiza_captura.',
            v_faena_id;
    end if;

    v_antes := f_calcula_capacidad_disponible(v_faena_id);

    delete from capturas where id = p_captura_id;

    p_mensaje := 'Captura ' || p_captura_id || ' eliminada. Capacidad disponible: de ' || v_antes
                 || ' a ' || f_calcula_capacidad_disponible(v_faena_id) || ' kg.';

exception
    when raise_exception then
        p_mensaje := 'Rechazado. ' || sqlerrm;
    when others then
        p_mensaje := 'Error inesperado (' || sqlstate || '): ' || sqlerrm;
end;
$$;


comment on procedure p_registra_faena(integer, integer, timestamp, varchar) is 'Registra una faena abierta con su tripulación.';
comment on procedure p_registra_participante(integer, integer) is 'Agrega un pescador a una faena abierta.';
comment on procedure p_cierra_faena(integer, timestamp) is 'Registra el retorno de una faena.';
comment on procedure p_registra_captura(integer, integer, integer, integer, numeric, timestamp, varchar) is 'Registra una captura validando las reglas del negocio.';
comment on procedure p_actualiza_captura(integer, numeric, integer) is 'Corrige el peso o la especie de una captura.';
comment on procedure p_elimina_captura(integer) is 'Borra una captura de una faena abierta.';
