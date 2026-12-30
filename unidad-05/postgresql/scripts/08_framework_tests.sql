-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 5: Transacciones, concurrencia y pruebas
-- Archivo: 08_framework_tests.sql

-- Importante:
-- Este script es opcional y requiere instalar pgTAP (sección 0).

-- Prerequisito:
-- Ejecutar los scripts 00 a 04 de esta unidad. Ejecutar como pesca_usr, fuera
-- de cualquier otra transacción y en una sola conexión.

-- Propósito:
-- Las mismas 13 pruebas de 07_unit_tests.sql, escritas con el framework pgTAP,
-- para comparar las dos formas. pgTAP aporta:
--      plan(n)         cuántas verificaciones se esperan
--      ok, is          condición verdadera, valor igual al esperado
--      matches         texto que cumple una expresión regular
--      throws_like     la sentencia debe fallar con ese mensaje
--      finish()        avisa si algo no coincide con el plan
-- Cada verificación responde "ok" o "not ok" en el resultado de su select.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 0. Instalación (una sola vez por contenedor). No requiere reiniciarlo.
--
-- a) En la terminal del equipo anfitrión, instalar el paquete como root:
--      docker exec -u root pgsql-pesca bash -c "apt-get update && apt-get install -y postgresql-19-pgtap"
--
-- b) En pesca_db, con el usuario postgres, quitar los comentarios y ejecutar:
--      create schema pgtap;
--      create extension pgtap schema pgtap;
--      grant usage on schema pgtap to pesca_usr;
--
-- Para desinstalar, con el usuario postgres:
--      drop extension pgtap;
--      drop schema pgtap;
--
-- El paquete queda en el contenedor aunque se detenga o reinicie. Si el
-- contenedor se elimina y se crea de nuevo, hay que repetir el paso a).
-- -----------------------------------------------------------------------------

set search_path = public, pgtap;


-- -----------------------------------------------------------------------------
-- 1. Funciones de apoyo
-- Son temporales (pg_temp): desaparecen al cerrar la conexión y no cambian el
-- modelo. Las cuotas de prueba son de diciembre de 2026.
-- -----------------------------------------------------------------------------

create or replace function pg_temp.especie(p_nombre varchar)
returns integer language sql as $$
    select id from especies where nombre_comun = p_nombre;
$$;

create or replace function pg_temp.cuenca(p_nombre varchar)
returns integer language sql as $$
    select id from cuencas where nombre = p_nombre;
$$;

create or replace function pg_temp.faena(p_matricula varchar)
returns integer language sql as $$
    select f.id
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = p_matricula
      and f.fecha_salida >= case when p_matricula = 'CART-002'
                                 then timestamp '2026-06-10' else timestamp '2026-08-03' end
    order by f.fecha_salida
    limit 1;
$$;

-- Registra una cuota y retorna el mensaje del procedimiento. Sin cuenca, es nacional.
create or replace function pg_temp.cuota(
    p_especie varchar, p_cuenca varchar, p_tope numeric,
    p_inicio date default date '2026-12-01', p_fin date default date '2026-12-31'
)
returns varchar language plpgsql as $$
declare
    v_id        integer;
    v_mensaje   varchar;
begin
    call p_registra_cuota(pg_temp.especie(p_especie), pg_temp.cuenca(p_cuenca),
                          p_inicio, p_fin, p_tope, v_id, v_mensaje);
    return v_mensaje;
end;
$$;

-- Registra una captura y retorna el mensaje del procedimiento
create or replace function pg_temp.captura(
    p_matricula varchar, p_pescador integer, p_especie varchar, p_kg numeric,
    p_fecha_hora timestamp default timestamp '2026-12-01 08:00'
)
returns varchar language plpgsql as $$
declare
    v_id        integer;
    v_mensaje   varchar;
begin
    call p_registra_captura(pg_temp.faena(p_matricula), p_pescador, pg_temp.especie(p_especie),
                            3, p_kg, p_fecha_hora, 'Prueba pgTAP', v_id, v_mensaje);
    return v_mensaje;
end;
$$;

-- Saldo de la cuota de prueba de una especie y alcance
create or replace function pg_temp.saldo(p_especie varchar, p_cuenca varchar)
returns numeric language sql as $$
    select kg_restante
    from cuotas_especies
    where especie_id = pg_temp.especie(p_especie)
      and cuenca_id is not distinct from pg_temp.cuenca(p_cuenca)
      and periodo_inicio >= case when p_especie = 'Lisa'
                                 then date '2026-06-01' else date '2026-12-01' end;
