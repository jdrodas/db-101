-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Oracle AI Database 26ai Free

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
-- Organización: un trigger de validación por tabla y uno de auditoría.
--
-- Tabla mutante: en Oracle un trigger por fila no puede consultar la tabla que lo
-- disparó (error ORA-04091). Las validaciones usan triggers compuestos
-- (compound trigger), con dos momentos en un mismo trigger:
--      after each row     guarda en una colección los datos de cada fila
--      after statement    cuando la sentencia terminó, recorre la colección y
--                         valida; aquí sí se puede consultar la tabla
-- La colección vive solo mientras se ejecuta la sentencia.
--
--      inserting, updating, deleting   operación que disparó el trigger
--      :old    fila antes del cambio. En un insert sus columnas son NULL
--      :new    fila después del cambio. En un delete sus columnas son NULL
--
-- raise_application_error cancela la sentencia completa.
--
-- "select ... for update" bloquea la fila de la faena, la embarcación o el
-- pescador hasta terminar la transacción. Así dos sesiones simultáneas no pueden
-- ocupar el mismo cupo: la segunda espera y después ve lo que la primera
-- confirmó.
--
-- Los mensajes identifican los datos como los reconoce el negocio: la especie por
-- su nombre común, la embarcación por su matrícula y la faena por la matrícula y
-- la fecha de salida. El pescador no tiene nombre en el modelo: se indica su
-- número y su municipio.
--
-- Cada bloque termina con una línea que contiene solo "/". La última consulta
-- muestra los errores de compilación.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 0. Funciones para redactar los mensajes
-- -----------------------------------------------------------------------------

create or replace function f_nombre_especie(p_especie_id number)
return varchar2
is
    v_nombre especies.nombre_comun%type;
begin
    select max(nombre_comun) into v_nombre from especies where id = p_especie_id;
    return nvl(v_nombre, 'desconocida');
end;
/


create or replace function f_matricula(p_embarcacion_id number)
return varchar2
is
    v_matricula embarcaciones.matricula%type;
begin
    select max(matricula) into v_matricula from embarcaciones where id = p_embarcacion_id;
    return nvl(v_matricula, 'desconocida');
end;
/


-- Ejemplo: faena de STA-002 del 2026-04-15 05:00
-- Recibe los datos como parámetros, sin consultar faenas, para poder usarla
-- también con una fila que se está borrando.
create or replace function f_describe_faena(p_embarcacion_id number, p_fecha_salida timestamp)
return varchar2
is
begin
    return 'faena de ' || f_matricula(p_embarcacion_id) || ' del '
           || to_char(p_fecha_salida, 'YYYY-MM-DD HH24:MI');
end;
/


-- Ejemplo: 20 (de Magangué)
create or replace function f_describe_pescador(p_pescador_id number)
return varchar2
is
    v_municipio municipios.nombre%type;
begin
    select max(m.nombre) into v_municipio
    from pescadores p
        join municipios m on m.id = p.municipio_id
    where p.id = p_pescador_id;

    return p_pescador_id || ' (de ' || v_municipio || ')';
end;
/


-- -----------------------------------------------------------------------------
-- 1. Validaciones sobre capturas
--      - Faena cerrada: no admite capturas nuevas ni borrados; solo corregir
--        el peso o la especie
--      - Especie por cuenca y veda vigente
--      - Período de la faena: la captura ocurre entre la salida y el retorno
--      - Capacidad de carga de la embarcación
-- -----------------------------------------------------------------------------

