-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 5: Transacciones, concurrencia y pruebas
-- Archivo: 99_drop.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Conectarse a pesca_db con el usuario pesca_usr. No tener transacciones
-- abiertas en otras sesiones. Ejecutar el script completo.

-- Propósito:
-- Zona de peligro: revierte la unidad 5 y deja la base de datos como al terminar
-- la unidad 4. Debe ejecutarse antes que 99_drop.sql de la unidad 4.
--
-- Qué hace:
--   1. Elimina los triggers, el procedimiento y las funciones de las cuotas.
--   2. Restaura p_registra_captura como quedó en la unidad 4.
--   3. Elimina las faenas y capturas desde agosto de 2026 (las de 01_seed.sql y
--      las que se hayan registrado al practicar), con su auditoría.
--   4. Elimina la tabla cuotas_especies, con todas sus cuotas.
--
-- No se revierten los cambios que se hayan hecho al practicar sobre datos
-- anteriores a agosto de 2026.
--
-- "if exists" permite ejecutarlo aunque la unidad esté instalada a medias.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Lógica almacenada de la unidad 5
-- Los triggers de la tabla cuotas_especies se eliminan junto con la tabla.
-- -----------------------------------------------------------------------------

drop trigger if exists tr_captura_cuota on capturas;
drop trigger if exists tr_faena_cuota   on faenas;

drop function if exists ft_captura_cuota();
drop function if exists ft_faena_cuota();

drop procedure if exists p_registra_cuota;


-- -----------------------------------------------------------------------------
-- 2. p_registra_captura de la unidad 4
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

comment on procedure p_registra_captura(integer, integer, integer, integer, numeric, timestamp, varchar) is 'Registra una captura validando las reglas del negocio.';

-- -----------------------------------------------------------------------------
-- 3. Datos agregados en la unidad 5
-- Los triggers de la unidad 4 protegen las faenas cerradas. Si al practicar se
-- cerró una faena de la unidad 5, impedirían borrarla: se desactivan mientras se
-- borra y se activan de nuevo. Todo va en una transacción, así que un error no
-- los deja desactivados.
-- -----------------------------------------------------------------------------

begin;

alter table capturas          disable trigger tr_captura_reglas;
alter table capturas          disable trigger tr_captura_auditoria;
alter table faenas_pescadores disable trigger tr_tripulacion_reglas;
alter table faenas            disable trigger tr_faena_reglas;

delete from capturas
where fecha_hora >= timestamp '2026-08-01'
   or faena_id in (select id from faenas where fecha_salida >= timestamp '2026-08-01');

delete from auditoria_capturas
where fecha_hora >= timestamp '2026-08-01';

delete from faenas_pescadores
where faena_id in (select id from faenas where fecha_salida >= timestamp '2026-08-01');

delete from faenas
where fecha_salida >= timestamp '2026-08-01';

alter table capturas          enable trigger tr_captura_reglas;
alter table capturas          enable trigger tr_captura_auditoria;
alter table faenas_pescadores enable trigger tr_tripulacion_reglas;
alter table faenas            enable trigger tr_faena_reglas;

commit;

-- Los contadores de id continúan desde el último registro
select setval(pg_get_serial_sequence('capturas', 'id'), (select max(id) from capturas));
select setval(pg_get_serial_sequence('faenas', 'id'), (select max(id) from faenas));
select setval(pg_get_serial_sequence('auditoria_capturas', 'id'),
              (select coalesce(max(id), 0) + 1 from auditoria_capturas), false);


-- -----------------------------------------------------------------------------
-- 4. Tabla y funciones de las cuotas
-- -----------------------------------------------------------------------------

drop table if exists cuotas_especies;

drop function if exists ft_cuota_reglas();
drop function if exists f_cuota_disponible;
drop function if exists f_kg_capturados;


-- -----------------------------------------------------------------------------
-- 5. pgTAP (solo si se instaló con 08_framework_tests.sql)
-- Con el usuario postgres, quitar los comentarios y ejecutar:
--      drop extension pgtap;
--      drop schema pgtap;
-- -----------------------------------------------------------------------------


-- -----------------------------------------------------------------------------
-- Verificación: 556 faenas (6 en curso), 566 participaciones y 617 capturas
-- -----------------------------------------------------------------------------

select
    (select count(*) from faenas)                             as faenas,
    (select count(*) from faenas where fecha_retorno is null) as en_curso,
    (select count(*) from faenas_pescadores)                  as participaciones,
    (select count(*) from capturas)                           as capturas;
