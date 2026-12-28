-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

-- Unidad 4: Lógica almacenada
-- Archivo: 03_triggers.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Ejecutar 00_schema.sql, 01_seed.sql y 02_functions.sql de esta unidad.
-- Requiere MariaDB 12.0 o superior: un trigger responde a varios eventos.

-- Propósito:
-- Hacer cumplir las reglas del negocio y auditar las capturas, sin importar si
-- el cambio llega por un procedimiento o por una sentencia directa.
--
-- Organización: un trigger de validación por tabla y uno de auditoría. Agrupar
-- por tabla reúne en un solo lugar todo lo que se revisa al escribir en ella, a
-- cambio de triggers con varias responsabilidades. El README de la unidad
-- compara este enfoque con el de un trigger por validación.
--
-- Los mensajes identifican los datos como los reconoce el negocio: la especie por
-- su nombre común, la embarcación por su matrícula y la faena por la matrícula y
-- la fecha de salida. Los identificadores numéricos pueden variar entre motores.
-- El pescador no tiene nombre en el modelo: se indica su número y su municipio.
--
-- Todos son triggers AFTER por fila: la fila ya está escrita cuando se revisa la
-- regla. Si no se cumple, signal cancela la sentencia completa.
--
--      INSERTING, UPDATING, DELETING   operación que disparó el trigger
--      OLD     fila antes del cambio. En un INSERT sus columnas son NULL
--      NEW     fila después del cambio. En un DELETE sus columnas son NULL
--
-- A diferencia de PostgreSQL, el código va dentro del mismo trigger: no se crea
-- una función aparte.
--
-- "cuerpo: begin ... leave cuerpo" permite terminar el trigger antes del final.
--
-- Concurrencia: MariaDB no permite "for update" en un trigger sobre una tabla que
-- ya usa la sentencia que lo disparó (error 1442). Por eso los triggers leen con
-- "lock in share mode":
--      - ven lo último confirmado y esperan a quien esté modificando esas filas
--      - si dos sesiones ocupan a la vez el mismo cupo o la misma carga, MariaDB
--        rechaza una con un error de interbloqueo (deadlock); basta repetirla
-- Los procedimientos sí bloquean antes con "for update" y la segunda sesión
-- espera su turno.
--
-- Un UPDATE solo vuelve a revisar las reglas que dependen de lo que cambió.
-- <=> compara incluyendo los NULL.
-- =============================================================================

use pesca_db;
set names utf8mb4;

delimiter $$

-- -----------------------------------------------------------------------------
-- 0. Funciones para redactar los mensajes
-- -----------------------------------------------------------------------------

create or replace function f_nombre_especie(p_especie_id int)
returns varchar(200)
reads sql data
comment 'Nombre común de una especie.'
begin
    return coalesce((select nombre_comun from especies where id = p_especie_id), 'desconocida');
end$$


create or replace function f_matricula(p_embarcacion_id int)
returns varchar(50)
reads sql data
comment 'Matrícula de una embarcación.'
begin
    return coalesce((select matricula from embarcaciones where id = p_embarcacion_id), 'desconocida');
end$$


-- Ejemplo: faena de STA-002 del 2026-04-15 05:00
create or replace function f_describe_faena(p_embarcacion_id int, p_fecha_salida datetime)
returns varchar(100)
reads sql data
comment 'Identifica una faena por la matrícula y la fecha de salida.'
begin
    return concat('faena de ', f_matricula(p_embarcacion_id), ' del ',
                  date_format(p_fecha_salida, '%Y-%m-%d %H:%i'));
end$$


-- Ejemplo: 20 (de Magangué)
create or replace function f_describe_pescador(p_pescador_id int)
returns varchar(200)
reads sql data
comment 'Número y municipio base de un pescador.'
begin
    return (
        select concat(p.id, ' (de ', m.nombre, ')')
        from pescadores p
            join municipios m on m.id = p.municipio_id
        where p.id = p_pescador_id
    );
end$$

-- -----------------------------------------------------------------------------
-- 1. Validaciones sobre capturas
--      - Faena cerrada: no admite capturas nuevas ni borrados; solo corregir
--        el peso o la especie
--      - Especie por cuenca y veda vigente
--      - Período de la faena: la captura ocurre entre la salida y el retorno
--      - Capacidad de carga de la embarcación
-- -----------------------------------------------------------------------------

create or replace trigger tr_captura_reglas
    after insert or update or delete on capturas
    for each row