create or replace trigger tr_captura_reglas
    for insert or update or delete on capturas
    compound trigger

    type t_cambio is record (
        operacion           varchar2(1),
        faena_anterior      capturas.faena_id%type,
        faena_id            capturas.faena_id%type,
        especie_id          capturas.especie_id%type,
        cantidad_kg         capturas.cantidad_kg%type,
        fecha_hora          capturas.fecha_hora%type,
        cambia_otros_datos  boolean,
        revisa_especie      boolean,
        revisa_periodo      boolean,
        revisa_capacidad    boolean
    );
    type t_cambios is table of t_cambio index by pls_integer;
    v_cambios t_cambios;

    after each row is
        v_cambio t_cambio;
    begin
        v_cambio.operacion := case when inserting then 'I' when updating then 'U' else 'D' end;
        v_cambio.faena_anterior := :old.faena_id;
        v_cambio.faena_id := :new.faena_id;
        v_cambio.especie_id := :new.especie_id;
        v_cambio.cantidad_kg := :new.cantidad_kg;
        v_cambio.fecha_hora := :new.fecha_hora;

        if updating then
            -- Datos distintos del peso y la especie
            v_cambio.cambia_otros_datos := not (
                    :new.id = :old.id
                and :new.faena_id = :old.faena_id
                and :new.pescador_id = :old.pescador_id
                and :new.metodo_id = :old.metodo_id
                and :new.fecha_hora = :old.fecha_hora
                and (:new.observaciones = :old.observaciones
                     or (:new.observaciones is null and :old.observaciones is null)));
        end if;

        -- Un update solo vuelve a revisar las reglas que dependen de lo que cambió
        v_cambio.revisa_especie := inserting
            or :new.faena_id <> :old.faena_id
            or :new.especie_id <> :old.especie_id
            or :new.fecha_hora <> :old.fecha_hora;
        v_cambio.revisa_periodo := inserting
            or :new.faena_id <> :old.faena_id
            or :new.fecha_hora <> :old.fecha_hora;
        -- Reducir el peso siempre se permite
        v_cambio.revisa_capacidad := inserting
            or :new.faena_id <> :old.faena_id
            or :new.cantidad_kg > :old.cantidad_kg;

        v_cambios(v_cambios.count + 1) := v_cambio;
    end after each row;

    after statement is
        v_cambio        t_cambio;
        v_embarcacion   faenas.embarcacion_id%type;
        v_salida        faenas.fecha_salida%type;
        v_retorno       faenas.fecha_retorno%type;
        v_cuenca_id     number;
        v_faena         varchar2(100 char);

        -- Bloquea la faena y obtiene sus datos
        procedure bloquea_faena(p_faena_id number) is
        begin
            select embarcacion_id, fecha_salida, fecha_retorno
            into v_embarcacion, v_salida, v_retorno
            from faenas
            where id = p_faena_id
            for update;

            v_faena := f_describe_faena(v_embarcacion, v_salida);
        end;
    begin
        for i in 1 .. v_cambios.count loop
            v_cambio := v_cambios(i);

            -- Faena cerrada: revisa la faena de origen (update y delete)
            if v_cambio.operacion <> 'I' then
                bloquea_faena(v_cambio.faena_anterior);

                if v_cambio.operacion = 'D' and v_retorno is not null then
                    raise_application_error(-20001, 'Faena cerrada: la ' || v_faena
                        || ' está cerrada; no se pueden borrar sus capturas.');
                end if;

                if v_cambio.operacion = 'U' and v_cambio.cambia_otros_datos
                   and (v_retorno is not null or f_faena_cerrada(v_cambio.faena_id)) then
                    raise_application_error(-20001, 'Faena cerrada: la ' || v_faena
                        || ' está cerrada; solo se puede corregir el peso o la especie.');
                end if;
            end if;

            continue when v_cambio.operacion = 'D';

            bloquea_faena(v_cambio.faena_id);

            -- Faena cerrada: no admite capturas nuevas
            if v_cambio.operacion = 'I' and v_retorno is not null then
                raise_application_error(-20001, 'Faena cerrada: la ' || v_faena
                    || ' está cerrada; no admite nuevas capturas.');
            end if;

            -- Especie por cuenca y veda
            if v_cambio.revisa_especie then
                v_cuenca_id := f_cuenca_de_faena(v_cambio.faena_id);

                if not f_especie_en_cuenca(v_cambio.especie_id, v_cuenca_id) then
                    raise_application_error(-20001, 'Especie por cuenca: la especie '
                        || f_nombre_especie(v_cambio.especie_id)
                        || ' no está registrada en la cuenca de la ' || v_faena || '.');
                end if;

                if f_esta_en_veda(v_cambio.especie_id, v_cuenca_id, cast(v_cambio.fecha_hora as date)) then
                    raise_application_error(-20001, 'Veda vigente: la especie '
                        || f_nombre_especie(v_cambio.especie_id) || ' está en veda el '
                        || to_char(v_cambio.fecha_hora, 'YYYY-MM-DD')
                        || ' en la cuenca de la ' || v_faena || '.');
                end if;
            end if;

            -- Período: la captura ocurre durante la faena
            if v_cambio.revisa_periodo
               and (v_cambio.fecha_hora < v_salida or v_cambio.fecha_hora > v_retorno) then
                raise_application_error(-20001, 'Período de la faena: la fecha '
                    || to_char(v_cambio.fecha_hora, 'YYYY-MM-DD HH24:MI')
                    || ' está por fuera de la ' || v_faena || '.');
            end if;

            -- Capacidad de carga
            if v_cambio.revisa_capacidad
               and f_calcula_capacidad_disponible(v_cambio.faena_id) < 0 then
                raise_application_error(-20001, 'Capacidad de carga: con '
                    || to_char(v_cambio.cantidad_kg, 'FM999990.00')
                    || ' kg se supera la capacidad de carga de la ' || v_faena || '.');
            end if;
        end loop;
    end after statement;