$$;

-- Identificador de la última captura de las pruebas
create or replace function pg_temp.ultima_captura()
returns integer language sql as $$
    select max(id) from capturas where observaciones = 'Prueba pgTAP';
$$;

-- Ejecutan los procedimientos de corrección y borrado
create or replace function pg_temp.corrige(p_kg numeric, p_especie varchar)
returns varchar language plpgsql as $$
declare
    v_mensaje   varchar;
begin
    call p_actualiza_captura(pg_temp.ultima_captura(), p_kg, pg_temp.especie(p_especie), v_mensaje);
    return v_mensaje;
end;
$$;

create or replace function pg_temp.elimina()
returns varchar language plpgsql as $$
declare
    v_mensaje   varchar;
begin
    call p_elimina_captura(pg_temp.ultima_captura(), v_mensaje);
    return v_mensaje;
end;
$$;


-- -----------------------------------------------------------------------------
-- 2. Pruebas
-- Cada una va entre begin y rollback: no dejan datos y el orden no importa.
-- -----------------------------------------------------------------------------

-- PRUEBA 1: una captura dentro de la cuota se registra y descuenta
begin;
select plan(2);
select matches(pg_temp.cuota('Bocachico', 'Caribe', 100), '^Cuota', '1. se registra la cuota');
select pg_temp.captura('CIEN-001', 35, 'Bocachico', 30);
select is(pg_temp.saldo('Bocachico', 'Caribe'), 70.00, '1. el saldo queda en 70');
select * from finish();
rollback;

-- PRUEBA 2: una captura mayor que el saldo se rechaza, por procedimiento o directa
begin;
select plan(3);
select pg_temp.cuota('Bocachico', 'Caribe', 20);
select matches(pg_temp.captura('CIEN-001', 35, 'Bocachico', 30),
               'Cuota insuficiente', '2. el procedimiento la rechaza');
select throws_like(
    $$insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
      values (pg_temp.faena('CIEN-001'), 35, pg_temp.especie('Bocachico'), 3, 30, '2026-12-01 09:00')$$,
    'Cuota insuficiente%', '2. la sentencia directa falla');
select is(pg_temp.saldo('Bocachico', 'Caribe'), 20.00, '2. el saldo no cambia');
select * from finish();
rollback;

-- PRUEBA 3: una captura sin cuota se registra
begin;
select plan(1);
select matches(pg_temp.captura('CIEN-001', 35, 'Cojinoa', 5), 'Sin cuota', '3. se registra sin cuota');
select * from finish();
rollback;

-- PRUEBA 4: la cuota nacional y la de cuenca se descuentan juntas
begin;
select plan(3);
select pg_temp.cuota('Bocachico', null, 100);
select pg_temp.cuota('Bocachico', 'Caribe', 50);
select pg_temp.captura('CIEN-001', 35, 'Bocachico', 30);
select matches(pg_temp.captura('BAQ-001', 56, 'Bocachico', 30, '2026-12-01 09:00'),
               'Cuota insuficiente', '4. la segunda no cabe en la del Caribe');
select is(pg_temp.saldo('Bocachico', null), 70.00, '4. nacional en 70');
select is(pg_temp.saldo('Bocachico', 'Caribe'), 20.00, '4. Caribe en 20');
select * from finish();
rollback;

-- PRUEBA 5: corregir el peso y la especie ajusta los saldos
begin;
select plan(3);
select pg_temp.cuota('Bocachico', 'Caribe', 100);
select pg_temp.cuota('Cojinoa', 'Caribe', 100);
select pg_temp.captura('CIEN-001', 35, 'Bocachico', 30);
select pg_temp.corrige(40, null);
select is(pg_temp.saldo('Bocachico', 'Caribe'), 60.00, '5. con el nuevo peso queda 60');
select pg_temp.corrige(null, 'Cojinoa');
select is(pg_temp.saldo('Bocachico', 'Caribe'), 100.00, '5. la especie anterior recupera su saldo');
select is(pg_temp.saldo('Cojinoa', 'Caribe'), 60.00, '5. la nueva especie descuenta');
select * from finish();
rollback;

