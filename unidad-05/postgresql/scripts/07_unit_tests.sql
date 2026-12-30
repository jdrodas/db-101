-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 5: Transacciones, concurrencia y pruebas
-- Archivo: 07_unit_tests.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Ejecutar los scripts 00 a 04 de esta unidad. Ejecutar fuera de cualquier otra
-- transacción.

-- Propósito:
-- Pruebas unitarias con bloques nativos. Cada prueba tiene cuatro pasos:
--      preparar    crea sus propios datos (cuotas de diciembre de 2026)
--      ejecutar    realiza la operación que se prueba
--      verificar   compara el resultado y avisa PASÓ o FALLÓ
--      limpiar     rollback: no queda nada y el orden no importa
--
-- Resultado esperado: 13 mensajes PASÓ y ningún FALLÓ.
-- La concurrencia se valida con 06_isolation.sql, porque requiere dos sesiones.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- PRUEBA 1: una captura dentro de la cuota se registra y descuenta
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_cien          integer;
    v_boca          integer;
    v_caribe        integer;
    v_cuota         integer;
    v_captura       integer;
    v_mensaje       varchar;
begin
    -- preparar
    select f.id into v_cien
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';
    select id into v_boca from especies where nombre_comun = 'Bocachico';
    select id into v_caribe from cuencas where nombre = 'Caribe';
    call p_registra_cuota(v_boca, v_caribe, date '2026-12-01', date '2026-12-31', 100, v_cuota, v_mensaje);

    -- ejecutar
    call p_registra_captura(v_cien, 35, v_boca, 3, 30,
                            timestamp '2026-12-01 08:00', 'Prueba unitaria', v_captura, v_mensaje);

    -- verificar
    if v_captura is not null and (select kg_restante from cuotas_especies where id = v_cuota) = 70 then
        raise notice 'PRUEBA 1 PASÓ: captura registrada y saldo 70.';
    else
        raise notice 'PRUEBA 1 FALLÓ: captura registrada y saldo 70. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 2: una captura mayor que el saldo se rechaza, por procedimiento o directa
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_cien          integer;
    v_boca          integer;
    v_caribe        integer;
    v_cuota         integer;
    v_captura       integer;
    v_mensaje       varchar;
    v_rechazada     boolean := false;
begin
    -- preparar
    select f.id into v_cien
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';
    select id into v_boca from especies where nombre_comun = 'Bocachico';
    select id into v_caribe from cuencas where nombre = 'Caribe';
    call p_registra_cuota(v_boca, v_caribe, date '2026-12-01', date '2026-12-31', 20, v_cuota, v_mensaje);

    -- ejecutar
    call p_registra_captura(v_cien, 35, v_boca, 3, 30,
                            timestamp '2026-12-01 08:00', 'Prueba unitaria', v_captura, v_mensaje);

    begin
        insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
        values (v_cien, 35, v_boca, 3, 30, timestamp '2026-12-01 09:00');
    exception
        when raise_exception then
            v_rechazada := true;
    end;

    -- verificar
    if v_captura is null and v_rechazada and (select kg_restante from cuotas_especies where id = v_cuota) = 20 then
        raise notice 'PRUEBA 2 PASÓ: rechazada en ambos casos y saldo 20.';
    else
        raise notice 'PRUEBA 2 FALLÓ: rechazada en ambos casos y saldo 20. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 3: una captura sin cuota se registra
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_cien          integer;
    v_especie       integer;
    v_captura       integer;
    v_mensaje       varchar;
begin
    -- preparar
    select f.id into v_cien
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';
    select id into v_especie from especies where nombre_comun = 'Cojinoa';

    -- ejecutar
    call p_registra_captura(v_cien, 35, v_especie, 3, 5,
                            timestamp '2026-12-01 08:00', 'Prueba unitaria', v_captura, v_mensaje);

    -- verificar
    if v_captura is not null and v_mensaje like '%Sin cuota%' then
        raise notice 'PRUEBA 3 PASÓ: captura registrada sin cuota.';
    else
        raise notice 'PRUEBA 3 FALLÓ: captura registrada sin cuota. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 4: la cuota nacional y la de cuenca se descuentan juntas
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_cien          integer;
    v_boca          integer;
    v_caribe        integer;
    v_cuota         integer;
    v_captura       integer;
    v_mensaje       varchar;
    v_baq           integer;
    v_nacional      integer;
    v_segunda       integer;