end tr_captura_reglas;
/


-- -----------------------------------------------------------------------------
-- 2. Validaciones sobre faenas
--      - Faena cerrada: no se modifica, no se reabre y no se borra
--      - Embarcación y pescadores sin otra faena en el mismo período
--      - Para cerrar: tripulación y capturas dentro del período
--      - Al cambiar embarcación o municipio: capacidades, especies y vedas
-- Una faena nace abierta, se le registran capturas y se cierra. Una vez cerrada
-- no se modifica ni se borra.
-- -----------------------------------------------------------------------------

create or replace trigger tr_faena_reglas
    for insert or update or delete on faenas
    compound trigger

    type t_cambio is record (
        operacion           varchar2(1),
        anterior            faenas%rowtype,
        nueva               faenas%rowtype
    );
    type t_cambios is table of t_cambio index by pls_integer;
    v_cambios t_cambios;

    after each row is
        v_cambio t_cambio;
    begin
        v_cambio.operacion := case when inserting then 'I' when updating then 'U' else 'D' end;
        v_cambio.anterior.id := :old.id;
        v_cambio.anterior.embarcacion_id := :old.embarcacion_id;
        v_cambio.anterior.municipio_id := :old.municipio_id;
        v_cambio.anterior.fecha_salida := :old.fecha_salida;
        v_cambio.anterior.fecha_retorno := :old.fecha_retorno;
        v_cambio.nueva.id := :new.id;
        v_cambio.nueva.embarcacion_id := :new.embarcacion_id;
        v_cambio.nueva.municipio_id := :new.municipio_id;
        v_cambio.nueva.fecha_salida := :new.fecha_salida;
        v_cambio.nueva.fecha_retorno := :new.fecha_retorno;
        v_cambios(v_cambios.count + 1) := v_cambio;
    end after each row;

    after statement is
        o                   faenas%rowtype;
        n                   faenas%rowtype;
        v_operacion         varchar2(1);
        v_faena             varchar2(100 char);
        v_id                number;
        v_total             number;
        v_pescador_id       number;
        v_cuenca_id         number;
    begin
        for i in 1 .. v_cambios.count loop
            v_operacion := v_cambios(i).operacion;
            o := v_cambios(i).anterior;
            n := v_cambios(i).nueva;
            v_faena := f_describe_faena(nvl(o.embarcacion_id, n.embarcacion_id),
                                        nvl(o.fecha_salida, n.fecha_salida));

            -- Faena cerrada: no se borra
            if v_operacion = 'D' then
                if o.fecha_retorno is not null then
                    raise_application_error(-20001, 'Faena cerrada: la ' || v_faena
                        || ' está cerrada; no se puede borrar.');
                end if;
                continue;
            end if;

            -- Faena cerrada: no se modifica (ni se reabre)
            if v_operacion = 'U' and o.fecha_retorno is not null then
                if not (n.id = o.id
                        and n.embarcacion_id = o.embarcacion_id
                        and n.municipio_id = o.municipio_id
                        and n.fecha_salida = o.fecha_salida
                        and n.fecha_retorno is not null
                        and n.fecha_retorno = o.fecha_retorno) then
                    raise_application_error(-20001, 'Faena cerrada: la ' || v_faena
                        || ' está cerrada; no se puede modificar ni reabrir.');
                end if;
            end if;

            if v_operacion = 'I' and n.fecha_retorno is not null then
                raise_application_error(-20001,
                    'Faena cerrada: no se registra una faena ya cerrada; se abre y se cierra al regresar.');
            end if;

            -- Embarcación ocupada: no está en otra faena en el mismo período
            select id into v_id from embarcaciones where id = n.embarcacion_id for update;

            if f_embarcacion_tiene_solape(n.embarcacion_id, n.fecha_salida, n.fecha_retorno, n.id) then
                raise_application_error(-20001, 'Embarcación ocupada: la embarcación '
                    || f_matricula(n.embarcacion_id) || ' ya está en otra faena en ese período.');
            end if;

            -- Una faena nueva no tiene todavía tripulación ni capturas
            continue when v_operacion = 'I';

            -- Tripulación requerida: no se cierra una faena sin pescadores
            if n.fecha_retorno is not null then
                select count(*) into v_total from faenas_pescadores where faena_id = n.id;

                if v_total = 0 then
                    raise_application_error(-20001, 'Tripulación requerida: la ' || v_faena
                        || ' no tiene pescadores; no se puede cerrar.');
                end if;
            end if;

            -- Período y pescadores ocupados: cambian las fechas
            if n.fecha_salida <> o.fecha_salida
               or n.fecha_retorno <> o.fecha_retorno
               or (n.fecha_retorno is null and o.fecha_retorno is not null)
               or (n.fecha_retorno is not null and o.fecha_retorno is null) then

                select count(*) into v_total
                from capturas
                where faena_id = n.id
                  and (fecha_hora < n.fecha_salida or fecha_hora > n.fecha_retorno);

                if v_total > 0 then
                    raise_application_error(-20001, 'Período de la faena: la ' || v_faena
                        || ' tiene capturas por fuera del nuevo período.');
                end if;

                -- Bloquea a todos los pescadores de la faena
                for p in (
                    select id
                    from pescadores
                    where id in (select pescador_id from faenas_pescadores where faena_id = n.id)
                    order by id
                    for update
                ) loop
                    null;
                end loop;

                select min(pescador_id) into v_pescador_id
                from faenas_pescadores
                where faena_id = n.id
                  and f_pescador_tiene_solape(pescador_id, n.fecha_salida, n.fecha_retorno, n.id);

                if v_pescador_id is not null then
                    raise_application_error(-20001, 'Pescador ocupado: el pescador '
                        || f_describe_pescador(v_pescador_id)
                        || ' ya está en otra faena en ese período.');
                end if;
            end if;

            -- Capacidades: cambia la embarcación
            if n.embarcacion_id <> o.embarcacion_id then
                if f_calcula_cupos_disponibles(n.id) < 0 then
                    raise_application_error(-20001, 'Capacidad de personas: la tripulación de la '
                        || v_faena || ' no cabe en la embarcación '
                        || f_matricula(n.embarcacion_id) || '.');
                end if;

                if f_calcula_capacidad_disponible(n.id) < 0 then
                    raise_application_error(-20001, 'Capacidad de carga: la carga de la '
                        || v_faena || ' no cabe en la embarcación '
                        || f_matricula(n.embarcacion_id) || '.');
                end if;
            end if;

            -- Especie por cuenca y veda: cambia el municipio y con él la cuenca
            if n.municipio_id <> o.municipio_id then
                v_cuenca_id := f_cuenca_de_faena(n.id);

                select count(*) into v_total
                from capturas
                where faena_id = n.id
                  and not f_especie_en_cuenca(especie_id, v_cuenca_id);

                if v_total > 0 then
                    raise_application_error(-20001, 'Especie por cuenca: la ' || v_faena
                        || ' tiene especies que no están en la nueva cuenca.');
                end if;

                select count(*) into v_total
                from capturas
                where faena_id = n.id
                  and f_esta_en_veda(especie_id, v_cuenca_id, cast(fecha_hora as date));

                if v_total > 0 then
                    raise_application_error(-20001, 'Veda vigente: la ' || v_faena
                        || ' tiene especies en veda en la nueva cuenca.');
                end if;
            end if;
        end loop;
    end after statement;
