-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 5: Transacciones, concurrencia y pruebas
-- Archivo: 06_isolation.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada instrucción en la sesión indicada.

-- Prerequisito:
-- Ejecutar los scripts 00 a 04 de esta unidad.

-- Propósito:
-- Observar en vivo qué ve una transacción de lo que hacen las demás, y cómo se
-- esperan entre sí.
--
-- Cómo trabajar:
--      - Abrir dos conexiones independientes: sesión A y sesión B (dos terminales
--        psql, o dos pestañas del IDE, cada una con su propia conexión).
--      - Ambas en confirmación automática: begin, commit y rollback controlan
--        las transacciones.
--      - Ejecutar los pasos en el orden numerado. No continuar si el paso dice
--        que la sesión queda esperando.
--
-- PostgreSQL ofrece read committed (por defecto), repeatable read y
-- serializable. Acepta read uncommitted, pero se comporta como read committed.
--
-- Algunos escenarios modifican kg_restante con update para mostrar el problema
-- sin intermediarios. En una aplicación el saldo solo lo cambian los triggers.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 0. Preparación (en cualquier sesión, una sola vez)
-- Dos cuotas de 100 kg para agosto y septiembre de 2026 en el Caribe: cojinoa y
-- mapalé.
-- -----------------------------------------------------------------------------

do $$
declare
    v_especie       record;
    v_cuota_id      integer;
    v_mensaje       varchar;
begin
    for v_especie in
        select e.id as especie_id, c.id as cuenca_id, e.nombre_comun
        from especies e
            cross join cuencas c
        where e.nombre_comun in ('Cojinoa', 'Mapalé')
          and c.nombre = 'Caribe'
        order by e.id
    loop
        call p_registra_cuota(v_especie.especie_id, v_especie.cuenca_id,
                              date '2026-08-01', date '2026-09-30', 100,
                              v_cuota_id, v_mensaje);
        raise notice '%: %', v_especie.nombre_comun, v_mensaje;
    end loop;
end;
$$;


-- -----------------------------------------------------------------------------
-- 1. Lectura sucia: ver un cambio sin confirmar
-- Resultado esperado: B ve 100. PostgreSQL no permite lecturas sucias.
-- -----------------------------------------------------------------------------

-- [1] Sesión A
begin;
update cuotas_especies set kg_restante = 10
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');

-- [2] Sesión B
begin transaction isolation level read uncommitted;
select kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');
commit;

-- [3] Sesión A
rollback;


-- -----------------------------------------------------------------------------
-- 2. Lectura no repetible: el mismo dato cambia dentro de una transacción
-- Resultado esperado: con read committed A lee 100 y después 80; con
-- repeatable read lee 100 las dos veces.
-- -----------------------------------------------------------------------------

-- [1] Sesión A
begin transaction isolation level read uncommitted;
select kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');

-- [2] Sesión B (se confirma de inmediato)
update cuotas_especies set kg_restante = 80
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');

-- [3] Sesión A
select kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');
commit;

-- [4] Sesión B: restaurar
update cuotas_especies set kg_restante = 100
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');

-- Repetir [1] a [4] cambiando en [1] read committed por repeatable read.


-- -----------------------------------------------------------------------------
-- 3. Actualización perdida: dos sesiones calculan con el mismo saldo
-- A quiere descontar 30 y B 50. El saldo correcto sería 20.
-- Resultado esperado: queda en 50; el descuento de A se perdió.
-- -----------------------------------------------------------------------------

-- [1] Sesión A: lee 100
begin;
select kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');

-- [2] Sesión B: también lee 100
begin;
select kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');

-- [3] Sesión A: escribe 100 - 30
update cuotas_especies set kg_restante = 70
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');
commit;

-- [4] Sesión B: escribe 100 - 50
update cuotas_especies set kg_restante = 50
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');
commit;

-- [5] Cualquier sesión: consultar y restaurar
select kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');

update cuotas_especies set kg_restante = 100
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');


-- -----------------------------------------------------------------------------
-- 4. La solución con bloqueo: select ... for update
-- Resultado esperado: B espera a A, lee 70 y puede calcular bien: 20.
-- -----------------------------------------------------------------------------

-- [1] Sesión A
begin;
select kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa')
for update;

-- [2] Sesión B: queda esperando
begin;
select kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa')
for update;

-- [3] Sesión A: al confirmar, B recibe 70
update cuotas_especies set kg_restante = 70
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');
commit;

-- [4] Sesión B
update cuotas_especies set kg_restante = 20
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');
commit;

-- [5] Cualquier sesión: restaurar
update cuotas_especies set kg_restante = 100
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');


-- -----------------------------------------------------------------------------
-- 5. La solución con aislamiento: repeatable read
-- Sin for update, PostgreSQL detecta que la fila cambió y cancela a B.
-- Resultado esperado: el paso [4] falla con "could not serialize access due to
-- concurrent update". B debe revertir y repetir la transacción completa.
-- serializable responde igual en este caso.
-- -----------------------------------------------------------------------------

-- [1] Sesión A
begin transaction isolation level repeatable read;
select kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');

-- [2] Sesión B
begin transaction isolation level repeatable read;
select kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');

-- [3] Sesión A
update cuotas_especies set kg_restante = 70
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');
commit;