begin
    -- preparar
    select f.id into v_cien
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';
    select id into v_boca from especies where nombre_comun = 'Bocachico';
    select id into v_caribe from cuencas where nombre = 'Caribe';
    select f.id into v_baq
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'BAQ-001' and f.fecha_salida = timestamp '2026-08-03 05:30:00';
    call p_registra_cuota(v_boca, null, date '2026-12-01', date '2026-12-31', 100, v_nacional, v_mensaje);
    call p_registra_cuota(v_boca, v_caribe, date '2026-12-01', date '2026-12-31', 50, v_cuota, v_mensaje);

    -- ejecutar: la segunda no cabe en la del Caribe
    call p_registra_captura(v_cien, 35, v_boca, 3, 30,
                            timestamp '2026-12-01 08:00', 'Prueba unitaria', v_captura, v_mensaje);
    call p_registra_captura(v_baq, 56, v_boca, 3, 30,
                            timestamp '2026-12-01 09:00', 'Prueba unitaria', v_segunda, v_mensaje);

    -- verificar
    if v_captura is not null and v_segunda is null
       and (select kg_restante from cuotas_especies where id = v_nacional) = 70 and (select kg_restante from cuotas_especies where id = v_cuota) = 20 then
        raise notice 'PRUEBA 4 PASÓ: nacional 70, Caribe 20 y la segunda rechazada.';
    else
        raise notice 'PRUEBA 4 FALLÓ: nacional 70, Caribe 20 y la segunda rechazada. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 5: corregir el peso y la especie ajusta los saldos
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_cien          integer;
    v_boca          integer;
    v_caribe        integer;
    v_cuota         integer;
    v_captura       integer;
    v_mensaje       varchar;
    v_cojinoa       integer;
    v_otra          integer;
    v_tras_peso     numeric;
begin
    -- preparar
    select f.id into v_cien
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';
    select id into v_boca from especies where nombre_comun = 'Bocachico';
    select id into v_caribe from cuencas where nombre = 'Caribe';
    select id into v_cojinoa from especies where nombre_comun = 'Cojinoa';
    call p_registra_cuota(v_boca, v_caribe, date '2026-12-01', date '2026-12-31', 100, v_cuota, v_mensaje);
    call p_registra_cuota(v_cojinoa, v_caribe, date '2026-12-01', date '2026-12-31', 100, v_otra, v_mensaje);
    call p_registra_captura(v_cien, 35, v_boca, 3, 30,
                            timestamp '2026-12-01 08:00', 'Prueba unitaria', v_captura, v_mensaje);

    -- ejecutar
    call p_actualiza_captura(v_captura, 40, null, v_mensaje);
    v_tras_peso := (select kg_restante from cuotas_especies where id = v_cuota);
    call p_actualiza_captura(v_captura, null, v_cojinoa, v_mensaje);

    -- verificar
    if v_tras_peso = 60 and (select kg_restante from cuotas_especies where id = v_cuota) = 100 and (select kg_restante from cuotas_especies where id = v_otra) = 60 then
        raise notice 'PRUEBA 5 PASÓ: con el peso queda 60; con la especie, 100 y 60.';
    else
        raise notice 'PRUEBA 5 FALLÓ: con el peso queda 60; con la especie, 100 y 60. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 6: borrar una captura devuelve el saldo
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_cien          integer;
    v_boca          integer;
    v_caribe        integer;
    v_cuota         integer;
    v_captura       integer;
    v_mensaje       varchar;
begin
    -- preparar
    select f.id into v_cien
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';
    select id into v_boca from especies where nombre_comun = 'Bocachico';
    select id into v_caribe from cuencas where nombre = 'Caribe';
    call p_registra_cuota(v_boca, v_caribe, date '2026-12-01', date '2026-12-31', 100, v_cuota, v_mensaje);
    call p_registra_captura(v_cien, 35, v_boca, 3, 30,
                            timestamp '2026-12-01 08:00', 'Prueba unitaria', v_captura, v_mensaje);

    -- ejecutar
    call p_elimina_captura(v_captura, v_mensaje);

    -- verificar
    if (select kg_restante from cuotas_especies where id = v_cuota) = 100 then
        raise notice 'PRUEBA 6 PASÓ: saldo de nuevo en 100.';
    else
        raise notice 'PRUEBA 6 FALLÓ: saldo de nuevo en 100. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 7: una cuota nueva descuenta las capturas previas o se rechaza
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_cien          integer;
    v_boca          integer;
    v_caribe        integer;
    v_cuota         integer;
    v_captura       integer;
    v_mensaje       varchar;
    v_rechazada_id  integer;
