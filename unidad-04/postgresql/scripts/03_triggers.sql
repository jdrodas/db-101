-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 4: Lógica almacenada
-- Archivo: 03_triggers.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Ejecutar 00_schema.sql, 01_seed.sql y 02_functions.sql de esta unidad.

-- Propósito:
-- Hacer cumplir las reglas del negocio y auditar las capturas, sin importar si
-- el cambio llega por un procedimiento o por una sentencia directa.
--
-- Organización: un trigger de validación por tabla y uno de auditoría. Agrupar
-- por tabla reúne en un solo lugar todo lo que se revisa al escribir en ella, a
-- cambio de funciones con varias responsabilidades. El README de la unidad
-- compara este enfoque con el de un trigger por validación.
--
-- Todos son triggers AFTER por fila: la fila ya está escrita cuando se revisa la
-- regla. Si no se cumple, raise exception cancela la sentencia completa.
--
--      TG_OP   operación que disparó el trigger: INSERT, UPDATE o DELETE
--      OLD     fila antes del cambio (UPDATE y DELETE)
--      NEW     fila después del cambio (INSERT y UPDATE)
--
-- En un trigger AFTER el valor retornado se ignora, por eso retornan NULL.
--
-- "select ... for no key update" bloquea la fila de la faena, la embarcación o
-- el pescador hasta terminar la transacción. Así dos sesiones simultáneas no
-- pueden ocupar el mismo cupo: la segunda espera y revisa con los datos de la
-- primera.
--
-- Un UPDATE solo vuelve a revisar las reglas que dependen de lo que cambió.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Validaciones sobre capturas
--      - Faena cerrada: no admite capturas nuevas ni borrados; solo corregir
--        el peso o la especie
--      - Especie por cuenca y veda vigente
--      - Período de la faena: la captura ocurre entre la salida y el retorno
--      - Capacidad de carga de la embarcación
-- -----------------------------------------------------------------------------

create or replace function ft_captura_reglas()
returns trigger
language plpgsql
as $$
declare
    v_faena         faenas%rowtype;
    v_cuenca_id     integer;
    v_cambia_faena  boolean;
begin
    -- Faena cerrada: no se borran sus capturas
    if tg_op = 'DELETE' then
        select * into v_faena from faenas where id = old.faena_id for no key update;

        if v_faena.fecha_retorno is not null then
            raise exception 'Faena cerrada: la faena % está cerrada; no se pueden borrar sus capturas.',
                old.faena_id;
        end if;

        return null;
    end if;

    -- Faena cerrada: solo se corrige el peso o la especie.
    -- Se revisan la faena de origen y la de destino.
    if tg_op = 'UPDATE' then
        perform 1 from faenas where id in (old.faena_id, new.faena_id) order by id for no key update;

        if (f_faena_cerrada(old.faena_id) or f_faena_cerrada(new.faena_id))
           and (new.id, new.faena_id, new.pescador_id, new.metodo_id, new.fecha_hora, new.observaciones)
               is distinct from
               (old.id, old.faena_id, old.pescador_id, old.metodo_id, old.fecha_hora, old.observaciones)
        then
            raise exception 'Faena cerrada: la faena % está cerrada; solo se puede corregir el peso o la especie.',
                old.faena_id;
        end if;
    end if;

    select * into v_faena from faenas where id = new.faena_id for no key update;

    -- Faena cerrada: no admite capturas nuevas
    if tg_op = 'INSERT' and v_faena.fecha_retorno is not null then
        raise exception 'Faena cerrada: la faena % está cerrada; no admite nuevas capturas.', new.faena_id;
    end if;

    v_cambia_faena := tg_op = 'INSERT';
    if tg_op = 'UPDATE' then
        v_cambia_faena := new.faena_id <> old.faena_id;
    end if;

    -- Especie por cuenca y veda: dependen de la especie, la cuenca y la fecha
    if v_cambia_faena
       or new.especie_id is distinct from old.especie_id
       or new.fecha_hora is distinct from old.fecha_hora
    then
        v_cuenca_id := f_cuenca_de_faena(new.faena_id);

        if not f_especie_en_cuenca(new.especie_id, v_cuenca_id) then
            raise exception 'Especie por cuenca: la especie % no está registrada en la cuenca de la faena %.',
                new.especie_id, new.faena_id;
        end if;

        if f_esta_en_veda(new.especie_id, v_cuenca_id, cast(new.fecha_hora as date)) then
            raise exception 'Veda vigente: la especie % está en veda el % en la cuenca de la faena %.',
                new.especie_id, cast(new.fecha_hora as date), new.faena_id;
        end if;
    end if;

    -- Período: la captura ocurre durante la faena
    if v_cambia_faena or new.fecha_hora is distinct from old.fecha_hora then
        if new.fecha_hora < v_faena.fecha_salida or new.fecha_hora > v_faena.fecha_retorno then
            raise exception 'Período de la faena: la fecha % está por fuera de la faena %.',
                new.fecha_hora, new.faena_id;
        end if;
    end if;

    -- Capacidad de carga. Solo si se agrega peso a la faena; reducirlo
    -- siempre se permite.
    if v_cambia_faena or new.cantidad_kg > old.cantidad_kg then
        if f_calcula_capacidad_disponible(new.faena_id) < 0 then
            raise exception 'Capacidad de carga: con % kg se supera la capacidad de carga de la faena %.',
                new.cantidad_kg, new.faena_id;
        end if;
    end if;

    return null;
