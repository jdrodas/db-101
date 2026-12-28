-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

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
-- Los mensajes de cada procedimiento se muestran con select @mensaje.
--
-- Nota: con los triggers activos, algunas pruebas de 02_validaciones.sql de la
-- unidad 3 (las que insertan en faenas cerradas) ahora se rechazan.
-- =============================================================================

use pesca_db;
set names utf8mb4;

-- -----------------------------------------------------------------------------
-- 1. Sentencias directas: cada una debe fallar con la validación indicada.
-- Ejecutar de forma independiente, no dentro de una transacción.
-- -----------------------------------------------------------------------------

-- Faena cerrada de CART-002, usada en varias pruebas. Ejecutar primero.
set @cerrada = (select f.id from faenas f join embarcaciones e on e.id = f.embarcacion_id
            where e.matricula = 'CART-002' and f.fecha_salida = timestamp '2026-04-01 05:00:00');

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
where faena_id = @cerrada;

-- Faena cerrada: cambiar la fecha de una captura de una faena cerrada
update capturas set fecha_hora = fecha_hora + interval 1 minute
where faena_id = @cerrada;

-- Faena cerrada: reabrir una faena
update faenas set fecha_retorno = null
where id = @cerrada;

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
-- Ejecutar de start transaction a rollback
start transaction;

insert into faenas (embarcacion_id, municipio_id, fecha_salida)
select id, municipio_id, timestamp '2026-05-02 05:00:00'
from embarcaciones
where matricula = 'NUQ-003';

update faenas set fecha_retorno = timestamp '2026-05-02 12:00:00'
where fecha_salida = timestamp '2026-05-02 05:00:00';

rollback;


-- -----------------------------------------------------------------------------
-- 2. El ciclo de una faena con los procedimientos
-- NUQ-003 es una canoa (2 personas, 80 kg). Ejecutar de start transaction a
-- rollback.
-- -----------------------------------------------------------------------------

start transaction;

set @embarcacion = (select id from embarcaciones where matricula = 'NUQ-003');
set @municipio   = (select municipio_id from embarcaciones where matricula = 'NUQ-003');
set @pargo       = (select id from especies where nombre_comun = 'Pargo rojo');
set @corvina     = (select id from especies where nombre_comun = 'Corvina');

call p_registra_faena(@embarcacion, @municipio, '2026-05-05 05:00', '23', @faena, @mensaje);
select @mensaje as paso_1;

call p_registra_participante(@faena, 9, @mensaje);
select @mensaje as paso_2;

call p_registra_captura(@faena, 23, @pargo, 6, 30, '2026-05-05 08:00', null, @captura, @mensaje);
select @mensaje as paso_3;

call p_registra_captura(@faena, 9, @corvina, 6, 20, '2026-05-05 09:00', null, @otra, @mensaje);
select @mensaje as paso_4, f_calcula_capacidad_disponible(@faena) as kg_disponibles;

-- Borrar devuelve la capacidad que ocupaba la captura
call p_elimina_captura(@otra, @mensaje);
select @mensaje as paso_5;

call p_cierra_faena(@faena, '2026-05-05 13:00', @mensaje);
select @mensaje as paso_6;

-- Con la faena cerrada se puede corregir, pero no borrar
call p_actualiza_captura(@captura, 28.5, @corvina, @mensaje);
select @mensaje as paso_7;

call p_elimina_captura(@captura, @mensaje);
select @mensaje as paso_8;

-- La auditoría conserva todo: INSERT, INSERT, DELETE y UPDATE
select id, captura_id, operacion, especie_id_anterior, especie_id_nueva,
       cantidad_kg_anterior, cantidad_kg_nueva, usuario_bd, modificado_en
from auditoria_capturas
order by id;

rollback;


-- -----------------------------------------------------------------------------
-- 3. Rechazos de los procedimientos
-- El script no se interrumpe: cada procedimiento captura su excepción y responde
-- con un mensaje. Ejecutar de start transaction a rollback.
-- -----------------------------------------------------------------------------

start transaction;

set @embarcacion = (select id from embarcaciones where matricula = 'NUQ-003');
set @municipio   = (select municipio_id from embarcaciones where matricula = 'NUQ-003');
set @sta = (
    select f.id
    from faenas f join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'STA-002' and f.fecha_salida = timestamp '2026-04-15 05:00:00'
);
set @bocachico = (select id from especies where nombre_comun = 'Bocachico');
set @doncella  = (select id from especies where nombre_comun = 'Doncella');
set @atarraya  = (select id from metodos_pesca where nombre = 'Atarraya');

call p_registra_faena(@embarcacion, @municipio, '2026-05-05 05:00', '', @id, @mensaje);
select @mensaje as sin_pescadores;

call p_registra_faena(@embarcacion, @municipio, '2026-05-05 05:00', '23,nueve', @id, @mensaje);
select @mensaje as lista_mal_escrita;

-- Falla el tercero: tampoco quedan la faena ni los dos primeros
call p_registra_faena(@embarcacion, @municipio, '2026-05-05 05:00', '23,9,35', @id, @mensaje);
select @mensaje as tres_en_una_canoa_de_dos;
select count(*) as faenas_de_nuq_003 from faenas where embarcacion_id = @embarcacion;

call p_registra_captura(@sta, 9, @bocachico, 6, 5, '2026-04-15 09:00', null, @id, @mensaje);
select @mensaje as no_participa;

call p_registra_captura(@sta, 54, @doncella, 6, 5, '2026-04-15 09:00', null, @id, @mensaje);
select @mensaje as especie_de_otra_cuenca;

call p_registra_captura(@sta, 54, @bocachico, 6, 60, '2026-04-15 09:00', null, @id, @mensaje);
select @mensaje as exceso_de_carga;

call p_registra_captura(@sta, 54, @bocachico, 999, 5, '2026-04-15 09:00', null, @id, @mensaje);
select @mensaje as metodo_inexistente;

-- Los mismos datos de la captura que ya tiene la canoa
call p_registra_captura(@sta, 54, @bocachico, @atarraya, 30, '2026-04-15 08:00', null, @id, @mensaje);
select @mensaje as repetida;

rollback;