begin
    -- preparar
    select f.id into v_cien
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';
    select id into v_boca from especies where nombre_comun = 'Bocachico';
    select id into v_caribe from cuencas where nombre = 'Caribe';
    call p_registra_captura(v_cien, 35, v_boca, 3, 30,
                            timestamp '2026-12-01 08:00', 'Prueba unitaria', v_captura, v_mensaje);

    -- ejecutar
    call p_registra_cuota(v_boca, null, date '2026-12-01', date '2026-12-31', 20, v_rechazada_id, v_mensaje);
    if v_mensaje not like '%ya se capturaron%' then
        raise notice 'PRUEBA 7 FALLÓ: mensaje de rechazo inesperado: %', v_mensaje;
        return;
    end if;
    call p_registra_cuota(v_boca, v_caribe, date '2026-12-01', date '2026-12-31', 100, v_cuota, v_mensaje);

    -- verificar
    if v_rechazada_id is null and (select kg_restante from cuotas_especies where id = v_cuota) = 70 then
        raise notice 'PRUEBA 7 PASÓ: tope 20 rechazado y tope 100 con saldo 70.';
    else
        raise notice 'PRUEBA 7 FALLÓ: tope 20 rechazado y tope 100 con saldo 70. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 8: no se admiten cuotas cruzadas del mismo alcance
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_cien          integer;
    v_boca          integer;
    v_caribe        integer;
    v_cuota         integer;
    v_captura       integer;
    v_mensaje       varchar;
    v_segunda       integer;
begin
    -- preparar
    select f.id into v_cien
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';
    select id into v_boca from especies where nombre_comun = 'Bocachico';
    select id into v_caribe from cuencas where nombre = 'Caribe';
    call p_registra_cuota(v_boca, v_caribe, date '2026-12-01', date '2026-12-31', 100, v_cuota, v_mensaje);

    -- ejecutar
    call p_registra_cuota(v_boca, v_caribe, date '2026-12-15', date '2027-01-15', 50, v_segunda, v_mensaje);

    -- verificar
    if v_cuota is not null and v_segunda is null and v_mensaje like '%Cuotas cruzadas%' then
        raise notice 'PRUEBA 8 PASÓ: la segunda cuota se rechaza.';
    else
        raise notice 'PRUEBA 8 FALLÓ: la segunda cuota se rechaza. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 9: una captura en veda se rechaza y no cambia el saldo
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_cart          integer;
    v_lisa          integer;
    v_caribe        integer;
    v_cuota         integer;
    v_captura       integer;
    v_mensaje       varchar;
begin
    -- preparar
    select f.id into v_cart
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CART-002' and f.fecha_salida = timestamp '2026-06-10 05:00:00';
    select id into v_lisa from especies where nombre_comun = 'Lisa';
    select id into v_caribe from cuencas where nombre = 'Caribe';
    call p_registra_cuota(v_lisa, v_caribe, date '2026-06-01', date '2026-06-30', 100, v_cuota, v_mensaje);

    -- ejecutar
    call p_registra_captura(v_cart, 47, v_lisa, 6, 5,
                            timestamp '2026-06-10 09:00', 'Prueba unitaria', v_captura, v_mensaje);

    -- verificar
    if v_captura is null and v_mensaje like '%Veda%' and (select kg_restante from cuotas_especies where id = v_cuota) = 100 then
        raise notice 'PRUEBA 9 PASÓ: rechazada por veda y saldo 100.';
    else
        raise notice 'PRUEBA 9 FALLÓ: rechazada por veda y saldo 100. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 10: una especie fuera de la cuenca se rechaza y no cambia el saldo
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_cien          integer;
    v_especie       integer;
    v_cuota         integer;
    v_captura       integer;
    v_mensaje       varchar;
begin
    -- preparar
    select f.id into v_cien
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';
    select id into v_especie from especies where nombre_comun = 'Doncella';
    call p_registra_cuota(v_especie, null, date '2026-12-01', date '2026-12-31', 100, v_cuota, v_mensaje);

    -- ejecutar
    call p_registra_captura(v_cien, 35, v_especie, 3, 5,
                            timestamp '2026-12-01 08:00', 'Prueba unitaria', v_captura, v_mensaje);

    -- verificar
    if v_captura is null and v_mensaje like '%Especie por cuenca%' and (select kg_restante from cuotas_especies where id = v_cuota) = 100 then
        raise notice 'PRUEBA 10 PASÓ: rechazada y saldo nacional 100.';
    else
        raise notice 'PRUEBA 10 FALLÓ: rechazada y saldo nacional 100. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 11: no se registra una cuota de cuenca para una especie ausente
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_especie       integer;
    v_caribe        integer;
    v_cuota         integer;
    v_mensaje       varchar;