end;
$$;

create trigger tr_captura_reglas
    after insert or update or delete on capturas
    for each row
    execute function ft_captura_reglas();


-- -----------------------------------------------------------------------------
-- 2. Validaciones sobre faenas
--      - Faena cerrada: no se modifica, no se reabre y no se borra
--      - Embarcación y pescadores sin otra faena en el mismo período
--      - Para cerrar: tripulación y capturas dentro del período
--      - Al cambiar embarcación o municipio: capacidades, especies y vedas
-- Una faena nace abierta, se le registran capturas y se cierra. Una vez cerrada
-- no se modifica ni se borra.
-- -----------------------------------------------------------------------------

create or replace function ft_faena_reglas()
returns trigger
language plpgsql
as $$
declare
    v_pescador_id   integer;
    v_cuenca_id     integer;
begin
    -- Faena cerrada: no se borra ni se modifica (ni se reabre)
    if tg_op = 'DELETE' then
        if old.fecha_retorno is not null then
            raise exception 'Faena cerrada: la faena % está cerrada; no se puede borrar.', old.id;
        end if;
        return null;
    end if;

    if tg_op = 'UPDATE' then
        if old.fecha_retorno is not null and new is distinct from old then
            raise exception 'Faena cerrada: la faena % está cerrada; no se puede modificar ni reabrir.', old.id;
        end if;
    end if;

    if tg_op = 'INSERT' and new.fecha_retorno is not null then
        raise exception 'Faena cerrada: no se registra una faena ya cerrada; se abre y se cierra al regresar.';
    end if;

    -- Embarcación ocupada: no está en otra faena en el mismo período
    perform 1 from embarcaciones where id = new.embarcacion_id for no key update;

    if f_embarcacion_tiene_solape(new.embarcacion_id, new.fecha_salida, new.fecha_retorno, new.id) then
        raise exception 'Embarcación ocupada: la embarcación % ya está en otra faena en ese período.',
            new.embarcacion_id;
    end if;

    -- Una faena nueva no tiene todavía tripulación ni capturas
    if tg_op = 'INSERT' then
        return null;
    end if;

    -- Tripulación requerida: no se cierra una faena sin pescadores
    if new.fecha_retorno is not null
       and not exists (select 1 from faenas_pescadores where faena_id = new.id)
    then
        raise exception 'Tripulación requerida: la faena % no tiene pescadores; no se puede cerrar.', new.id;
    end if;

    -- Período y pescadores ocupados: cambian las fechas
    if (new.fecha_salida, new.fecha_retorno) is distinct from (old.fecha_salida, old.fecha_retorno) then
        if exists (
            select 1
            from capturas
            where faena_id = new.id
              and (fecha_hora < new.fecha_salida or fecha_hora > new.fecha_retorno)
        ) then
            raise exception 'Período de la faena: la faena % tiene capturas por fuera del nuevo período.', new.id;
        end if;

        for v_pescador_id in
            select pescador_id from faenas_pescadores where faena_id = new.id order by pescador_id
        loop
            perform 1 from pescadores where id = v_pescador_id for no key update;

            if f_pescador_tiene_solape(v_pescador_id, new.fecha_salida, new.fecha_retorno, new.id) then
                raise exception 'Pescador ocupado: el pescador % ya está en otra faena en ese período.',
                    v_pescador_id;
            end if;
        end loop;
    end if;

    -- Capacidades: cambia la embarcación
    if new.embarcacion_id <> old.embarcacion_id then
        if f_calcula_cupos_disponibles(new.id) < 0 then
            raise exception 'Capacidad de personas: la tripulación de la faena % no cabe en la embarcación.', new.id;
        end if;

        if f_calcula_capacidad_disponible(new.id) < 0 then
            raise exception 'Capacidad de carga: la carga de la faena % no cabe en la embarcación.', new.id;
        end if;
    end if;

    -- Especie por cuenca y veda: cambia el municipio y con él la cuenca
    if new.municipio_id <> old.municipio_id then
        v_cuenca_id := f_cuenca_de_faena(new.id);

        if exists (
            select 1 from capturas
            where faena_id = new.id
              and not f_especie_en_cuenca(especie_id, v_cuenca_id)
        ) then
            raise exception 'Especie por cuenca: la faena % tiene especies que no están en la nueva cuenca.', new.id;
        end if;

        if exists (
            select 1 from capturas
            where faena_id = new.id
              and f_esta_en_veda(especie_id, v_cuenca_id, cast(fecha_hora as date))
        ) then
            raise exception 'Veda vigente: la faena % tiene especies en veda en la nueva cuenca.', new.id;
        end if;
    end if;

    return null;
