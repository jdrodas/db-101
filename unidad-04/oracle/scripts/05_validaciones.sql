-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Oracle AI Database 26ai Free

-- Unidad 4: Lógica almacenada
-- Archivo: 05_validaciones.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Ejecutar los scripts 00 a 04 de esta unidad.

-- Propósito:
-- Comprobar qué permite y qué impide la base de datos.
--   Sección 1: sentencias directas. Los triggers deben rechazarlas.
--   Sección 2: el ciclo de una faena con los procedimientos.
--   Sección 3: rechazos y mensajes de los procedimientos.
-- Las secciones 2 y 3 terminan en rollback: no dejan datos y se pueden repetir.
-- Los procedimientos se llaman desde bloques anónimos (declare ... begin ...
-- end;) y los mensajes se muestran con dbms_output: hay que activar la salida
-- del cliente (en SQL*Plus, set serveroutput on).
--
-- El cliente debe tener desactivado el autocommit (SQL*Plus lo tiene así): de
-- lo contrario, los rollback no descartan nada.
--
-- Nota: con los triggers activos, algunas pruebas de 02_validaciones.sql de la
-- unidad 3 (las que insertan en faenas cerradas) ahora se rechazan.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Sentencias directas: cada una debe fallar con la validación indicada.
-- Ejecutar de forma independiente. El rollback final descarta la faena de la
-- última prueba.
-- -----------------------------------------------------------------------------

-- Especie por cuenca: la doncella no está registrada en el Caribe
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 54, e.id, 6, 5, timestamp '2026-04-15 09:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = 'Doncella'
where emb.matricula = 'STA-002' and f.fecha_salida = timestamp '2026-04-15 05:00:00';

-- Capacidad de personas: la canoa es para 2 personas; el segundo de estos pescadores ya no cabe
insert into faenas_pescadores (faena_id, pescador_id)
select (select f.id from faenas f join embarcaciones e on e.id = f.embarcacion_id
            where e.matricula = 'STA-002' and f.fecha_salida = timestamp '2026-04-15 05:00:00'), p.id
from pescadores p
where p.id in (9, 35);

-- Capacidad de carga: quedan 50 kg disponibles en la canoa
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 54, e.id, 6, 60, timestamp '2026-04-15 09:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = 'Bocachico'
where emb.matricula = 'STA-002' and f.fecha_salida = timestamp '2026-04-15 05:00:00';

-- Período de la faena: captura anterior a la salida
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 54, e.id, 6, 5, timestamp '2026-04-15 04:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = 'Bocachico'
where emb.matricula = 'STA-002' and f.fecha_salida = timestamp '2026-04-15 05:00:00';

-- Pescador ocupado: el pescador 20 sigue en la faena de MAG-001
insert into faenas_pescadores (faena_id, pescador_id)
values ((select f.id from faenas f join embarcaciones e on e.id = f.embarcacion_id
            where e.matricula = 'LOR-002' and f.fecha_salida = timestamp '2026-06-10 05:30:00'), 20);

-- Embarcación ocupada: MAG-001 tiene una faena abierta
insert into faenas (embarcacion_id, municipio_id, fecha_salida)
select id, municipio_id, timestamp '2026-05-02 05:00:00'
from embarcaciones
where matricula = 'MAG-001';

-- Veda vigente, veda por cuenca: bocachico en el Magdalena en abril
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 20, e.id, 6, 5, timestamp '2026-04-15 09:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = 'Bocachico'
where emb.matricula = 'MAG-001' and f.fecha_salida = timestamp '2026-04-10 06:00:00';

-- Veda vigente, veda nacional: lisa en junio en el Caribe
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 47, e.id, 6, 5, timestamp '2026-06-10 09:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = 'Lisa'
where emb.matricula = 'CART-002' and f.fecha_salida = timestamp '2026-06-10 05:00:00';

-- Veda vigente, veda nacional: lisa en junio en el Sinú
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 5, e.id, 6, 5, timestamp '2026-06-10 09:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = 'Lisa'
where emb.matricula = 'LOR-002' and f.fecha_salida = timestamp '2026-06-10 05:30:00';

