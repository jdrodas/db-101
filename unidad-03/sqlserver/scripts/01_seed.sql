-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 3: SQL avanzado
-- Archivo: 01_seed.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql de esta unidad y todos los scripts de las unidades 1 y 2.

-- Propósito:
-- Insertar los datos semilla nuevos de la unidad y verificar que quedaron
-- correctos. 00_schema.sql ya asignó las capturas de enero a marzo a una
-- embarcación y a una faena por pescador y día, todas con un solo pescador.
-- Estos datos de abril de 2026 continúan esa serie y agregan los casos que los
-- anteriores no tienen, para practicar JOINs, subconsultas y CTEs:
--   - faenas con varios pescadores (hasta cuatro)
--   - faenas de varios días
--   - faenas en curso (sin fecha de retorno)
--   - una faena en curso sin capturas todavía
--   - embarcaciones de otros tipos, y embarcaciones sin faenas
--   - un tipo de embarcación (Piragua) sin embarcaciones
-- =============================================================================

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- Inserción de datos semilla
-- -----------------------------------------------------------------------------

-- 1. embarcaciones
-- 00_schema.sql creó una embarcación por municipio (matrícula con consecutivo
-- 001, tipo Bote motor mediano). Estas son embarcaciones adicionales, de otros
-- tipos, en municipios donde hay actividad en abril. NUQ-003 y BSO-002
-- acaban de registrarse y todavía no tienen faenas.
-- La lista de valores se escribe con values y un alias de tabla que nombra sus
-- columnas: (values (...), (...)) as v (columna1, columna2). Lo mismo se hace en
-- las demás listas de este script. Los textos llevan el prefijo N (nvarchar,
-- Unicode) como en las unidades anteriores. Las fechas se escriben como texto en
-- formato AAAA-MM-DD hh:mm:ss, que SQL Server convierte a datetime2 sin
-- depender de la configuración regional.
insert into embarcaciones (matricula, tipo_embarcacion_id, municipio_id)
select v.matricula, te.id, m.id
from (
    values
        (N'CART-002', N'Lancha pequeña', N'Cartagena De Indias'),
        (N'STA-002', N'Canoa artesanal', N'Santa Marta'),
        (N'STA-003', N'Lancha pequeña', N'Santa Marta'),
        (N'MAG-002', N'Canoa artesanal', N'Magangué'),
        (N'MAG-003', N'Lancha pequeña', N'Magangué'),
        (N'LOR-002', N'Canoa artesanal', N'Lorica'),
        (N'JUR-002', N'Canoa artesanal', N'Juradó'),
        (N'NUQ-002', N'Lancha pequeña', N'Nuquí'),
        (N'NUQ-003', N'Canoa artesanal', N'Nuquí'),
        (N'BSO-002', N'Lancha pequeña', N'Bahía Solano')
) as v (matricula, nombre_tipo, nombre_municipio)
    join tipos_embarcacion te on te.nombre = v.nombre_tipo
    join municipios        m  on m.nombre  = v.nombre_municipio
order by v.matricula;
go


-- 2. faenas
-- Cada faena sale del municipio base de su embarcación.
insert into faenas (embarcacion_id, municipio_id, fecha_salida, fecha_retorno)
select e.id, e.municipio_id, v.fecha_salida, v.fecha_retorno
from (
    values
        (N'CART-002', '2026-04-01 05:00:00', '2026-04-01 14:00:00'),
        (N'CART-001', '2026-04-02 04:30:00', '2026-04-04 18:00:00'),
        (N'STA-002', '2026-04-01 06:00:00', '2026-04-01 13:30:00'),
        (N'STA-003', '2026-04-03 05:15:00', '2026-04-03 16:45:00'),
        (N'MAG-002', '2026-04-01 05:30:00', '2026-04-01 12:00:00'),
        (N'MAG-003', '2026-04-04 06:00:00', '2026-04-05 10:00:00'),
        (N'LOR-002', '2026-04-02 05:00:00', '2026-04-02 11:30:00'),
        (N'JUR-002', '2026-04-01 04:45:00', '2026-04-01 12:15:00'),
        (N'NUQ-002', '2026-04-03 05:00:00', '2026-04-03 17:00:00'),
        (N'BSO-001', '2026-04-05 04:00:00', '2026-04-07 20:00:00'),
        (N'CART-002', '2026-04-08 05:00:00', '2026-04-08 14:30:00'),
        (N'STA-003', '2026-04-09 05:30:00', '2026-04-09 15:00:00'),
        (N'MAG-001', '2026-04-10 06:00:00', null),   -- faena en curso
        (N'NUQ-002', '2026-04-10 05:30:00', null),   -- faena en curso
        (N'BSO-001', '2026-04-11 04:30:00', null)   -- faena en curso
) as v (matricula, fecha_salida, fecha_retorno)
    join embarcaciones e on e.matricula = v.matricula
order by v.fecha_salida, v.matricula;
go