-- PRUEBA 6: borrar una captura devuelve el saldo
begin;
select plan(1);
select pg_temp.cuota('Bocachico', 'Caribe', 100);
select pg_temp.captura('CIEN-001', 35, 'Bocachico', 30);
select pg_temp.elimina();
select is(pg_temp.saldo('Bocachico', 'Caribe'), 100.00, '6. saldo de nuevo en 100');
select * from finish();
rollback;

-- PRUEBA 7: una cuota nueva descuenta las capturas previas o se rechaza
begin;
select plan(3);
select pg_temp.captura('CIEN-001', 35, 'Bocachico', 30);
select matches(pg_temp.cuota('Bocachico', null, 20), 'ya se capturaron', '7. tope 20 rechazado');
select matches(pg_temp.cuota('Bocachico', 'Caribe', 100), '^Cuota', '7. tope 100 aceptado');
select is(pg_temp.saldo('Bocachico', 'Caribe'), 70.00, '7. saldo inicial 70');
select * from finish();
rollback;

-- PRUEBA 8: no se admiten cuotas cruzadas del mismo alcance
begin;
select plan(1);
select pg_temp.cuota('Bocachico', 'Caribe', 100);
select matches(pg_temp.cuota('Bocachico', 'Caribe', 50, '2026-12-15', '2027-01-15'),
               'Cuotas cruzadas', '8. la segunda cuota se rechaza');
select * from finish();
rollback;

-- PRUEBA 9: una captura en veda se rechaza y no cambia el saldo
begin;
select plan(2);
select pg_temp.cuota('Lisa', 'Caribe', 100, '2026-06-01', '2026-06-30');
select matches(pg_temp.captura('CART-002', 47, 'Lisa', 5, '2026-06-10 09:00'),
               'Veda', '9. rechazada por veda');
select is(pg_temp.saldo('Lisa', 'Caribe'), 100.00, '9. el saldo no cambia');
select * from finish();
rollback;

-- PRUEBA 10: una especie fuera de la cuenca se rechaza y no cambia el saldo
begin;
select plan(2);
select pg_temp.cuota('Doncella', null, 100);
select matches(pg_temp.captura('CIEN-001', 35, 'Doncella', 5),
               'Especie por cuenca', '10. captura rechazada');
select is(pg_temp.saldo('Doncella', null), 100.00, '10. el saldo no cambia');
select * from finish();
rollback;

-- PRUEBA 11: no se registra una cuota de cuenca para una especie ausente
begin;
select plan(1);
select matches(pg_temp.cuota('Doncella', 'Caribe', 100),
               'Especie por cuenca', '11. cuota rechazada');
select * from finish();
rollback;

-- PRUEBA 12: cambiar la cuenca de una faena traslada el saldo
begin;
select plan(3);
select pg_temp.cuota('Bocachico', 'Caribe', 100);
select pg_temp.cuota('Bocachico', 'Magdalena', 500);
select pg_temp.captura('CIEN-001', 35, 'Bocachico', 30);

-- Se retiran las especies que no están en el Magdalena
delete from capturas
where faena_id = pg_temp.faena('CIEN-001')
  and not f_especie_en_cuenca(especie_id, pg_temp.cuenca('Magdalena'));

select lives_ok(
    $$update faenas
      set municipio_id = (select municipio_id from embarcaciones where matricula = 'MAG-003')
      where id = pg_temp.faena('CIEN-001')$$,
    '12. la faena cambia de cuenca');
select is(pg_temp.saldo('Bocachico', 'Caribe'), 100.00, '12. el Caribe recupera su saldo');
select is(pg_temp.saldo('Bocachico', 'Magdalena'), 470.00, '12. el Magdalena descuenta');
select * from finish();
rollback;

-- PRUEBA 13: al revertir la transacción no quedan captura ni descuento
begin;
select plan(2);
select pg_temp.cuota('Cojinoa', null, 100);
savepoint sp_operacion;
select pg_temp.captura('CIEN-001', 35, 'Cojinoa', 30);
rollback to savepoint sp_operacion;
select is((select count(*) from capturas where observaciones = 'Prueba pgTAP'),
          0::bigint, '13. no queda la captura');
select is(pg_temp.saldo('Cojinoa', null), 100.00, '13. el saldo vuelve a 100');
select * from finish();
rollback;