-- [4] Sesión B
update cuotas_especies set kg_restante = 50
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');

rollback;

-- [5] Cualquier sesión: restaurar
update cuotas_especies set kg_restante = 100
where especie_id = (select id from especies where nombre_comun = 'Cojinoa');


-- -----------------------------------------------------------------------------
-- 6. Lectura fantasma: aparecen filas nuevas al repetir una consulta
-- Resultado esperado: con read committed A cuenta 0 y después 1.
-- Con repeatable read contaría lo mismo las dos veces: en PostgreSQL ese nivel
-- también evita los fantasmas.
-- -----------------------------------------------------------------------------

-- [1] Sesión A
begin;
select count(*) from capturas
where especie_id = (select id from especies where nombre_comun = 'Cojinoa')
  and fecha_hora >= timestamp '2026-08-01';

-- [2] Sesión B: registra 10 kg de cojinoa en la faena de BAQ-001
do $$
declare
    v_faena_id      integer;
    v_especie_id    integer;
    v_captura_id    integer;
    v_mensaje       varchar;
begin
    select f.id into v_faena_id
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'BAQ-001' and f.fecha_salida = timestamp '2026-08-03 05:30:00';

    select id into v_especie_id from especies where nombre_comun = 'Cojinoa';

    call p_registra_captura(v_faena_id, 56, v_especie_id, 3, 10,
                            timestamp '2026-08-04 08:00:00', 'Aislamiento: fantasma',
                            v_captura_id, v_mensaje);
    raise notice '%', v_mensaje;
end;
$$;

-- [3] Sesión A
select count(*) from capturas
where especie_id = (select id from especies where nombre_comun = 'Cojinoa')
  and fecha_hora >= timestamp '2026-08-01';
commit;


-- -----------------------------------------------------------------------------
-- 7. Dos registros simultáneos contra la misma cuota
-- Faenas distintas, misma cuota. Quedan 90 kg: A pide 60 y B pide 50.
-- Resultado esperado: B espera; cuando A confirma, B se rechaza porque quedan
-- 30 kg.
-- -----------------------------------------------------------------------------

-- [1] Sesión A: CIEN-001 registra 60 kg y NO confirma
begin;

do $$
declare
    v_faena_id      integer;
    v_especie_id    integer;
    v_captura_id    integer;
    v_mensaje       varchar;
begin
    select f.id into v_faena_id
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';

    select id into v_especie_id from especies where nombre_comun = 'Cojinoa';

    call p_registra_captura(v_faena_id, 35, v_especie_id, 3, 60,
                            timestamp '2026-08-04 09:00:00', 'Aislamiento: sesión A',
                            v_captura_id, v_mensaje);
    raise notice '%', v_mensaje;
end;
$$;

-- [2] Sesión B: BAQ-001 pide 50 kg y queda esperando
begin;

do $$
declare
    v_faena_id      integer;
    v_especie_id    integer;
    v_captura_id    integer;
    v_mensaje       varchar;
begin
    select f.id into v_faena_id
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'BAQ-001' and f.fecha_salida = timestamp '2026-08-03 05:30:00';

    select id into v_especie_id from especies where nombre_comun = 'Cojinoa';

    call p_registra_captura(v_faena_id, 56, v_especie_id, 3, 50,
                            timestamp '2026-08-04 09:10:00', 'Aislamiento: sesión B',
                            v_captura_id, v_mensaje);
    raise notice '%', v_mensaje;
end;
$$;

-- [3] Sesión A
commit;

-- [4] Sesión B
commit;


-- -----------------------------------------------------------------------------
-- 8. Deadlock: cada sesión espera una fila que tiene la otra
-- Resultado esperado: en el paso [4], después de un segundo (deadlock_timeout),
-- PostgreSQL cancela una de las dos con "deadlock detected". La otra continúa.
-- -----------------------------------------------------------------------------

-- [1] Sesión A: bloquea la cuota de cojinoa
begin;
select id, kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa')
for update;

-- [2] Sesión B: bloquea la cuota de mapalé
begin;
select id, kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Mapalé')
for update;

-- [3] Sesión A: pide la de mapalé y queda esperando
select id, kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Mapalé')
for update;

-- [4] Sesión B: pide la de cojinoa y se produce el deadlock
select id, kg_restante from cuotas_especies
where especie_id = (select id from especies where nombre_comun = 'Cojinoa')
for update;

-- [5] Ambas sesiones
rollback;

-- Cómo se evita: todas las transacciones bloquean en el mismo orden. Repetir
-- ejecutando en cada sesión esta consulta entre begin y commit: la segunda
-- espera a la primera y no hay deadlock.
select id, kg_restante from cuotas_especies
where especie_id in (select id from especies where nombre_comun in ('Cojinoa', 'Mapalé'))
order by id
for update;


-- -----------------------------------------------------------------------------
-- 9. Limpieza (en cualquier sesión, sin transacciones abiertas)
-- Borra las capturas y las cuotas de este script, para poder repetirlo.
-- -----------------------------------------------------------------------------

delete from capturas where observaciones like 'Aislamiento:%';

delete from cuotas_especies
where especie_id in (select id from especies where nombre_comun in ('Cojinoa', 'Mapalé'))
  and periodo_inicio = date '2026-08-01';
