-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Oracle AI Database 26ai Free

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
--   raise_application_error   lanza un error definido por el programador
--   exception when ... then   captura el error y decide cómo responder
--   sqlcode, sqlerrm          código y mensaje del error
--
-- Transacciones
-- Los procedimientos no confirman: quien los llama ejecuta commit o rollback.
-- Cada uno marca un savepoint y, ante un error, deshace solo lo suyo. Por eso,
-- si falla un pescador, no queda una faena a medias.
--
-- Los parámetros de salida indican el resultado: el identificador creado (NULL si
-- se rechazó) y el mensaje.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 0. Texto de un error
-- sqlerrm trae el código (ORA-20001: ...) y puede agregar líneas con la traza.
-- Se conserva la primera línea, sin el código.
-- -----------------------------------------------------------------------------
create or replace function f_texto_error(p_error varchar2)
return varchar2
is
begin
    return regexp_replace(regexp_substr(p_error, '[^' || chr(10) || ']+'), '^ORA-[0-9]+: ', '');
end;
/


-- -----------------------------------------------------------------------------
-- 1. p_registra_faena: faena y tripulación en una sola operación
-- p_pescadores es una lista de identificadores separados por comas ('23,9').
-- En Oracle un texto vacío ('') es NULL.
-- -----------------------------------------------------------------------------
create or replace procedure p_registra_faena(
    p_embarcacion_id    in  number,
    p_municipio_id      in  number,
    p_fecha_salida      in  timestamp,
    p_pescadores        in  varchar2,
    p_faena_id          out number,
    p_mensaje           out varchar2
)
is
    v_lista         varchar2(500);
    v_pescador_id   number;
    v_id            number;
    v_total         number;
begin
    savepoint sp_registra_faena;

    v_lista := trim(p_pescadores);

    if v_lista is null then
        raise_application_error(-20001, 'Tripulación requerida: una faena necesita al menos un pescador.');
    end if;

    if not regexp_like(v_lista, '^[0-9]+( *, *[0-9]+)*$') then
        raise_application_error(-20001, 'La lista de pescadores solo admite números separados por comas.');
    end if;

    -- Bloquea la embarcación antes de revisar
    begin
        select id into v_id
        from embarcaciones
        where id = p_embarcacion_id
        for update;
    exception
        when no_data_found then
            raise_application_error(-20001, 'La embarcación ' || nvl(to_char(p_embarcacion_id), 'NULL') || ' no existe.');
    end;

    select count(*) into v_total from municipios where id = p_municipio_id;

    if v_total = 0 then
        raise_application_error(-20001, 'El municipio ' || nvl(to_char(p_municipio_id), 'NULL') || ' no existe.');
    end if;

    if f_embarcacion_tiene_solape(p_embarcacion_id, p_fecha_salida, null, null) then
        raise_application_error(-20001, 'Embarcación ocupada: la embarcación ' || p_embarcacion_id
            || ' ya está en otra faena en ese período.');
    end if;

    insert into faenas (embarcacion_id, municipio_id, fecha_salida)
    values (p_embarcacion_id, p_municipio_id, p_fecha_salida)
    returning id into p_faena_id;

    for i in 1 .. regexp_count(v_lista, ',') + 1 loop
        v_pescador_id := to_number(trim(regexp_substr(v_lista, '[^,]+', 1, i)));

        begin
            select id into v_id
            from pescadores
            where id = v_pescador_id
            for update;
        exception
            when no_data_found then
                raise_application_error(-20001, 'El pescador ' || v_pescador_id || ' no existe.');
        end;

        select count(*) into v_total
        from faenas_pescadores
        where faena_id = p_faena_id and pescador_id = v_pescador_id;

        if v_total > 0 then
            raise_application_error(-20001, 'El pescador ' || v_pescador_id || ' está repetido en la lista.');
        end if;

        if f_calcula_cupos_disponibles(p_faena_id) <= 0 then
            raise_application_error(-20001, 'Capacidad de personas: la tripulación supera la capacidad de la embarcación.');
        end if;

        if f_pescador_tiene_solape(v_pescador_id, p_fecha_salida, null, p_faena_id) then
            raise_application_error(-20001, 'Pescador ocupado: el pescador ' || v_pescador_id
                || ' ya está en otra faena en ese período.');
        end if;

        insert into faenas_pescadores (faena_id, pescador_id)
        values (p_faena_id, v_pescador_id);
    end loop;

    p_mensaje := 'Faena ' || p_faena_id || ' registrada.';
exception
    when others then
        rollback to savepoint sp_registra_faena;
        p_faena_id := null;
        p_mensaje := case
            when sqlcode = -20001 then 'Rechazado. ' || f_texto_error(sqlerrm)
            else 'Error inesperado: ' || f_texto_error(sqlerrm)
        end;