-- Faena cerrada: registrar una captura en una faena cerrada
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 47, e.id, 6, 2, timestamp '2026-04-01 10:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = 'Bocachico'
where emb.matricula = 'CART-002' and f.fecha_salida = timestamp '2026-04-01 05:00:00';

-- Faena cerrada: borrar una captura de una faena cerrada
delete from capturas
where faena_id = (select f.id from faenas f join embarcaciones e on e.id = f.embarcacion_id
            where e.matricula = 'CART-002' and f.fecha_salida = timestamp '2026-04-01 05:00:00');

-- Faena cerrada: cambiar la fecha de una captura de una faena cerrada
update capturas set fecha_hora = fecha_hora + interval '1' minute
where faena_id = (select f.id from faenas f join embarcaciones e on e.id = f.embarcacion_id
            where e.matricula = 'CART-002' and f.fecha_salida = timestamp '2026-04-01 05:00:00');

-- Faena cerrada: reabrir una faena
update faenas set fecha_retorno = null
where id = (select f.id from faenas f join embarcaciones e on e.id = f.embarcacion_id
            where e.matricula = 'CART-002' and f.fecha_salida = timestamp '2026-04-01 05:00:00');

-- Faena cerrada: cambiar la tripulación de una faena cerrada
insert into faenas_pescadores (faena_id, pescador_id)
select f.id, 9
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
where e.matricula = 'CART-002' and f.fecha_salida = timestamp '2026-04-01 05:00:00';

-- Faena cerrada: registrar una faena ya cerrada
insert into faenas (embarcacion_id, municipio_id, fecha_salida, fecha_retorno)
select id, municipio_id, timestamp '2026-05-02 05:00:00', timestamp '2026-05-02 12:00:00'
from embarcaciones
where matricula = 'NUQ-003';

-- Tripulación requerida: cerrar una faena sin pescadores.
-- Ejecutar las dos sentencias: la primera se acepta y la segunda se rechaza
insert into faenas (embarcacion_id, municipio_id, fecha_salida)
select id, municipio_id, timestamp '2026-05-02 05:00:00'
from embarcaciones
where matricula = 'NUQ-003';

update faenas set fecha_retorno = timestamp '2026-05-02 12:00:00'
where fecha_salida = timestamp '2026-05-02 05:00:00';

rollback;


-- -----------------------------------------------------------------------------
-- 2. El ciclo de una faena con los procedimientos
-- NUQ-003 es una canoa (2 personas, 80 kg). Ejecutar el bloque, la consulta de
-- auditoría y el rollback.
-- -----------------------------------------------------------------------------

set serveroutput on

declare
    v_embarcacion   number;
    v_municipio     number;
    v_pargo         number;
    v_corvina       number;
    v_faena         number;
    v_captura       number;
    v_otra          number;
    v_mensaje       varchar2(500);

    procedure muestra(p_paso varchar2) is
    begin
        dbms_output.put_line(p_paso || ': ' || v_mensaje);
    end;
begin
    select id, municipio_id into v_embarcacion, v_municipio
    from embarcaciones where matricula = 'NUQ-003';
    select id into v_pargo from especies where nombre_comun = 'Pargo rojo';
    select id into v_corvina from especies where nombre_comun = 'Corvina';

    p_registra_faena(v_embarcacion, v_municipio, timestamp '2026-05-05 05:00:00', '23',
                     v_faena, v_mensaje);
    muestra('paso 1');

    p_registra_participante(v_faena, 9, v_mensaje);
    muestra('paso 2');

    p_registra_captura(v_faena, 23, v_pargo, 6, 30, timestamp '2026-05-05 08:00:00', null,
                       v_captura, v_mensaje);
    muestra('paso 3');

    p_registra_captura(v_faena, 9, v_corvina, 6, 20, timestamp '2026-05-05 09:00:00', null,
                       v_otra, v_mensaje);
    muestra('paso 4');
    dbms_output.put_line('kg disponibles: ' || f_calcula_capacidad_disponible(v_faena));

    -- Borrar devuelve la capacidad que ocupaba la captura
    p_elimina_captura(v_otra, v_mensaje);
    muestra('paso 5');

    p_cierra_faena(v_faena, timestamp '2026-05-05 13:00:00', v_mensaje);
    muestra('paso 6');

    -- Con la faena cerrada se puede corregir, pero no borrar
    p_actualiza_captura(v_captura, 28.5, v_corvina, v_mensaje);
    muestra('paso 7');

    p_elimina_captura(v_captura, v_mensaje);
    muestra('paso 8');
