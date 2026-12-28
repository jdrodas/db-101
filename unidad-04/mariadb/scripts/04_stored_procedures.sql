-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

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
--   signal sqlstate '45000'        lanza un error definido por el programador
--   declare exit handler for ...   captura el error, decide cómo responder y
--                                  termina el procedimiento
--   get diagnostics                entrega el mensaje y los códigos del error
--
-- Transacciones
-- MariaDB no deshace por sí solo los pasos anteriores al error: cada
-- procedimiento lo hace explícitamente. Si no hay una transacción abierta, abre
-- una propia (commit o rollback); si ya la hay, usa un savepoint para deshacer
-- solo lo suyo. Por eso, si falla un pescador, no queda una faena a medias.
--
-- Los parámetros de salida indican el resultado: el identificador creado (NULL si
-- se rechazó) y el mensaje. Se reciben en variables de sesión (@mensaje).
-- =============================================================================

use pesca_db;
set names utf8mb4;

delimiter $$

-- -----------------------------------------------------------------------------
-- 1. p_registra_faena: faena y tripulación en una sola operación
-- MariaDB no tiene arreglos: p_pescadores es una lista de identificadores
-- separados por comas ('23,9') que se recorre con substring_index.
-- -----------------------------------------------------------------------------

create or replace procedure p_registra_faena(
    in  p_embarcacion_id    int,
    in  p_municipio_id      int,
    in  p_fecha_salida      datetime,
    in  p_pescadores        varchar(500),
    out p_faena_id          int,
    out p_mensaje           varchar(500)
)
modifies sql data
comment 'Registra una faena abierta con su tripulación.'
begin
    declare v_lista         varchar(500);
    declare v_pescador_id   int;
    declare v_id            int;
    declare v_texto         varchar(500);
    declare v_estado        char(5);
    declare v_errno         int;
    declare v_propia        boolean default @@in_transaction = 0;

    declare exit handler for sqlexception
    begin
        get diagnostics condition 1
            v_estado = returned_sqlstate, v_errno = mysql_errno, v_texto = message_text;

        -- 1213: el interbloqueo ya deshizo toda la transacción
        if v_propia or v_errno = 1213 then
            rollback;
        else
            rollback to savepoint sp_registra_faena;
        end if;

        set p_faena_id = null;
        set p_mensaje = if(v_estado = '45000',
                           concat('Rechazado. ', v_texto),
                           concat('Error inesperado (', v_estado, '): ', v_texto));
    end;

    if v_propia then
        set transaction isolation level read committed;
        start transaction;
    else
        savepoint sp_registra_faena;
    end if;

    set v_lista = trim(coalesce(p_pescadores, ''));

    if v_lista = '' then
        signal sqlstate '45000'
            set message_text = 'Tripulación requerida: una faena necesita al menos un pescador.';
    end if;

    if v_lista not regexp '^[0-9]+( *, *[0-9]+)*$' then
        signal sqlstate '45000'
            set message_text = 'La lista de pescadores solo admite números separados por comas.';
    end if;

    -- Bloquea la embarcación antes de revisar; si no existe, v_id queda en NULL
    select id into v_id from embarcaciones where id = p_embarcacion_id for update;

    if v_id is null then
        set v_texto = concat('La embarcación ', coalesce(p_embarcacion_id, 'NULL'), ' no existe.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if not exists (select 1 from municipios where id = p_municipio_id) then
        set v_texto = concat('El municipio ', coalesce(p_municipio_id, 'NULL'), ' no existe.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if f_embarcacion_tiene_solape(p_embarcacion_id, p_fecha_salida, null, null) then
        set v_texto = concat('Embarcación ocupada: la embarcación ', p_embarcacion_id,
                             ' ya está en otra faena en ese período.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    insert into faenas (embarcacion_id, municipio_id, fecha_salida)
    values (p_embarcacion_id, p_municipio_id, p_fecha_salida);

    set p_faena_id = last_insert_id();

    while v_lista <> '' do
        -- Toma el primer elemento y lo retira de la lista
        set v_pescador_id = trim(substring_index(v_lista, ',', 1));
        set v_lista = if(locate(',', v_lista) > 0, substring(v_lista, locate(',', v_lista) + 1), '');

        set v_id = null;
        select id into v_id from pescadores where id = v_pescador_id for update;

        if v_id is null then
            set v_texto = concat('El pescador ', v_pescador_id, ' no existe.');
            signal sqlstate '45000' set message_text = v_texto;
        end if;

        if exists (select 1 from faenas_pescadores
                   where faena_id = p_faena_id and pescador_id = v_pescador_id) then
            set v_texto = concat('El pescador ', v_pescador_id, ' está repetido en la lista.');
            signal sqlstate '45000' set message_text = v_texto;
        end if;

        if f_calcula_cupos_disponibles(p_faena_id) <= 0 then
            signal sqlstate '45000'
                set message_text = 'Capacidad de personas: la tripulación supera la capacidad de la embarcación.';
        end if;

        if f_pescador_tiene_solape(v_pescador_id, p_fecha_salida, null, p_faena_id) then
            set v_texto = concat('Pescador ocupado: el pescador ', v_pescador_id,
                                 ' ya está en otra faena en ese período.');
            signal sqlstate '45000' set message_text = v_texto;
        end if;

        insert into faenas_pescadores (faena_id, pescador_id)
        values (p_faena_id, v_pescador_id);
    end while;

    if v_propia then
        commit;
    else
        release savepoint sp_registra_faena;
    end if;

    set p_mensaje = concat('Faena ', p_faena_id, ' registrada.');
end$$


-- -----------------------------------------------------------------------------
-- 2. p_registra_participante: sumar un pescador a una faena abierta
-- -----------------------------------------------------------------------------

create or replace procedure p_registra_participante(
    in  p_faena_id      int,
    in  p_pescador_id   int,
    out p_mensaje       varchar(500)
)
modifies sql data
comment 'Agrega un pescador a una faena abierta.'
begin
    declare v_salida        datetime;
    declare v_retorno       datetime;
    declare v_id            int;
    declare v_texto         varchar(500);
    declare v_estado        char(5);
    declare v_errno         int;
    declare v_propia        boolean default @@in_transaction = 0;

    declare exit handler for sqlexception
    begin
        get diagnostics condition 1
            v_estado = returned_sqlstate, v_errno = mysql_errno, v_texto = message_text;

        if v_propia or v_errno = 1213 then
            rollback;
        else
            rollback to savepoint sp_registra_participante;
        end if;

        set p_mensaje = case
            when v_estado = '45000' then concat('Rechazado. ', v_texto)
            when v_errno = 1062 then 'Rechazado. El pescador ya participa en la faena.'
            when v_errno = 1452 then concat('Rechazado. El pescador ', p_pescador_id, ' no existe.')
            else concat('Error inesperado (', v_estado, '): ', v_texto)
        end;
    end;

    if v_propia then
        set transaction isolation level read committed;
        start transaction;
    else
        savepoint sp_registra_participante;
    end if;

    select fecha_salida, fecha_retorno into v_salida, v_retorno
    from faenas where id = p_faena_id for update;

    if v_salida is null then
        set v_texto = concat('La faena ', coalesce(p_faena_id, 'NULL'), ' no existe.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if v_retorno is not null then
        set v_texto = concat('Faena cerrada: la faena ', p_faena_id, ' está cerrada; no cambia su tripulación.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if f_calcula_cupos_disponibles(p_faena_id) <= 0 then
        set v_texto = concat('Capacidad de personas: la faena ', p_faena_id, ' no tiene cupos.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    select id into v_id from pescadores where id = p_pescador_id for update;

    if f_pescador_tiene_solape(p_pescador_id, v_salida, null, p_faena_id) then
        set v_texto = concat('Pescador ocupado: el pescador ', p_pescador_id,
                             ' ya está en otra faena en ese período.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    insert into faenas_pescadores (faena_id, pescador_id)
    values (p_faena_id, p_pescador_id);

    if v_propia then
        commit;
    else
        release savepoint sp_registra_participante;
    end if;

    set p_mensaje = concat('Pescador ', p_pescador_id, ' agregado a la faena ', p_faena_id, '.');
end$$


-- -----------------------------------------------------------------------------
-- 3. p_cierra_faena: registrar el retorno
-- -----------------------------------------------------------------------------

create or replace procedure p_cierra_faena(
    in  p_faena_id          int,
    in  p_fecha_retorno     datetime,
    out p_mensaje           varchar(500)
)
modifies sql data
comment 'Registra el retorno de una faena.'
begin
    declare v_salida        datetime;
    declare v_retorno       datetime;
    declare v_texto         varchar(500);
    declare v_estado        char(5);
    declare v_errno         int;
    declare v_propia        boolean default @@in_transaction = 0;

    declare exit handler for sqlexception
    begin
        get diagnostics condition 1
            v_estado = returned_sqlstate, v_errno = mysql_errno, v_texto = message_text;

        if v_propia or v_errno = 1213 then
            rollback;
        else
            rollback to savepoint sp_cierra_faena;
        end if;

        set p_mensaje = if(v_estado = '45000',
                           concat('Rechazado. ', v_texto),
                           concat('Error inesperado (', v_estado, '): ', v_texto));
    end;

    if v_propia then
        set transaction isolation level read committed;
        start transaction;
    else
        savepoint sp_cierra_faena;
    end if;

    select fecha_salida, fecha_retorno into v_salida, v_retorno
    from faenas where id = p_faena_id for update;

    if v_salida is null then
        set v_texto = concat('La faena ', coalesce(p_faena_id, 'NULL'), ' no existe.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if v_retorno is not null then
        set v_texto = concat('Faena cerrada: la faena ', p_faena_id, ' ya está cerrada.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if p_fecha_retorno is null or p_fecha_retorno <= v_salida then
        set v_texto = concat('El retorno debe ser posterior a la salida (', v_salida, ').');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if not exists (select 1 from faenas_pescadores where faena_id = p_faena_id) then
        set v_texto = concat('Tripulación requerida: la faena ', p_faena_id, ' no tiene pescadores.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if exists (select 1 from capturas
               where faena_id = p_faena_id and fecha_hora > p_fecha_retorno) then
        signal sqlstate '45000'
            set message_text = 'Período de la faena: hay capturas posteriores al retorno indicado.';
    end if;

    update faenas
    set fecha_retorno = p_fecha_retorno
    where id = p_faena_id;

    if v_propia then
        commit;
    else
        release savepoint sp_cierra_faena;
    end if;

    set p_mensaje = concat('Faena ', p_faena_id, ' cerrada.');
end$$


-- -----------------------------------------------------------------------------
-- 4. p_registra_captura
-- -----------------------------------------------------------------------------

create or replace procedure p_registra_captura(
    in  p_faena_id      int,
    in  p_pescador_id   int,
    in  p_especie_id    int,
    in  p_metodo_id     int,
    in  p_cantidad_kg   decimal(10,2),
    in  p_fecha_hora    datetime,
    in  p_observaciones varchar(500),
    out p_captura_id    int,
    out p_mensaje       varchar(500)
)
modifies sql data
comment 'Registra una captura validando las reglas del negocio.'
begin
    declare v_salida        datetime;
    declare v_retorno       datetime;
    declare v_cuenca_id     int;
    declare v_disponible    decimal(10,2);
    declare v_texto         varchar(500);
    declare v_estado        char(5);
    declare v_errno         int;
    declare v_propia        boolean default @@in_transaction = 0;

    declare exit handler for sqlexception
    begin
        get diagnostics condition 1
            v_estado = returned_sqlstate, v_errno = mysql_errno, v_texto = message_text;

        if v_propia or v_errno = 1213 then
            rollback;
        else
            rollback to savepoint sp_registra_captura;
        end if;

        set p_captura_id = null;
        set p_mensaje = case
            when v_estado = '45000' then concat('Rechazado. ', v_texto)
            when v_errno = 1062 then 'Rechazado. Esa captura ya está registrada.'
            when v_errno = 1452 then concat('Rechazado. El método de pesca ', p_metodo_id, ' no existe.')
            else concat('Error inesperado (', v_estado, '): ', v_texto)
        end;
    end;

    if v_propia then
        set transaction isolation level read committed;
        start transaction;
    else
        savepoint sp_registra_captura;
    end if;

    select fecha_salida, fecha_retorno into v_salida, v_retorno
    from faenas where id = p_faena_id for update;

    if v_salida is null then
        set v_texto = concat('La faena ', coalesce(p_faena_id, 'NULL'), ' no existe.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if v_retorno is not null then
        set v_texto = concat('Faena cerrada: la faena ', p_faena_id, ' está cerrada; no admite nuevas capturas.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if not exists (select 1 from faenas_pescadores
                   where faena_id = p_faena_id and pescador_id = p_pescador_id) then
        set v_texto = concat('El pescador ', coalesce(p_pescador_id, 'NULL'),
                             ' no participa en la faena ', p_faena_id, '.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if p_cantidad_kg is null or p_cantidad_kg <= 0 then
        signal sqlstate '45000' set message_text = 'La cantidad debe ser mayor que cero.';
    end if;

    if p_fecha_hora is null or p_fecha_hora < v_salida then
        set v_texto = concat('Período de la faena: la captura no puede ser anterior a la salida (', v_salida, ').');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    set v_cuenca_id = f_cuenca_de_faena(p_faena_id);

    if not f_especie_en_cuenca(p_especie_id, v_cuenca_id) then
        set v_texto = concat('Especie por cuenca: la especie ', coalesce(p_especie_id, 'NULL'),
                             ' no está registrada en la cuenca de la faena.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if f_esta_en_veda(p_especie_id, v_cuenca_id, cast(p_fecha_hora as date)) then
        set v_texto = concat('Veda vigente: la especie ', p_especie_id, ' está en veda el ',
                             cast(p_fecha_hora as date), '.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    set v_disponible = f_calcula_capacidad_disponible(p_faena_id);

    if p_cantidad_kg > v_disponible then
        set v_texto = concat('Capacidad de carga: se pidieron ', p_cantidad_kg, ' kg y quedan ',
                             v_disponible, ' kg disponibles.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
    values (p_faena_id, p_pescador_id, p_especie_id, p_metodo_id, p_cantidad_kg, p_fecha_hora, p_observaciones);

    set p_captura_id = last_insert_id();

    if v_propia then
        commit;
    else
        release savepoint sp_registra_captura;
    end if;

    set p_mensaje = concat('Captura ', p_captura_id, ' registrada.');
end$$


-- -----------------------------------------------------------------------------
-- 5. p_actualiza_captura: corregir peso o especie (también en faenas cerradas)
-- Un parámetro en NULL conserva el valor actual.
-- -----------------------------------------------------------------------------

create or replace procedure p_actualiza_captura(
    in  p_captura_id        int,
    in  p_cantidad_kg_nueva decimal(10,2),
    in  p_especie_id_nueva  int,
    out p_mensaje           varchar(500)
)
modifies sql data
comment 'Corrige el peso o la especie de una captura.'
begin
    declare v_faena_id      int;
    declare v_especie_id    int;
    declare v_cantidad_kg   decimal(8,2);
    declare v_fecha_hora    datetime;
    declare v_id            int;
    declare v_cuenca_id     int;
    declare v_maximo        decimal(10,2);
    declare v_texto         varchar(500);
    declare v_estado        char(5);
    declare v_errno         int;
    declare v_propia        boolean default @@in_transaction = 0;

    declare exit handler for sqlexception
    begin
        get diagnostics condition 1
            v_estado = returned_sqlstate, v_errno = mysql_errno, v_texto = message_text;

        if v_propia or v_errno = 1213 then
            rollback;
        else
            rollback to savepoint sp_actualiza_captura;
        end if;

        set p_mensaje = case
            when v_estado = '45000' then concat('Rechazado. ', v_texto)
            when v_errno = 1062 then 'Rechazado. La corrección duplicaría otra captura.'
            else concat('Error inesperado (', v_estado, '): ', v_texto)
        end;
    end;

    if v_propia then
        set transaction isolation level read committed;
        start transaction;
    else
        savepoint sp_actualiza_captura;
    end if;

    -- Bloquea primero la faena y luego la captura, en el mismo orden que los
    -- demás procedimientos, para evitar interbloqueos
    set v_faena_id = (select faena_id from capturas where id = p_captura_id);
    select id into v_id from faenas where id = v_faena_id for update;

    set v_faena_id = null;
    select faena_id, especie_id, cantidad_kg, fecha_hora
    into v_faena_id, v_especie_id, v_cantidad_kg, v_fecha_hora
    from capturas where id = p_captura_id for update;

    if v_faena_id is null then
        set v_texto = concat('La captura ', coalesce(p_captura_id, 'NULL'), ' no existe.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if p_cantidad_kg_nueva is null and p_especie_id_nueva is null then
        signal sqlstate '45000' set message_text = 'No se indicó ningún cambio.';
    end if;

    if p_cantidad_kg_nueva <= 0 then
        signal sqlstate '45000' set message_text = 'La cantidad debe ser mayor que cero.';
    end if;

    if p_cantidad_kg_nueva > v_cantidad_kg then
        -- El máximo incluye el peso que ya ocupa esta captura
        set v_maximo = f_calcula_capacidad_disponible(v_faena_id) + v_cantidad_kg;

        if p_cantidad_kg_nueva > v_maximo then
            set v_texto = concat('Capacidad de carga: esta captura puede pesar máximo ', v_maximo, ' kg.');
            signal sqlstate '45000' set message_text = v_texto;
        end if;
    end if;

    if p_especie_id_nueva <> v_especie_id then
        set v_cuenca_id = f_cuenca_de_faena(v_faena_id);

        if not f_especie_en_cuenca(p_especie_id_nueva, v_cuenca_id) then
            set v_texto = concat('Especie por cuenca: la especie ', p_especie_id_nueva,
                                 ' no está registrada en la cuenca de la faena.');
            signal sqlstate '45000' set message_text = v_texto;
        end if;

        if f_esta_en_veda(p_especie_id_nueva, v_cuenca_id, cast(v_fecha_hora as date)) then
            set v_texto = concat('Veda vigente: la especie ', p_especie_id_nueva, ' está en veda el ',
                                 cast(v_fecha_hora as date), '.');
            signal sqlstate '45000' set message_text = v_texto;
        end if;
    end if;

    update capturas
    set cantidad_kg = coalesce(p_cantidad_kg_nueva, cantidad_kg),
        especie_id  = coalesce(p_especie_id_nueva, especie_id)
    where id = p_captura_id;

    if v_propia then
        commit;
    else
        release savepoint sp_actualiza_captura;
    end if;

    set p_mensaje = concat('Captura ', p_captura_id, ' actualizada.');
end$$


-- -----------------------------------------------------------------------------
-- 6. p_elimina_captura: borrar en una faena abierta
-- No hay totales que restaurar: la capacidad disponible se calcula y vuelve sola
-- a su valor anterior. El borrado queda en la auditoría.
-- -----------------------------------------------------------------------------

create or replace procedure p_elimina_captura(
    in  p_captura_id    int,
    out p_mensaje       varchar(500)
)
modifies sql data
comment 'Borra una captura de una faena abierta.'
begin
    declare v_faena_id      int;
    declare v_id            int;
    declare v_antes         decimal(10,2);
    declare v_texto         varchar(500);
    declare v_estado        char(5);
    declare v_errno         int;
    declare v_propia        boolean default @@in_transaction = 0;

    declare exit handler for sqlexception
    begin
        get diagnostics condition 1
            v_estado = returned_sqlstate, v_errno = mysql_errno, v_texto = message_text;

        if v_propia or v_errno = 1213 then
            rollback;
        else
            rollback to savepoint sp_elimina_captura;
        end if;

        set p_mensaje = if(v_estado = '45000',
                           concat('Rechazado. ', v_texto),
                           concat('Error inesperado (', v_estado, '): ', v_texto));
    end;

    if v_propia then
        set transaction isolation level read committed;
        start transaction;
    else
        savepoint sp_elimina_captura;
    end if;

    set v_faena_id = (select faena_id from capturas where id = p_captura_id);
    select id into v_id from faenas where id = v_faena_id for update;

    set v_faena_id = null;
    select faena_id into v_faena_id from capturas where id = p_captura_id for update;

    if v_faena_id is null then
        set v_texto = concat('La captura ', coalesce(p_captura_id, 'NULL'), ' no existe.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    if f_faena_cerrada(v_faena_id) then
        set v_texto = concat('Faena cerrada: la faena ', v_faena_id,
                             ' está cerrada. Corrija la captura con p_actualiza_captura.');
        signal sqlstate '45000' set message_text = v_texto;
    end if;

    set v_antes = f_calcula_capacidad_disponible(v_faena_id);

    delete from capturas where id = p_captura_id;

    set p_mensaje = concat('Captura ', p_captura_id, ' eliminada. Capacidad disponible: de ', v_antes,
                           ' a ', f_calcula_capacidad_disponible(v_faena_id), ' kg.');

    if v_propia then
        commit;
    else
        release savepoint sp_elimina_captura;
    end if;
end$$

delimiter ;