end p_registra_faena;
/


-- -----------------------------------------------------------------------------
-- 2. p_registra_participante: sumar un pescador a una faena abierta
-- -----------------------------------------------------------------------------
create or replace procedure p_registra_participante(
    p_faena_id      in  number,
    p_pescador_id   in  number,
    p_mensaje       out varchar2
)
is
    v_salida    faenas.fecha_salida%type;
    v_retorno   faenas.fecha_retorno%type;
    v_id        number;
begin
    savepoint sp_registra_participante;

    begin
        select fecha_salida, fecha_retorno into v_salida, v_retorno
        from faenas
        where id = p_faena_id
        for update;
    exception
        when no_data_found then
            raise_application_error(-20001, 'La faena ' || nvl(to_char(p_faena_id), 'NULL') || ' no existe.');
    end;

    if v_retorno is not null then
        raise_application_error(-20001, 'Faena cerrada: la faena ' || p_faena_id || ' está cerrada; no cambia su tripulación.');
    end if;

    if f_calcula_cupos_disponibles(p_faena_id) <= 0 then
        raise_application_error(-20001, 'Capacidad de personas: la faena ' || p_faena_id || ' no tiene cupos.');
    end if;

    begin
        select id into v_id
        from pescadores
        where id = p_pescador_id
        for update;
    exception
        when no_data_found then
            raise_application_error(-20001, 'El pescador ' || nvl(to_char(p_pescador_id), 'NULL') || ' no existe.');
    end;

    if f_pescador_tiene_solape(p_pescador_id, v_salida, null, p_faena_id) then
        raise_application_error(-20001, 'Pescador ocupado: el pescador ' || p_pescador_id
            || ' ya está en otra faena en ese período.');
    end if;

    insert into faenas_pescadores (faena_id, pescador_id)
    values (p_faena_id, p_pescador_id);

    p_mensaje := 'Pescador ' || p_pescador_id || ' agregado a la faena ' || p_faena_id || '.';
exception
    when others then
        rollback to savepoint sp_registra_participante;
        p_mensaje := case
            when sqlcode = -20001 then 'Rechazado. ' || f_texto_error(sqlerrm)
            when sqlcode = -1 then 'Rechazado. El pescador ya participa en la faena.'
            else 'Error inesperado: ' || f_texto_error(sqlerrm)
        end;
end p_registra_participante;
/


-- -----------------------------------------------------------------------------
-- 3. p_cierra_faena: registrar el retorno
-- -----------------------------------------------------------------------------
create or replace procedure p_cierra_faena(
    p_faena_id          in  number,
    p_fecha_retorno     in  timestamp,
    p_mensaje           out varchar2
)
is
    v_salida    faenas.fecha_salida%type;
    v_retorno   faenas.fecha_retorno%type;
    v_total     number;
begin
    savepoint sp_cierra_faena;

    begin
        select fecha_salida, fecha_retorno into v_salida, v_retorno
        from faenas
        where id = p_faena_id
        for update;
    exception
        when no_data_found then
            raise_application_error(-20001, 'La faena ' || nvl(to_char(p_faena_id), 'NULL') || ' no existe.');
    end;

    if v_retorno is not null then
        raise_application_error(-20001, 'Faena cerrada: la faena ' || p_faena_id || ' ya está cerrada.');
    end if;

    if p_fecha_retorno is null or p_fecha_retorno <= v_salida then
        raise_application_error(-20001, 'El retorno debe ser posterior a la salida ('
            || to_char(v_salida, 'YYYY-MM-DD HH24:MI') || ').');
    end if;

    select count(*) into v_total from faenas_pescadores where faena_id = p_faena_id;

    if v_total = 0 then
        raise_application_error(-20001, 'Tripulación requerida: la faena ' || p_faena_id || ' no tiene pescadores.');
    end if;

    select count(*) into v_total
    from capturas
    where faena_id = p_faena_id and fecha_hora > p_fecha_retorno;

    if v_total > 0 then
        raise_application_error(-20001, 'Período de la faena: hay capturas posteriores al retorno indicado.');
    end if;

    update faenas
    set fecha_retorno = p_fecha_retorno
    where id = p_faena_id;

    p_mensaje := 'Faena ' || p_faena_id || ' cerrada.';
exception
    when others then
        rollback to savepoint sp_cierra_faena;
        p_mensaje := case
            when sqlcode = -20001 then 'Rechazado. ' || f_texto_error(sqlerrm)
            else 'Error inesperado: ' || f_texto_error(sqlerrm)
        end;
end p_cierra_faena;
/