end;
/

-- La auditoría conserva todo: INSERT, INSERT, DELETE y UPDATE
select id, captura_id, operacion, especie_id_anterior, especie_id_nueva,
       cantidad_kg_anterior, cantidad_kg_nueva, usuario_bd, modificado_en
from auditoria_capturas
order by id;

rollback;


-- -----------------------------------------------------------------------------
-- 3. Rechazos de los procedimientos
-- El bloque no se interrumpe: cada procedimiento captura su excepción y responde
-- con un mensaje. Ejecutar el bloque y el rollback.
-- -----------------------------------------------------------------------------

declare
    v_embarcacion   number;
    v_municipio     number;
    v_sta           number;
    v_bocachico     number;
    v_doncella      number;
    v_atarraya      number;
    v_id            number;
    v_total         number;
    v_mensaje       varchar2(500);

    procedure muestra(p_caso varchar2) is
    begin
        dbms_output.put_line(p_caso || ': ' || v_mensaje);
    end;
begin
    select id, municipio_id into v_embarcacion, v_municipio
    from embarcaciones where matricula = 'NUQ-003';
    select f.id into v_sta
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'STA-002' and f.fecha_salida = timestamp '2026-04-15 05:00:00';
    select id into v_bocachico from especies where nombre_comun = 'Bocachico';
    select id into v_doncella from especies where nombre_comun = 'Doncella';
    select id into v_atarraya from metodos_pesca where nombre = 'Atarraya';

    p_registra_faena(v_embarcacion, v_municipio, timestamp '2026-05-05 05:00:00', '',
                     v_id, v_mensaje);
    muestra('sin pescadores');

    p_registra_faena(v_embarcacion, v_municipio, timestamp '2026-05-05 05:00:00', '23,nueve',
                     v_id, v_mensaje);
    muestra('lista mal escrita');

    -- Falla el tercero: tampoco quedan la faena ni los dos primeros
    p_registra_faena(v_embarcacion, v_municipio, timestamp '2026-05-05 05:00:00', '23,9,35',
                     v_id, v_mensaje);
    muestra('tres en una canoa de dos');
    select count(*) into v_total from faenas where embarcacion_id = v_embarcacion;
    dbms_output.put_line('faenas de NUQ-003: ' || v_total);

    p_registra_captura(v_sta, 9, v_bocachico, 6, 5, timestamp '2026-04-15 09:00:00', null, v_id, v_mensaje);
    muestra('no participa');

    p_registra_captura(v_sta, 54, v_doncella, 6, 5, timestamp '2026-04-15 09:00:00', null, v_id, v_mensaje);
    muestra('especie de otra cuenca');

    p_registra_captura(v_sta, 54, v_bocachico, 6, 60, timestamp '2026-04-15 09:00:00', null, v_id, v_mensaje);
    muestra('exceso de carga');

    p_registra_captura(v_sta, 54, v_bocachico, 999, 5, timestamp '2026-04-15 09:00:00', null, v_id, v_mensaje);
    muestra('método inexistente');

    -- Los mismos datos de la captura que ya tiene la canoa
    p_registra_captura(v_sta, 54, v_bocachico, v_atarraya, 30, timestamp '2026-04-15 08:00:00', null,
                       v_id, v_mensaje);
    muestra('repetida');
end;
/

rollback;