-- 3. faenas_pescadores
-- Tripulación de cada faena, con identificadores de pescador explícitos
-- (en la unidad 2 hay un pescador por municipio; el id está entre paréntesis).
-- Una faena puede llevar pescadores de otros municipios de la misma cuenca.
-- Cada faena respeta la capacidad de personas de su embarcación.
insert into faenas_pescadores (faena_id, pescador_id)
select f.id, v.pescador_id
from (
    values
    -- Cartagena (47)
        (N'CART-002', '2026-04-01 05:00:00', 47),
        (N'CART-001', '2026-04-02 04:30:00', 47),
        (N'CART-002', '2026-04-08 05:00:00', 47),
    -- Santa Marta (54), con Ciénaga (35) y Puebloviejo (18) en la faena de tres
        (N'STA-002', '2026-04-01 06:00:00', 54),
        (N'STA-003', '2026-04-03 05:15:00', 54),
        (N'STA-003', '2026-04-03 05:15:00', 35),
        (N'STA-003', '2026-04-03 05:15:00', 18),
        (N'STA-003', '2026-04-09 05:30:00', 54),
        (N'STA-003', '2026-04-09 05:30:00', 35),
    -- Magangué (20), con Cicuco (38), Santa Cruz de Mompox (14) y Simití (15)
        (N'MAG-002', '2026-04-01 05:30:00', 20),
        (N'MAG-003', '2026-04-04 06:00:00', 20),
        (N'MAG-003', '2026-04-04 06:00:00', 38),
        (N'MAG-003', '2026-04-04 06:00:00', 14),
        (N'MAG-003', '2026-04-04 06:00:00', 15),
        (N'MAG-001', '2026-04-10 06:00:00', 20),
        (N'MAG-001', '2026-04-10 06:00:00', 38),
    -- Lorica (5)
        (N'LOR-002', '2026-04-02 05:00:00', 5),
    -- Juradó (23)
        (N'JUR-002', '2026-04-01 04:45:00', 23),
    -- Nuquí (29)
        (N'NUQ-002', '2026-04-03 05:00:00', 29),
        (N'NUQ-002', '2026-04-10 05:30:00', 29),
    -- Bahía Solano (40), con Bajo Baudó (51) y Nuquí (29)
        (N'BSO-001', '2026-04-05 04:00:00', 40),
        (N'BSO-001', '2026-04-05 04:00:00', 51),
        (N'BSO-001', '2026-04-05 04:00:00', 29),
        (N'BSO-001', '2026-04-11 04:30:00', 40),
        (N'BSO-001', '2026-04-11 04:30:00', 51)
) as v (matricula, fecha_salida, pescador_id)
    join embarcaciones e on e.matricula = v.matricula
    join faenas        f on f.embarcacion_id = e.id
                        and f.fecha_salida   = v.fecha_salida;
go


