-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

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
-- Las variables solo existen dentro de su lote: cada sección 2 y 3 se ejecuta
-- completa, hasta el go.
--
-- Nota: con los triggers activos, algunas pruebas de 02_validaciones.sql de la
-- unidad 3 (las que insertan en faenas cerradas) ahora se rechazan.
-- =============================================================================

-- Ingresar a sqlcmd con el usuario del modelo
--   docker exec -it -e LANG=C.UTF-8 mssql-pesca /opt/mssql-tools18/bin/sqlcmd -S localhost -C -W -U pesca_usr -P unaClav3 -d pesca_db
-- En sqlcmd las instrucciones se ejecutan al escribir go en una línea aparte

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- 1. Sentencias directas: cada una debe fallar con la validación indicada.
-- Ejecutar de forma independiente: cada una está en su propio lote (go).
-- -----------------------------------------------------------------------------

-- Especie por cuenca: la doncella no está registrada en el Caribe
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 54, e.id, 6, 5, '2026-04-15T09:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = N'Doncella'
where emb.matricula = N'STA-002' and f.fecha_salida = '2026-04-15T05:00:00';
go

-- Capacidad de personas: la canoa es para 2 personas; el segundo de estos pescadores ya no cabe
insert into faenas_pescadores (faena_id, pescador_id)
select (select f.id from faenas f join embarcaciones e on e.id = f.embarcacion_id
            where e.matricula = N'STA-002' and f.fecha_salida = '2026-04-15T05:00:00'), p.id
from pescadores p
where p.id in (9, 35);
go

-- Capacidad de carga: quedan 50 kg disponibles en la canoa
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 54, e.id, 6, 60, '2026-04-15T09:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = N'Bocachico'
where emb.matricula = N'STA-002' and f.fecha_salida = '2026-04-15T05:00:00';
go

-- Período de la faena: captura anterior a la salida
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 54, e.id, 6, 5, '2026-04-15T04:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = N'Bocachico'
where emb.matricula = N'STA-002' and f.fecha_salida = '2026-04-15T05:00:00';
go

-- Pescador ocupado: el pescador 20 sigue en la faena de MAG-001
insert into faenas_pescadores (faena_id, pescador_id)
values ((select f.id from faenas f join embarcaciones e on e.id = f.embarcacion_id
            where e.matricula = N'LOR-002' and f.fecha_salida = '2026-06-10T05:30:00'), 20);
go

-- Embarcación ocupada: MAG-001 tiene una faena abierta
insert into faenas (embarcacion_id, municipio_id, fecha_salida)
select id, municipio_id, '2026-05-02T05:00:00'
from embarcaciones
where matricula = N'MAG-001';
go

-- Veda vigente, veda por cuenca: bocachico en el Magdalena en abril
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 20, e.id, 6, 5, '2026-04-15T09:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = N'Bocachico'
where emb.matricula = N'MAG-001' and f.fecha_salida = '2026-04-10T06:00:00';
go

-- Veda vigente, veda nacional: lisa en junio en el Caribe
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 47, e.id, 6, 5, '2026-06-10T09:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = N'Lisa'
where emb.matricula = N'CART-002' and f.fecha_salida = '2026-06-10T05:00:00';
go

-- Veda vigente, veda nacional: lisa en junio en el Sinú
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 5, e.id, 6, 5, '2026-06-10T09:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = N'Lisa'
where emb.matricula = N'LOR-002' and f.fecha_salida = '2026-06-10T05:30:00';
go

-- Faena cerrada: registrar una captura en una faena cerrada
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 47, e.id, 6, 2, '2026-04-01T10:00:00'
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join especies e on e.nombre_comun = N'Bocachico'
where emb.matricula = N'CART-002' and f.fecha_salida = '2026-04-01T05:00:00';
go

-- Faena cerrada: borrar una captura de una faena cerrada
delete from capturas
where faena_id = (select f.id from faenas f join embarcaciones e on e.id = f.embarcacion_id
            where e.matricula = N'CART-002' and f.fecha_salida = '2026-04-01T05:00:00');
go

-- Faena cerrada: cambiar la fecha de una captura de una faena cerrada
update capturas set fecha_hora = dateadd(minute, 1, fecha_hora)
where faena_id = (select f.id from faenas f join embarcaciones e on e.id = f.embarcacion_id
            where e.matricula = N'CART-002' and f.fecha_salida = '2026-04-01T05:00:00');
go

-- Faena cerrada: reabrir una faena
update faenas set fecha_retorno = null
where id = (select f.id from faenas f join embarcaciones e on e.id = f.embarcacion_id
            where e.matricula = N'CART-002' and f.fecha_salida = '2026-04-01T05:00:00');
go

-- Faena cerrada: cambiar la tripulación de una faena cerrada
insert into faenas_pescadores (faena_id, pescador_id)
select f.id, 9
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
where e.matricula = N'CART-002' and f.fecha_salida = '2026-04-01T05:00:00';
go

-- Faena cerrada: registrar una faena ya cerrada
insert into faenas (embarcacion_id, municipio_id, fecha_salida, fecha_retorno)
select id, municipio_id, '2026-05-02T05:00:00', '2026-05-02T12:00:00'
from embarcaciones
where matricula = N'NUQ-003';
go

-- Tripulación requerida: cerrar una faena sin pescadores.
-- La primera sentencia se acepta y la segunda se rechaza. El error del trigger
-- deshace toda la transacción, incluida la faena recién creada.
begin transaction;