cuerpo: begin
    declare v_salida        datetime;
    declare v_retorno       datetime;
    declare v_cuenca_id     int;
    declare v_cambia_faena  boolean;
    declare v_bloqueo       int;
    declare v_faena         varchar(100);
    declare v_mensaje       varchar(500);

    -- Faena de la captura, para los mensajes
    select f_describe_faena(embarcacion_id, fecha_salida) into v_faena
    from faenas where id = coalesce(new.faena_id, old.faena_id);

    -- Faena cerrada: no se borran sus capturas
    if deleting then
        select fecha_retorno into v_retorno from faenas where id = old.faena_id lock in share mode;

        if v_retorno is not null then
            set v_mensaje = concat('Faena cerrada: la ', v_faena,
                                   ' está cerrada; no se pueden borrar sus capturas.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;

        leave cuerpo;
    end if;

    -- Faena cerrada: solo se corrige el peso o la especie.
    -- Se revisan la faena de origen y la de destino.
    if updating then
        select count(*) into v_bloqueo from faenas
        where id in (old.faena_id, new.faena_id) lock in share mode;

        if (f_faena_cerrada(old.faena_id) or f_faena_cerrada(new.faena_id))
           and not (new.id <=> old.id
                    and new.faena_id <=> old.faena_id
                    and new.pescador_id <=> old.pescador_id
                    and new.metodo_id <=> old.metodo_id
                    and new.fecha_hora <=> old.fecha_hora
                    and new.observaciones <=> old.observaciones)
        then
            set v_mensaje = concat('Faena cerrada: la ', v_faena,
                                   ' está cerrada; solo se puede corregir el peso o la especie.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;
    end if;

    select fecha_salida, fecha_retorno into v_salida, v_retorno
    from faenas where id = new.faena_id lock in share mode;

    -- Faena cerrada: no admite capturas nuevas
    if inserting and v_retorno is not null then
        set v_mensaje = concat('Faena cerrada: la ', v_faena,
                               ' está cerrada; no admite nuevas capturas.');
        signal sqlstate '45000' set message_text = v_mensaje;
    end if;

    -- En un INSERT es verdadero, porque OLD es NULL
    set v_cambia_faena = not (new.faena_id <=> old.faena_id);

    -- Especie por cuenca y veda: dependen de la especie, la cuenca y la fecha
    if v_cambia_faena
       or not (new.especie_id <=> old.especie_id)
       or not (new.fecha_hora <=> old.fecha_hora)
    then
        set v_cuenca_id = f_cuenca_de_faena(new.faena_id);

        if not f_especie_en_cuenca(new.especie_id, v_cuenca_id) then
            set v_mensaje = concat('Especie por cuenca: la especie ', f_nombre_especie(new.especie_id),
                                   ' no está registrada en la cuenca de la ', v_faena, '.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;

        if f_esta_en_veda(new.especie_id, v_cuenca_id, cast(new.fecha_hora as date)) then
            set v_mensaje = concat('Veda vigente: la especie ', f_nombre_especie(new.especie_id), ' está en veda el ',
                                   cast(new.fecha_hora as date), ' en la cuenca de la ', v_faena, '.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;
    end if;

    -- Período: la captura ocurre durante la faena
    if v_cambia_faena or not (new.fecha_hora <=> old.fecha_hora) then
        if new.fecha_hora < v_salida or new.fecha_hora > v_retorno then
            set v_mensaje = concat('Período de la faena: la fecha ', new.fecha_hora,
                                   ' está por fuera de la ', v_faena, '.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;
    end if;

    -- Capacidad de carga. Solo si se agrega peso a la faena; reducirlo
    -- siempre se permite.
    if v_cambia_faena or new.cantidad_kg > old.cantidad_kg then
        -- Lee con bloqueo las capturas que suman a la carga
        select count(*) into v_bloqueo from capturas
        where faena_id = new.faena_id lock in share mode;

        if f_calcula_capacidad_disponible(new.faena_id) < 0 then
            set v_mensaje = concat('Capacidad de carga: con ', new.cantidad_kg,
                                   ' kg se supera la capacidad de carga de la ', v_faena, '.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;
    end if;
end$$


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
    after insert or update or delete on faenas
    for each row
cuerpo: begin
    declare v_pescador_id       int;
    declare v_bloqueo           int;
    declare v_cuenca_id         int;
    declare v_faena             varchar(100);
    declare v_mensaje           varchar(500);

    -- Nombre de la faena para los mensajes. En un DELETE solo existe OLD
    set v_faena = f_describe_faena(coalesce(old.embarcacion_id, new.embarcacion_id),
                                   coalesce(old.fecha_salida, new.fecha_salida));

    -- Faena cerrada: no se borra
    if deleting then
        if old.fecha_retorno is not null then
            set v_mensaje = concat('Faena cerrada: la ', v_faena, ' está cerrada; no se puede borrar.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;
        leave cuerpo;
    end if;

    -- Faena cerrada: no se modifica (ni se reabre)
    if updating then
        if old.fecha_retorno is not null
           and not (new.id <=> old.id
                    and new.embarcacion_id <=> old.embarcacion_id
                    and new.municipio_id <=> old.municipio_id
                    and new.fecha_salida <=> old.fecha_salida
                    and new.fecha_retorno <=> old.fecha_retorno)
        then
            set v_mensaje = concat('Faena cerrada: la ', v_faena,
                                   ' está cerrada; no se puede modificar ni reabrir.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;
    end if;

    if inserting and new.fecha_retorno is not null then
        signal sqlstate '45000'
            set message_text = 'Faena cerrada: no se registra una faena ya cerrada; se abre y se cierra al regresar.';
    end if;

    -- Embarcación ocupada: no está en otra faena en el mismo período
    select count(*) into v_bloqueo from faenas
    where embarcacion_id = new.embarcacion_id lock in share mode;

    if f_embarcacion_tiene_solape(new.embarcacion_id, new.fecha_salida, new.fecha_retorno, new.id) then
        set v_mensaje = concat('Embarcación ocupada: la embarcación ', f_matricula(new.embarcacion_id),
                               ' ya está en otra faena en ese período.');
        signal sqlstate '45000' set message_text = v_mensaje;
    end if;

    -- Una faena nueva no tiene todavía tripulación ni capturas
    if inserting then
        leave cuerpo;
    end if;

    -- Tripulación requerida: no se cierra una faena sin pescadores
    if new.fecha_retorno is not null
       and not exists (select 1 from faenas_pescadores where faena_id = new.id)
    then
        set v_mensaje = concat('Tripulación requerida: la ', v_faena,
                               ' no tiene pescadores; no se puede cerrar.');
        signal sqlstate '45000' set message_text = v_mensaje;
    end if;

    -- Período y pescadores ocupados: cambian las fechas
    if not (new.fecha_salida <=> old.fecha_salida and new.fecha_retorno <=> old.fecha_retorno) then
        if exists (
            select 1
            from capturas
            where faena_id = new.id
              and (fecha_hora < new.fecha_salida or fecha_hora > new.fecha_retorno)
        ) then
            set v_mensaje = concat('Período de la faena: la ', v_faena,
                                   ' tiene capturas por fuera del nuevo período.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;

        -- Lee con bloqueo las participaciones de los pescadores de la faena
        select count(*) into v_bloqueo
        from faenas_pescadores fp
            join faenas f on f.id = fp.faena_id
        where fp.pescador_id in (select pescador_id from faenas_pescadores where faena_id = new.id)
        lock in share mode;

        set v_pescador_id = (
            select min(pescador_id)
            from faenas_pescadores
            where faena_id = new.id
              and f_pescador_tiene_solape(pescador_id, new.fecha_salida, new.fecha_retorno, new.id)
        );

        if v_pescador_id is not null then
            set v_mensaje = concat('Pescador ocupado: el pescador ', f_describe_pescador(v_pescador_id),
                                   ' ya está en otra faena en ese período.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;
    end if;

    -- Capacidades: cambia la embarcación
    if new.embarcacion_id <> old.embarcacion_id then
        if f_calcula_cupos_disponibles(new.id) < 0 then
            set v_mensaje = concat('Capacidad de personas: la tripulación de la ', v_faena,
                                   ' no cabe en la embarcación ', f_matricula(new.embarcacion_id), '.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;

        if f_calcula_capacidad_disponible(new.id) < 0 then
            set v_mensaje = concat('Capacidad de carga: la carga de la ', v_faena,
                                   ' no cabe en la embarcación ', f_matricula(new.embarcacion_id), '.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;
    end if;

    -- Especie por cuenca y veda: cambia el municipio y con él la cuenca
    if new.municipio_id <> old.municipio_id then
        set v_cuenca_id = f_cuenca_de_faena(new.id);

        if exists (
            select 1 from capturas
            where faena_id = new.id
              and not f_especie_en_cuenca(especie_id, v_cuenca_id)
        ) then
            set v_mensaje = concat('Especie por cuenca: la ', v_faena,
                                   ' tiene especies que no están en la nueva cuenca.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;

        if exists (
            select 1 from capturas
            where faena_id = new.id
              and f_esta_en_veda(especie_id, v_cuenca_id, cast(fecha_hora as date))
        ) then
            set v_mensaje = concat('Veda vigente: la ', v_faena,
                                   ' tiene especies en veda en la nueva cuenca.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;
    end if;
end$$


-- -----------------------------------------------------------------------------
-- 3. Validaciones sobre la tripulación
--      - Faena cerrada: no cambia su tripulación
--      - Capacidad de personas de la embarcación
--      - Pescador sin otra faena en el mismo período
-- -----------------------------------------------------------------------------

create or replace trigger tr_tripulacion_reglas
    after insert or update or delete on faenas_pescadores
    for each row
cuerpo: begin
    declare v_salida        datetime;
    declare v_retorno       datetime;
    declare v_bloqueo       int;
    declare v_faena         varchar(100);
    declare v_mensaje       varchar(500);

    if updating then
        if new.faena_id <=> old.faena_id and new.pescador_id <=> old.pescador_id then
            leave cuerpo;
        end if;
    end if;

    -- Faena de la que se retira o a la que no se puede sumar
    select f_describe_faena(embarcacion_id, fecha_salida) into v_faena
    from faenas where id = coalesce(old.faena_id, new.faena_id);

    -- Faena cerrada: no se retira a nadie de una faena cerrada
    if updating or deleting then
        select fecha_retorno into v_retorno from faenas where id = old.faena_id lock in share mode;

        if v_retorno is not null then
            set v_mensaje = concat('Faena cerrada: la ', v_faena,
                                   ' está cerrada; no cambia su tripulación.');
            signal sqlstate '45000' set message_text = v_mensaje;
        end if;
    end if;

    if deleting then
        leave cuerpo;
    end if;

    select fecha_salida, fecha_retorno into v_salida, v_retorno
    from faenas where id = new.faena_id lock in share mode;

    select f_describe_faena(embarcacion_id, fecha_salida) into v_faena
    from faenas where id = new.faena_id;

    -- Faena cerrada: ni se agrega
    if v_retorno is not null then
        set v_mensaje = concat('Faena cerrada: la ', v_faena,
                               ' está cerrada; no cambia su tripulación.');
        signal sqlstate '45000' set message_text = v_mensaje;
    end if;

    -- Capacidad de personas
    select count(*) into v_bloqueo from faenas_pescadores
    where faena_id = new.faena_id lock in share mode;

    if f_calcula_cupos_disponibles(new.faena_id) < 0 then
        set v_mensaje = concat('Capacidad de personas: la ', v_faena,
                               ' no tiene cupo para el pescador ', f_describe_pescador(new.pescador_id), '.');
        signal sqlstate '45000' set message_text = v_mensaje;
    end if;

    -- Pescador ocupado: no está en otra faena en el mismo período
    select count(*) into v_bloqueo
    from faenas_pescadores fp
        join faenas f on f.id = fp.faena_id
    where fp.pescador_id = new.pescador_id
    lock in share mode;

    if f_pescador_tiene_solape(new.pescador_id, v_salida, v_retorno, new.faena_id) then
        set v_mensaje = concat('Pescador ocupado: el pescador ', f_describe_pescador(new.pescador_id),
                               ' ya está en otra faena en ese período.');
        signal sqlstate '45000' set message_text = v_mensaje;
    end if;
end$$


-- -----------------------------------------------------------------------------
-- 4. Auditoría de capturas
-- modificado_en y usuario_bd toman sus valores por defecto.
-- En INSERT las columnas de OLD son NULL y en DELETE las de NEW.
-- -----------------------------------------------------------------------------

create or replace trigger tr_captura_auditoria
    after insert or update or delete on capturas
    for each row
cuerpo: begin
    -- Una actualización que no cambia nada no se registra
    if updating then
        if new.id <=> old.id
           and new.faena_id <=> old.faena_id
           and new.pescador_id <=> old.pescador_id
           and new.especie_id <=> old.especie_id
           and new.metodo_id <=> old.metodo_id
           and new.cantidad_kg <=> old.cantidad_kg
           and new.fecha_hora <=> old.fecha_hora
           and new.observaciones <=> old.observaciones
        then
            leave cuerpo;
        end if;
    end if;

    insert into auditoria_capturas (
        captura_id, operacion, faena_id, pescador_id, metodo_id, fecha_hora, observaciones,
        especie_id_anterior, especie_id_nueva, cantidad_kg_anterior, cantidad_kg_nueva)
    values (
        coalesce(new.id, old.id),
        case when inserting then 'INSERT' when updating then 'UPDATE' else 'DELETE' end,
        coalesce(new.faena_id, old.faena_id),
        coalesce(new.pescador_id, old.pescador_id),
        coalesce(new.metodo_id, old.metodo_id),
        coalesce(new.fecha_hora, old.fecha_hora),
        if(deleting, old.observaciones, new.observaciones),
        old.especie_id, new.especie_id, old.cantidad_kg, new.cantidad_kg);
end$$

delimiter ;