-- -----------------------------------------------------------------------------
-- 4. p_registra_captura
-- -----------------------------------------------------------------------------
create or replace procedure p_registra_captura(
    p_faena_id      in  number,
    p_pescador_id   in  number,
    p_especie_id    in  number,
    p_metodo_id     in  number,
    p_cantidad_kg   in  number,
    p_fecha_hora    in  timestamp,
    p_observaciones in  varchar2,
    p_captura_id    out number,
    p_mensaje       out varchar2
)
is
    v_salida        faenas.fecha_salida%type;
    v_retorno       faenas.fecha_retorno%type;
    v_cuenca_id     number;
    v_disponible    number;
    v_total         number;
begin
    savepoint sp_registra_captura;

    begin
        select fecha_salida, fecha_retorno into v_salida, v_retorno
        from faenas
        where id = p_faena_id
        for update;
    exception
        when no_data_found then
            raise_application_error(-20001, 'La faena ' || nvl(to_char(p_faena_id), 'NULL') || ' no existe.');
    end;

    if v_retorno is not null then
        raise_application_error(-20001, 'Faena cerrada: la faena ' || p_faena_id || ' está cerrada; no admite nuevas capturas.');
    end if;

    select count(*) into v_total
    from faenas_pescadores
    where faena_id = p_faena_id and pescador_id = p_pescador_id;

    if v_total = 0 then
        raise_application_error(-20001, 'El pescador ' || nvl(to_char(p_pescador_id), 'NULL')
            || ' no participa en la faena ' || p_faena_id || '.');
    end if;

    if p_cantidad_kg is null or p_cantidad_kg <= 0 then
        raise_application_error(-20001, 'La cantidad debe ser mayor que cero.');
    end if;

    if p_fecha_hora is null or p_fecha_hora < v_salida then
        raise_application_error(-20001, 'Período de la faena: la captura no puede ser anterior a la salida ('
            || to_char(v_salida, 'YYYY-MM-DD HH24:MI') || ').');
    end if;

    v_cuenca_id := f_cuenca_de_faena(p_faena_id);

    if not f_especie_en_cuenca(p_especie_id, v_cuenca_id) then
        raise_application_error(-20001, 'Especie por cuenca: la especie ' || nvl(to_char(p_especie_id), 'NULL')
            || ' no está registrada en la cuenca de la faena.');
    end if;

    if f_esta_en_veda(p_especie_id, v_cuenca_id, cast(p_fecha_hora as date)) then
        raise_application_error(-20001, 'Veda vigente: la especie ' || p_especie_id || ' está en veda el '
            || to_char(p_fecha_hora, 'YYYY-MM-DD') || '.');
    end if;

    v_disponible := f_calcula_capacidad_disponible(p_faena_id);

    if p_cantidad_kg > v_disponible then
        raise_application_error(-20001, 'Capacidad de carga: se pidieron ' || to_char(p_cantidad_kg, 'FM999990.00')
            || ' kg y quedan ' || to_char(v_disponible, 'FM999990.00') || ' kg disponibles.');
    end if;

    insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
    values (p_faena_id, p_pescador_id, p_especie_id, p_metodo_id, p_cantidad_kg, p_fecha_hora, p_observaciones)
    returning id into p_captura_id;

    p_mensaje := 'Captura ' || p_captura_id || ' registrada.';
exception
    when others then
        rollback to savepoint sp_registra_captura;
        p_captura_id := null;
        p_mensaje := case
            when sqlcode = -20001 then 'Rechazado. ' || f_texto_error(sqlerrm)
            when sqlcode = -1 then 'Rechazado. Esa captura ya está registrada.'
            when sqlcode = -2291 then 'Rechazado. El método de pesca ' || p_metodo_id || ' no existe.'
            else 'Error inesperado: ' || f_texto_error(sqlerrm)
        end;
end p_registra_captura;
/


-- -----------------------------------------------------------------------------
-- 5. p_actualiza_captura: corregir peso o especie (también en faenas cerradas)
-- Un parámetro en NULL conserva el valor actual.
-- -----------------------------------------------------------------------------
create or replace procedure p_actualiza_captura(
    p_captura_id        in  number,
    p_cantidad_kg_nueva in  number,
    p_especie_id_nueva  in  number,
    p_mensaje           out varchar2
)
is
    v_faena_id      number;
    v_especie_id    number;
    v_cantidad_kg   number;
    v_fecha_hora    capturas.fecha_hora%type;
    v_id            number;
    v_cuenca_id     number;
    v_maximo        number;