end;
$$;

create trigger tr_faena_reglas
    after insert or update or delete on faenas
    for each row
    execute function ft_faena_reglas();


-- -----------------------------------------------------------------------------
-- 3. Validaciones sobre la tripulación
--      - Faena cerrada: no cambia su tripulación
--      - Capacidad de personas de la embarcación
--      - Pescador sin otra faena en el mismo período
-- -----------------------------------------------------------------------------

create or replace function ft_tripulacion_reglas()
returns trigger
language plpgsql
as $$
declare
    v_faena faenas%rowtype;
begin
    if tg_op = 'UPDATE' then
        if new is not distinct from old then
            return null;
        end if;
    end if;

    -- Faena cerrada: no se retira a nadie de una faena cerrada
    if tg_op in ('UPDATE', 'DELETE') then
        select * into v_faena from faenas where id = old.faena_id for no key update;

        if v_faena.fecha_retorno is not null then
            raise exception 'Faena cerrada: la faena % está cerrada; no cambia su tripulación.', old.faena_id;
        end if;
    end if;

    if tg_op = 'DELETE' then
        return null;
    end if;

    select * into v_faena from faenas where id = new.faena_id for no key update;

    -- Faena cerrada: ni se agrega
    if v_faena.fecha_retorno is not null then
        raise exception 'Faena cerrada: la faena % está cerrada; no cambia su tripulación.', new.faena_id;
    end if;

    -- Capacidad de personas
    if f_calcula_cupos_disponibles(new.faena_id) < 0 then
        raise exception 'Capacidad de personas: la faena % no tiene cupo para el pescador %.',
            new.faena_id, new.pescador_id;
    end if;

    -- Pescador ocupado: no está en otra faena en el mismo período
    perform 1 from pescadores where id = new.pescador_id for no key update;

    if f_pescador_tiene_solape(new.pescador_id, v_faena.fecha_salida, v_faena.fecha_retorno, new.faena_id) then
        raise exception 'Pescador ocupado: el pescador % ya está en otra faena en ese período.', new.pescador_id;
    end if;

    return null;
end;
$$;

create trigger tr_tripulacion_reglas
    after insert or update or delete on faenas_pescadores
    for each row
    execute function ft_tripulacion_reglas();


-- -----------------------------------------------------------------------------
-- 4. Auditoría de capturas
-- modificado_en y usuario_bd toman sus valores por defecto.
-- -----------------------------------------------------------------------------

create or replace function ft_captura_auditoria()
returns trigger
language plpgsql
as $$
declare
    v_fila  capturas%rowtype;
begin
    if tg_op = 'UPDATE' then
        -- Una actualización que no cambia nada no se registra
        if new is not distinct from old then
            return null;
        end if;
    end if;

    if tg_op = 'DELETE' then
        v_fila := old;
    else
        v_fila := new;
    end if;

    -- En INSERT no hay fila OLD y en DELETE no hay fila NEW: sus columnas son NULL
    insert into auditoria_capturas (
        captura_id, operacion, faena_id, pescador_id, metodo_id, fecha_hora, observaciones,
        especie_id_anterior, especie_id_nueva, cantidad_kg_anterior, cantidad_kg_nueva)
    values (
        v_fila.id, tg_op, v_fila.faena_id, v_fila.pescador_id, v_fila.metodo_id,
        v_fila.fecha_hora, v_fila.observaciones,
        old.especie_id, new.especie_id, old.cantidad_kg, new.cantidad_kg);

    return null;
end;
$$;

create trigger tr_captura_auditoria
    after insert or update or delete on capturas
    for each row
    execute function ft_captura_auditoria();


comment on trigger tr_captura_reglas on capturas is 'Valida faena cerrada, especie por cuenca, veda, período y capacidad de carga.';
comment on trigger tr_faena_reglas on faenas is 'Valida faena cerrada, solapes, tripulación, período, capacidades, especies y vedas.';
comment on trigger tr_tripulacion_reglas on faenas_pescadores is 'Valida faena cerrada, capacidad de personas y pescadores sin otra faena.';
comment on trigger tr_captura_auditoria on capturas is 'Registra cada inserción, corrección y borrado de capturas.';