end tr_faena_reglas;
/


-- -----------------------------------------------------------------------------
-- 3. Validaciones sobre la tripulación
--      - Faena cerrada: no cambia su tripulación
--      - Capacidad de personas de la embarcación
--      - Pescador sin otra faena en el mismo período
-- -----------------------------------------------------------------------------

create or replace trigger tr_tripulacion_reglas
    for insert or update or delete on faenas_pescadores
    compound trigger

    type t_cambio is record (
        operacion           varchar2(1),
        faena_anterior      faenas_pescadores.faena_id%type,
        faena_id            faenas_pescadores.faena_id%type,
        pescador_id         faenas_pescadores.pescador_id%type
    );
    type t_cambios is table of t_cambio index by pls_integer;
    v_cambios t_cambios;

    after each row is
        v_cambio t_cambio;
    begin
        -- Una actualización que no cambia nada no se revisa
        if not (updating and :new.faena_id = :old.faena_id and :new.pescador_id = :old.pescador_id) then
            v_cambio.operacion := case when inserting then 'I' when updating then 'U' else 'D' end;
            v_cambio.faena_anterior := :old.faena_id;
            v_cambio.faena_id := :new.faena_id;
            v_cambio.pescador_id := :new.pescador_id;
            v_cambios(v_cambios.count + 1) := v_cambio;
        end if;
    end after each row;

    after statement is
        v_cambio        t_cambio;
        v_embarcacion   faenas.embarcacion_id%type;
        v_salida        faenas.fecha_salida%type;
        v_retorno       faenas.fecha_retorno%type;
        v_faena         varchar2(100 char);
        v_id            number;

        procedure bloquea_faena(p_faena_id number) is
        begin
            select embarcacion_id, fecha_salida, fecha_retorno
            into v_embarcacion, v_salida, v_retorno
            from faenas
            where id = p_faena_id
            for update;

            v_faena := f_describe_faena(v_embarcacion, v_salida);

            -- Faena cerrada: ni se agrega ni se retira a nadie
            if v_retorno is not null then
                raise_application_error(-20001, 'Faena cerrada: la ' || v_faena
                    || ' está cerrada; no cambia su tripulación.');
            end if;
        end;
    begin
        for i in 1 .. v_cambios.count loop
            v_cambio := v_cambios(i);

            if v_cambio.operacion <> 'I' then
                bloquea_faena(v_cambio.faena_anterior);
            end if;

            continue when v_cambio.operacion = 'D';

            bloquea_faena(v_cambio.faena_id);

            -- Capacidad de personas. La sentencia ya terminó: el conteo incluye a
            -- todos los pescadores que ella agregó.
            if f_calcula_cupos_disponibles(v_cambio.faena_id) < 0 then
                raise_application_error(-20001, 'Capacidad de personas: la ' || v_faena
                    || ' no tiene cupo para toda la tripulación que se quiere registrar.');
            end if;

            -- Pescador ocupado: no está en otra faena en el mismo período
            select id into v_id from pescadores where id = v_cambio.pescador_id for update;

            if f_pescador_tiene_solape(v_cambio.pescador_id, v_salida, v_retorno, v_cambio.faena_id) then
                raise_application_error(-20001, 'Pescador ocupado: el pescador '
                    || f_describe_pescador(v_cambio.pescador_id)
                    || ' ya está en otra faena en ese período.');
            end if;
        end loop;
    end after statement;