insert into faenas (embarcacion_id, municipio_id, fecha_salida)
select id, municipio_id, '2026-05-02T05:00:00'
from embarcaciones
where matricula = N'NUQ-003';
go

update faenas set fecha_retorno = '2026-05-02T12:00:00'
where fecha_salida = '2026-05-02T05:00:00';
go

if @@trancount > 0
    rollback transaction;
go


-- -----------------------------------------------------------------------------
-- 2. El ciclo de una faena con los procedimientos
-- NUQ-003 es una canoa (2 personas, 80 kg). Ejecutar de begin transaction a go.
-- -----------------------------------------------------------------------------

begin transaction;

declare @embarcacion int, @municipio int, @pargo int, @corvina int;
declare @faena int, @captura int, @otra int;
declare @mensaje nvarchar(1000);

select @embarcacion = id, @municipio = municipio_id from embarcaciones where matricula = N'NUQ-003';
select @pargo = id from especies where nombre_comun = N'Pargo rojo';
select @corvina = id from especies where nombre_comun = N'Corvina';

exec dbo.p_registra_faena @embarcacion, @municipio, '2026-05-05T05:00:00', N'23', @faena output, @mensaje output;
select @mensaje as paso_1;

exec dbo.p_registra_participante @faena, 9, @mensaje output;
select @mensaje as paso_2;

exec dbo.p_registra_captura @faena, 23, @pargo, 6, 30, '2026-05-05T08:00:00', null, @captura output, @mensaje output;
select @mensaje as paso_3;

exec dbo.p_registra_captura @faena, 9, @corvina, 6, 20, '2026-05-05T09:00:00', null, @otra output, @mensaje output;
select @mensaje as paso_4, dbo.f_calcula_capacidad_disponible(@faena) as kg_disponibles;

-- Borrar devuelve la capacidad que ocupaba la captura
exec dbo.p_elimina_captura @otra, @mensaje output;
select @mensaje as paso_5;

exec dbo.p_cierra_faena @faena, '2026-05-05T13:00:00', @mensaje output;
select @mensaje as paso_6;

-- Con la faena cerrada se puede corregir, pero no borrar
exec dbo.p_actualiza_captura @captura, 28.5, @corvina, @mensaje output;
select @mensaje as paso_7;

exec dbo.p_elimina_captura @captura, @mensaje output;
select @mensaje as paso_8;

-- La auditoría conserva todo: INSERT, INSERT, DELETE y UPDATE
select id, captura_id, operacion, especie_id_anterior, especie_id_nueva,
       cantidad_kg_anterior, cantidad_kg_nueva, usuario_bd, modificado_en
from auditoria_capturas
order by id;

rollback transaction;
go


-- -----------------------------------------------------------------------------
-- 3. Rechazos de los procedimientos
-- El lote no se interrumpe: cada procedimiento captura su excepción y responde
-- con un mensaje. Ejecutar de begin transaction a go.
-- -----------------------------------------------------------------------------

begin transaction;

declare @embarcacion int, @municipio int, @sta int;
declare @bocachico int, @doncella int, @atarraya int;
declare @id int;
declare @mensaje nvarchar(1000);

select @embarcacion = id, @municipio = municipio_id from embarcaciones where matricula = N'NUQ-003';
select @sta = f.id
from faenas f join embarcaciones e on e.id = f.embarcacion_id
where e.matricula = N'STA-002' and f.fecha_salida = '2026-04-15T05:00:00';
select @bocachico = id from especies where nombre_comun = N'Bocachico';
select @doncella = id from especies where nombre_comun = N'Doncella';
select @atarraya = id from metodos_pesca where nombre = N'Atarraya';

exec dbo.p_registra_faena @embarcacion, @municipio, '2026-05-05T05:00:00', N'', @id output, @mensaje output;
select @mensaje as sin_pescadores;

exec dbo.p_registra_faena @embarcacion, @municipio, '2026-05-05T05:00:00', N'23,nueve', @id output, @mensaje output;
select @mensaje as lista_mal_escrita;

-- Falla el tercero: tampoco quedan la faena ni los dos primeros
exec dbo.p_registra_faena @embarcacion, @municipio, '2026-05-05T05:00:00', N'23,9,35', @id output, @mensaje output;
select @mensaje as tres_en_una_canoa_de_dos;
select count(*) as faenas_de_nuq_003 from faenas where embarcacion_id = @embarcacion;

exec dbo.p_registra_captura @sta, 9, @bocachico, 6, 5, '2026-04-15T09:00:00', null, @id output, @mensaje output;
select @mensaje as no_participa;

exec dbo.p_registra_captura @sta, 54, @doncella, 6, 5, '2026-04-15T09:00:00', null, @id output, @mensaje output;
select @mensaje as especie_de_otra_cuenca;

exec dbo.p_registra_captura @sta, 54, @bocachico, 6, 60, '2026-04-15T09:00:00', null, @id output, @mensaje output;
select @mensaje as exceso_de_carga;

exec dbo.p_registra_captura @sta, 54, @bocachico, 999, 5, '2026-04-15T09:00:00', null, @id output, @mensaje output;
select @mensaje as metodo_inexistente;

-- Los mismos datos de la captura que ya tiene la canoa
exec dbo.p_registra_captura @sta, 54, @bocachico, @atarraya, 30, '2026-04-15T08:00:00', null, @id output, @mensaje output;
select @mensaje as repetida;

rollback transaction;
go