begin
    -- preparar
    select id into v_especie from especies where nombre_comun = 'Doncella';
    select id into v_caribe from cuencas where nombre = 'Caribe';

    -- ejecutar
    call p_registra_cuota(v_especie, v_caribe, date '2026-12-01', date '2026-12-31', 100, v_cuota, v_mensaje);

    -- verificar
    if v_cuota is null and v_mensaje like '%Especie por cuenca%' then
        raise notice 'PRUEBA 11 PASÓ: cuota rechazada.';
    else
        raise notice 'PRUEBA 11 FALLÓ: cuota rechazada. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 12: cambiar la cuenca de una faena traslada el saldo
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_cien          integer;
    v_boca          integer;
    v_caribe        integer;
    v_cuota         integer;
    v_captura       integer;
    v_mensaje       varchar;
    v_magdalena     integer;
    v_destino       integer;
begin
    -- preparar
    select f.id into v_cien
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';
    select id into v_boca from especies where nombre_comun = 'Bocachico';
    select id into v_caribe from cuencas where nombre = 'Caribe';
    select id into v_magdalena from cuencas where nombre = 'Magdalena';
    call p_registra_cuota(v_boca, v_caribe, date '2026-12-01', date '2026-12-31', 100, v_cuota, v_mensaje);
    call p_registra_cuota(v_boca, v_magdalena, date '2026-12-01', date '2026-12-31', 500, v_destino, v_mensaje);
    call p_registra_captura(v_cien, 35, v_boca, 3, 30,
                            timestamp '2026-12-01 08:00', 'Prueba unitaria', v_captura, v_mensaje);
    if v_captura is null then
        raise notice 'PRUEBA 12 FALLÓ: no se pudo preparar la captura: %', v_mensaje;
        return;
    end if;

    -- ejecutar: las especies de la faena que no están en el Magdalena, como el
    -- jurel, se retiran primero para que la faena pueda cambiar de cuenca
    delete from capturas
    where faena_id = v_cien
      and especie_id in (select ec.especie_id from especies_cuencas ec
                         where ec.cuenca_id = v_caribe
                           and not f_especie_en_cuenca(ec.especie_id, v_magdalena));

    update faenas
    set municipio_id = (select municipio_id from embarcaciones where matricula = 'MAG-003')
    where id = v_cien;

    -- verificar
    if (select kg_restante from cuotas_especies where id = v_cuota) = 100 and (select kg_restante from cuotas_especies where id = v_destino) = 470 then
        raise notice 'PRUEBA 12 PASÓ: el Caribe vuelve a 100 y el Magdalena baja a 470.';
    else
        raise notice 'PRUEBA 12 FALLÓ: el Caribe vuelve a 100 y el Magdalena baja a 470. Último mensaje: %', v_mensaje;
    end if;
end;
$$;

rollback;

-- -----------------------------------------------------------------------------
-- PRUEBA 13: al revertir la transacción no quedan captura ni descuento
-- El savepoint separa la preparación de la operación que se revierte.
-- -----------------------------------------------------------------------------

begin;

-- preparar
do $$
declare
    v_especie       integer;
    v_cuota         integer;
    v_mensaje       varchar;
begin
    select id into v_especie from especies where nombre_comun = 'Cojinoa';

    call p_registra_cuota(v_especie, null, date '2026-12-01', date '2026-12-31', 100,
                          v_cuota, v_mensaje);
end;
$$;

savepoint sp_operacion;

-- ejecutar
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
select f.id, 35, e.id, 3, 30, timestamp '2026-12-01 08:00', 'Prueba de reversión'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies      e   on e.nombre_comun = 'Cojinoa'
where emb.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';

rollback to savepoint sp_operacion;

-- verificar
do $$
declare
    v_capturas      integer;
    v_saldo         numeric;
begin
    select count(*) into v_capturas from capturas where observaciones = 'Prueba de reversión';

    select q.kg_restante into v_saldo
    from cuotas_especies q join especies e on e.id = q.especie_id
    where e.nombre_comun = 'Cojinoa' and q.periodo_inicio = date '2026-12-01';

    if v_capturas = 0 and v_saldo = 100 then
        raise notice 'PRUEBA 13 PASÓ: sin captura y saldo 100.';
    else
        raise notice 'PRUEBA 13 FALLÓ: % capturas y saldo %.', v_capturas, v_saldo;
    end if;
end;
$$;

rollback;