end tr_tripulacion_reglas;
/


-- -----------------------------------------------------------------------------
-- 4. Auditoría de capturas
-- No consulta capturas, así que basta un trigger por fila.
-- modificado_en y usuario_bd toman sus valores por defecto.
-- -----------------------------------------------------------------------------

create or replace trigger tr_captura_auditoria
    after insert or update or delete on capturas
    for each row
declare
    v_operacion auditoria_capturas.operacion%type;
begin
    -- Una actualización que no cambia nada no se registra
    if updating
       and :new.id = :old.id
       and :new.faena_id = :old.faena_id
       and :new.pescador_id = :old.pescador_id
       and :new.especie_id = :old.especie_id
       and :new.metodo_id = :old.metodo_id
       and :new.cantidad_kg = :old.cantidad_kg
       and :new.fecha_hora = :old.fecha_hora
       and (:new.observaciones = :old.observaciones
            or (:new.observaciones is null and :old.observaciones is null)) then
        return;
    end if;

    v_operacion := case when inserting then 'INSERT' when updating then 'UPDATE' else 'DELETE' end;

    insert into auditoria_capturas (
        captura_id, operacion, faena_id, pescador_id, metodo_id, fecha_hora, observaciones,
        especie_id_anterior, especie_id_nueva, cantidad_kg_anterior, cantidad_kg_nueva)
    values (
        coalesce(:new.id, :old.id),
        v_operacion,
        coalesce(:new.faena_id, :old.faena_id),
        coalesce(:new.pescador_id, :old.pescador_id),
        coalesce(:new.metodo_id, :old.metodo_id),
        coalesce(:new.fecha_hora, :old.fecha_hora),
        case when v_operacion = 'DELETE' then :old.observaciones else :new.observaciones end,
        :old.especie_id, :new.especie_id, :old.cantidad_kg, :new.cantidad_kg);
end;
/


-- Errores de compilación. Resultado esperado: 0 filas
select name, type, line, position, text
from user_errors
order by name, type, sequence;
