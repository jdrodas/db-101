-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 5: Transacciones, concurrencia y pruebas
-- Archivo: 05_transactions.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar los scripts 00 a 04 de esta unidad.

-- Propósito:
-- Ver cuándo un cambio queda y cuándo se revierte.
--      begin                  inicia una transacción
--      commit                 confirma todos sus cambios
--      rollback               revierte todos sus cambios
--      savepoint              marca un punto dentro de la transacción
--      rollback to savepoint  revierte solo lo posterior a la marca
--
-- Ejecutar por secciones, en orden y una sola vez, fuera de cualquier otra
-- transacción. En el IDE, no usar el modo de confirmación automática, hacerlo manual
-- pues begin, commit y rollback son los que controlan las transacciones.
--
-- Los bloques do buscan los identificadores por nombre, porque call no admite
-- subconsultas en sus parámetros.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Registrar las cuotas de agosto y septiembre de 2026
-- Resultado esperado:
--      Bocachico nacional      tope 500    saldo 400
--      Bocachico Caribe        tope 150    saldo 110
--      Jurel Caribe            tope  50    saldo  30
--      Bocachico Magdalena     rechazada: ya se capturaron 60 kg y el tope es 50
--      Bocachico nacional      rechazada: cruza con la primera
-- -----------------------------------------------------------------------------

do $$
declare
    v_fila      record;
    v_cuota_id  integer;
    v_mensaje   varchar;
begin
    for v_fila in
        select e.id as especie_id, c.id as cuenca_id, v.*
        from (values
            (1, 'Bocachico', null,        date '2026-08-01', date '2026-09-30', 500),
            (2, 'Bocachico', 'Caribe',    date '2026-08-01', date '2026-09-30', 150),
            (3, 'Jurel',     'Caribe',    date '2026-08-01', date '2026-09-30',  50),
            (4, 'Bocachico', 'Magdalena', date '2026-08-01', date '2026-09-30',  50),
            (5, 'Bocachico', null,        date '2026-09-01', date '2026-10-31', 200)
        ) as v (orden, nombre_especie, nombre_cuenca, inicio, fin, tope)
            left join cuencas c on c.nombre = v.nombre_cuenca
            join especies e on e.nombre_comun = v.nombre_especie
        -- El jurel se distingue por la cuenca donde está registrado
        where v.nombre_especie <> 'Jurel'
           or exists (select 1 from especies_cuencas ec
                      where ec.especie_id = e.id and ec.cuenca_id = c.id)
        order by v.orden
    loop
        call p_registra_cuota(v_fila.especie_id, v_fila.cuenca_id, v_fila.inicio, v_fila.fin,
                              v_fila.tope, v_cuota_id, v_mensaje);

        raise notice '% (%): %', v_fila.nombre_especie,
            coalesce(v_fila.nombre_cuenca, 'nacional'), v_mensaje;
    end loop;
end;
$$;

-- Saldos. Esta consulta se repite en las secciones siguientes.
select e.nombre_comun as especie, coalesce(c.nombre, 'Nacional') as alcance,
       q.kg_autorizado, q.kg_restante
from cuotas_especies q
    join especies e on e.id = q.especie_id
    left join cuencas c on c.id = q.cuenca_id
order by e.nombre_comun, q.cuenca_id nulls first;


-- -----------------------------------------------------------------------------
-- 2. Éxito: la captura y los descuentos se confirman juntos
-- Se registran 30 kg de bocachico en la faena de CIEN-001.
-- Resultado esperado: nacional 370, Caribe 80.
-- -----------------------------------------------------------------------------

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

    select id into v_especie_id from especies where nombre_comun = 'Bocachico';

    call p_registra_captura(v_faena_id, 35, v_especie_id, 3, 30,
                            timestamp '2026-08-03 11:00:00', 'Transacción confirmada',
                            v_captura_id, v_mensaje);
    raise notice '%', v_mensaje;
end;
$$;

commit;

-- Ejecutar la consulta de saldos de la sección 1.


-- -----------------------------------------------------------------------------
-- 3. Fallo controlado: el procedimiento rechaza y no cambia nada
-- Se piden 40 kg de jurel y la cuota tiene 30.
-- Resultado esperado: mensaje "Rechazado. Cuota insuficiente..." y saldo 30.
-- -----------------------------------------------------------------------------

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

    select e.id into v_especie_id
    from especies e
        join especies_cuencas ec on ec.especie_id = e.id
        join cuencas c on c.id = ec.cuenca_id
    where e.nombre_comun = 'Jurel' and c.nombre = 'Caribe';

    call p_registra_captura(v_faena_id, 35, v_especie_id, 6, 40,
                            timestamp '2026-08-03 11:30:00', 'Supera la cuota',
                            v_captura_id, v_mensaje);
    raise notice '%', v_mensaje;
end;
$$;


-- -----------------------------------------------------------------------------
-- 4. Atomicidad: un error cancela toda la transacción
-- Dos capturas de jurel con sentencias directas: la primera (10 kg) es válida y
-- la segunda (25 kg) ya no cabe en los 20 kg que quedan.
-- Ejecutar una instrucción a la vez.
-- Resultado esperado: la segunda falla y la transacción queda abortada; no se
-- guarda ninguna de las dos y el saldo sigue en 30.
-- -----------------------------------------------------------------------------

begin;

insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
select f.id, 35, e.id, 6, 10, timestamp '2026-08-03 12:00:00', 'Atomicidad'
from faenas f
    join embarcaciones    emb on emb.id = f.embarcacion_id
    join municipios       m   on m.id = f.municipio_id
    join especies_cuencas ec  on ec.cuenca_id = m.cuenca_id
    join especies         e   on e.id = ec.especie_id and e.nombre_comun = 'Jurel'
where emb.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';

insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
select f.id, 35, e.id, 6, 25, timestamp '2026-08-03 12:30:00', 'Atomicidad'
from faenas f
    join embarcaciones    emb on emb.id = f.embarcacion_id
    join municipios       m   on m.id = f.municipio_id
    join especies_cuencas ec  on ec.cuenca_id = m.cuenca_id
    join especies         e   on e.id = ec.especie_id and e.nombre_comun = 'Jurel'
where emb.matricula = 'CIEN-001' and f.fecha_salida = timestamp '2026-08-03 05:00:00';

-- En una transacción abortada, commit también revierte: responde ROLLBACK.
commit;

-- Resultado esperado: 0
select count(*) from capturas where observaciones = 'Atomicidad';


-- -----------------------------------------------------------------------------
-- 5. rollback deliberado: "registrada" no significa confirmada
-- Resultado esperado: el procedimiento informa éxito y, después del rollback,
-- no existe la captura y los saldos siguen en 370 y 80.
-- -----------------------------------------------------------------------------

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

    select id into v_especie_id from especies where nombre_comun = 'Bocachico';

    call p_registra_captura(v_faena_id, 56, v_especie_id, 3, 25,
                            timestamp '2026-08-03 13:00:00', 'Será revertida',
                            v_captura_id, v_mensaje);
    raise notice '%', v_mensaje;
end;
$$;

rollback;

-- Resultado esperado: 0
select count(*) from capturas where observaciones = 'Será revertida';


-- -----------------------------------------------------------------------------
-- 6. savepoint: conservar una parte de la transacción
-- Se registra una captura de 10 kg, se marca un punto y se intenta otra que no
-- cabe. Se vuelve a la marca y se confirma la primera.
-- Ejecutar una instrucción a la vez.
-- Resultado esperado: nacional 360, Caribe 70.
-- -----------------------------------------------------------------------------

begin;

insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
select f.id, 56, e.id, 3, 10, timestamp '2026-08-03 14:00:00', 'Antes del savepoint'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies      e   on e.nombre_comun = 'Bocachico'
where emb.matricula = 'BAQ-001' and f.fecha_salida = timestamp '2026-08-03 05:30:00';

savepoint sp_segunda_captura;

insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
select f.id, 56, e.id, 3, 200, timestamp '2026-08-03 14:30:00', 'Después del savepoint'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies      e   on e.nombre_comun = 'Bocachico'
where emb.matricula = 'BAQ-001' and f.fecha_salida = timestamp '2026-08-03 05:30:00';

rollback to savepoint sp_segunda_captura;

commit;

-- Ejecutar la consulta de saldos de la sección 1.


-- -----------------------------------------------------------------------------
-- 7. Corregir y borrar ajustan el saldo
-- Sobre la captura de la sección 6: de 10 a 25 kg, y luego se borra.
-- Resultado esperado (nacional y Caribe): 345 y 55; después 370 y 80. El
-- rollback final deja 360 y 70.
-- -----------------------------------------------------------------------------

begin;

do $$
declare
    v_captura_id    integer;
    v_mensaje       varchar;
begin
    select id into v_captura_id from capturas where observaciones = 'Antes del savepoint';

    call p_actualiza_captura(v_captura_id, 25, null, v_mensaje);
    raise notice '%', v_mensaje;
end;
$$;

-- Ejecutar la consulta de saldos de la sección 1.

do $$
declare
    v_captura_id    integer;
    v_mensaje       varchar;
begin
    select id into v_captura_id from capturas where observaciones = 'Antes del savepoint';

    call p_elimina_captura(v_captura_id, v_mensaje);
    raise notice '%', v_mensaje;
end;
$$;

-- Ejecutar la consulta de saldos de la sección 1.

rollback;


-- -----------------------------------------------------------------------------
-- 8. Cambiar la cuenca de una faena traslada el saldo
-- La faena de BAQ-001 pasa a Magangué (Magdalena): la cuota del Caribe
-- recupera sus 10 kg y la nacional no cambia.
-- Resultado esperado: nacional 360, Caribe 80. El rollback deja 360 y 70.
-- -----------------------------------------------------------------------------

begin;

update faenas
set municipio_id = (select municipio_id from embarcaciones where matricula = 'MAG-003')
where fecha_salida = timestamp '2026-08-03 05:30:00'
  and embarcacion_id = (select id from embarcaciones where matricula = 'BAQ-001');

-- Ejecutar la consulta de saldos de la sección 1.

rollback;


-- -----------------------------------------------------------------------------
-- 9. Consistencia: el saldo nunca es negativo y la cuota no cambia
-- Cada sentencia debe fallar. Ejecutar de forma independiente.
-- -----------------------------------------------------------------------------

-- Restricción check del saldo
update cuotas_especies set kg_restante = -1 where cuenca_id is not null;

-- Cuota fija
update cuotas_especies set kg_autorizado = 1000 where cuenca_id is null;