begin
    savepoint sp_actualiza_captura;

    -- Bloquea primero la faena y luego la captura, en el mismo orden que los
    -- demás procedimientos, para evitar interbloqueos
    select max(faena_id) into v_faena_id from capturas where id = p_captura_id;

    if v_faena_id is null then
        raise_application_error(-20001, 'La captura ' || nvl(to_char(p_captura_id), 'NULL') || ' no existe.');
    end if;

    select id into v_id from faenas where id = v_faena_id for update;

    begin
        select especie_id, cantidad_kg, fecha_hora into v_especie_id, v_cantidad_kg, v_fecha_hora
        from capturas
        where id = p_captura_id
        for update;
    exception
        when no_data_found then
            raise_application_error(-20001, 'La captura ' || p_captura_id || ' no existe.');
    end;

    if p_cantidad_kg_nueva is null and p_especie_id_nueva is null then
        raise_application_error(-20001, 'No se indicó ningún cambio.');
    end if;

    if p_cantidad_kg_nueva <= 0 then
        raise_application_error(-20001, 'La cantidad debe ser mayor que cero.');
    end if;

    if p_cantidad_kg_nueva > v_cantidad_kg then
        -- El máximo incluye el peso que ya ocupa esta captura
        v_maximo := f_calcula_capacidad_disponible(v_faena_id) + v_cantidad_kg;

        if p_cantidad_kg_nueva > v_maximo then
            raise_application_error(-20001, 'Capacidad de carga: esta captura puede pesar máximo '
                || to_char(v_maximo, 'FM999990.00') || ' kg.');
        end if;
    end if;

    if p_especie_id_nueva <> v_especie_id then
        v_cuenca_id := f_cuenca_de_faena(v_faena_id);

        if not f_especie_en_cuenca(p_especie_id_nueva, v_cuenca_id) then
            raise_application_error(-20001, 'Especie por cuenca: la especie ' || p_especie_id_nueva
                || ' no está registrada en la cuenca de la faena.');
        end if;

        if f_esta_en_veda(p_especie_id_nueva, v_cuenca_id, cast(v_fecha_hora as date)) then
            raise_application_error(-20001, 'Veda vigente: la especie ' || p_especie_id_nueva || ' está en veda el '
                || to_char(v_fecha_hora, 'YYYY-MM-DD') || '.');
        end if;
    end if;

    update capturas
    set cantidad_kg = coalesce(p_cantidad_kg_nueva, cantidad_kg),
        especie_id  = coalesce(p_especie_id_nueva, especie_id)
    where id = p_captura_id;

    p_mensaje := 'Captura ' || p_captura_id || ' actualizada.';
exception
    when others then
        rollback to savepoint sp_actualiza_captura;
        p_mensaje := case
            when sqlcode = -20001 then 'Rechazado. ' || f_texto_error(sqlerrm)
            when sqlcode = -1 then 'Rechazado. La corrección duplicaría otra captura.'
            else 'Error inesperado: ' || f_texto_error(sqlerrm)
        end;
end p_actualiza_captura;
/


-- -----------------------------------------------------------------------------
-- 6. p_elimina_captura: borrar en una faena abierta
-- No hay totales que restaurar: la capacidad disponible se calcula y vuelve sola
-- a su valor anterior. El borrado queda en la auditoría.
-- -----------------------------------------------------------------------------
create or replace procedure p_elimina_captura(
    p_captura_id    in  number,
    p_mensaje       out varchar2
)
is
    v_faena_id      number;
    v_id            number;
    v_antes         number;
    v_despues       number;
begin
    savepoint sp_elimina_captura;

    select max(faena_id) into v_faena_id from capturas where id = p_captura_id;

    if v_faena_id is null then
        raise_application_error(-20001, 'La captura ' || nvl(to_char(p_captura_id), 'NULL') || ' no existe.');
    end if;

    select id into v_id from faenas where id = v_faena_id for update;

    begin
        select id into v_id
        from capturas
        where id = p_captura_id
        for update;
    exception
        when no_data_found then
            raise_application_error(-20001, 'La captura ' || p_captura_id || ' no existe.');
    end;

    if f_faena_cerrada(v_faena_id) then
        raise_application_error(-20001, 'Faena cerrada: la faena ' || v_faena_id
            || ' está cerrada. Corrija la captura con p_actualiza_captura.');
    end if;

    v_antes := f_calcula_capacidad_disponible(v_faena_id);

    delete from capturas where id = p_captura_id;

    v_despues := f_calcula_capacidad_disponible(v_faena_id);

    p_mensaje := 'Captura ' || p_captura_id || ' eliminada. Capacidad disponible: de '
                 || to_char(v_antes, 'FM999990.00') || ' a ' || to_char(v_despues, 'FM999990.00') || ' kg.';
exception
    when others then
        rollback to savepoint sp_elimina_captura;
        p_mensaje := case
            when sqlcode = -20001 then 'Rechazado. ' || f_texto_error(sqlerrm)
            else 'Error inesperado: ' || f_texto_error(sqlerrm)
        end;
end p_elimina_captura;
/


-- Errores de compilación. Resultado esperado: 0 filas
select name, type, line, position, text
from user_errors
order by name, type, sequence;