-- 4. capturas
-- Se insertan en orden cronológico para que los identificadores sean los mismos
-- en cada ejecución y en cada motor.
-- Cada captura identifica la faena por la matrícula de la embarcación y la
-- fecha de salida, y el pescador de forma explícita.
-- La especie se busca por su nombre común dentro de la cuenca de la faena,
-- porque el nombre común no es único: Jurel existe en el Caribe y en el
-- Pacífico, como especies distintas.
-- La faena de NUQ-002 del 10 de abril (en curso) no tiene capturas: es una faena recién
-- iniciada sin actividad reportada. Es un dato real del dominio, no un
-- faltante del script.
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, v.pescador_id, esp.id, mp.id, v.cantidad_kg, v.fecha_hora
from (
    values
    -- Cartagena, 1 de abril
        (N'CART-002', '2026-04-01 05:00:00', 47, N'Bocachico', N'Chinchorro', 12.50, '2026-04-01 09:00:00'),
    -- Cartagena, faena de tres días: varias capturas del mismo pescador
        (N'CART-001', '2026-04-02 04:30:00', 47, N'Jurel', N'Palangre', 15.20, '2026-04-02 09:00:00'),
        (N'CART-001', '2026-04-02 04:30:00', 47, N'Mero guasa', N'Palangre', 18.40, '2026-04-03 08:30:00'),
        (N'CART-001', '2026-04-02 04:30:00', 47, N'Cojinoa', N'Red', 11.10, '2026-04-04 07:45:00'),
    -- Santa Marta, 1 de abril
        (N'STA-002', '2026-04-01 06:00:00', 54, N'Cojinoa', N'Chinchorro', 9.80, '2026-04-01 09:30:00'),
    -- Santa Marta, 3 de abril: tres pescadores, cada uno con una especie distinta
        (N'STA-003', '2026-04-03 05:15:00', 54, N'Lisa', N'Buceo', 6.70, '2026-04-03 09:00:00'),
        (N'STA-003', '2026-04-03 05:15:00', 35, N'Mero guasa', N'Linea de mano', 9.50, '2026-04-03 10:00:00'),
        (N'STA-003', '2026-04-03 05:15:00', 18, N'Bocachico', N'Atarraya', 7.20, '2026-04-03 11:00:00'),
    -- Magangué, 1 de abril
        (N'MAG-002', '2026-04-01 05:30:00', 20, N'Bagre rayado', N'Linea de mano', 10.30, '2026-04-01 08:00:00'),
    -- Magangué, faena de dos días con cuatro pescadores
        (N'MAG-003', '2026-04-04 06:00:00', 20, N'Mojarra amarilla', N'Chinchorro', 14.20, '2026-04-04 09:00:00'),
        (N'MAG-003', '2026-04-04 06:00:00', 38, N'Arenca', N'Nasa', 6.80, '2026-04-04 09:30:00'),
        (N'MAG-003', '2026-04-04 06:00:00', 14, N'Capaz', N'Atarraya', 8.90, '2026-04-04 10:15:00'),
        (N'MAG-003', '2026-04-04 06:00:00', 15, N'Doncella', N'Palangre', 11.40, '2026-04-05 07:00:00'),
    -- Lorica, 2 de abril
        (N'LOR-002', '2026-04-02 05:00:00', 5, N'Lisa', N'Ballestilla', 7.40, '2026-04-02 08:00:00'),
    -- Juradó, 1 de abril
        (N'JUR-002', '2026-04-01 04:45:00', 23, N'Pargo rojo', N'Buceo', 9.10, '2026-04-01 07:30:00'),
    -- Nuquí, 3 de abril
        (N'NUQ-002', '2026-04-03 05:00:00', 29, N'Mero', N'Palangre', 10.60, '2026-04-03 09:00:00'),
    -- Bahía Solano, faena de tres días con tres pescadores
        (N'BSO-001', '2026-04-05 04:00:00', 40, N'Corvina', N'Arpón', 12.80, '2026-04-05 08:00:00'),
        (N'BSO-001', '2026-04-05 04:00:00', 51, N'Róbalo', N'Red', 6.40, '2026-04-06 09:30:00'),
    -- Cartagena, 8 de abril
        (N'CART-002', '2026-04-08 05:00:00', 47, N'Mapalé', N'Chinchorro', 8.90, '2026-04-08 09:15:00'),
    -- Santa Marta, 9 de abril: dos pescadores
        (N'STA-003', '2026-04-09 05:30:00', 54, N'Jurel', N'Palangre', 9.70, '2026-04-09 09:00:00'),
        (N'STA-003', '2026-04-09 05:30:00', 35, N'Mero guasa', N'Atarraya', 11.20, '2026-04-09 10:00:00'),
    -- Magangué, en curso desde el 10 de abril: captura parcial
        (N'MAG-001', '2026-04-10 06:00:00', 20, N'Doncella', N'Nasa', 6.30, '2026-04-10 09:00:00'),
    -- Bahía Solano, en curso desde el 11 de abril: captura parcial
        (N'BSO-001', '2026-04-11 04:30:00', 40, N'Mero', N'Arpón', 8.10, '2026-04-11 08:30:00')
) as v (matricula, fecha_salida, pescador_id, especie, metodo, cantidad_kg, fecha_hora)
    join embarcaciones    e   on e.matricula = v.matricula
    join faenas           f   on f.embarcacion_id = e.id
                             and f.fecha_salida   = v.fecha_salida
    join municipios       m   on m.id = f.municipio_id
    join especies_cuencas ec  on ec.cuenca_id = m.cuenca_id
    join especies         esp on esp.id = ec.especie_id
                             and esp.nombre_comun = v.especie
    join metodos_pesca    mp  on mp.nombre = v.metodo
order by v.fecha_hora, e.matricula, v.pescador_id;
go


-- -----------------------------------------------------------------------------
-- Consultas de verificación
-- -----------------------------------------------------------------------------

-- Totales esperados después de 00_schema.sql y 01_seed.sql:
-- 66 embarcaciones, 553 faenas, 563 participaciones y 616 capturas.
select
    (select count(*) from embarcaciones)       as embarcaciones,
    (select count(*) from faenas)              as faenas,
    (select count(*) from faenas_pescadores)   as participaciones,
    (select count(*) from capturas)            as capturas;
go

-- ¿Qué faenas tienen más de un pescador participante?
select f.id as faena_id, emb.matricula, count(*) as total_pescadores
from faenas_pescadores fp
join faenas         f   on f.id   = fp.faena_id
join embarcaciones  emb on emb.id = f.embarcacion_id
group by f.id, emb.matricula
having count(*) > 1
order by total_pescadores desc, f.id;
go

-- ¿Qué faenas están actualmente en curso (sin fecha_retorno)?
select f.id as faena_id, emb.matricula, m.nombre as municipio, f.fecha_salida
from faenas f
join embarcaciones emb on emb.id = f.embarcacion_id
join municipios    m   on m.id   = f.municipio_id
where f.fecha_retorno is null
order by f.fecha_salida;
go

-- ¿Cuántas faenas tienen las embarcaciones que no son del tipo más grande?
select emb.matricula, te.nombre as tipo, count(f.id) as total_faenas
from embarcaciones emb
join tipos_embarcacion te on te.id = emb.tipo_embarcacion_id
left join faenas f on f.embarcacion_id = emb.id
where te.nombre <> 'Bote motor mediano'
group by emb.matricula, te.nombre
order by emb.matricula;
go
