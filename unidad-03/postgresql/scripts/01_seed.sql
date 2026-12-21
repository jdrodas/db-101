-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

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

-- -----------------------------------------------------------------------------
-- Inserción de datos semilla
-- -----------------------------------------------------------------------------

-- 1. embarcaciones
-- 00_schema.sql creó una embarcación por municipio (matrícula con consecutivo
-- 001, tipo Bote motor mediano). Estas son embarcaciones adicionales, de otros
-- tipos, en municipios donde hay actividad en abril. NUQ-003 y BSO-002
-- acaban de registrarse y todavía no tienen faenas.
insert into embarcaciones (matricula, tipo_embarcacion_id, municipio_id)
select v.matricula, te.id, m.id
from (values
    ('CART-002', 'Lancha pequeña',   'Cartagena De Indias'),
    ('STA-002',  'Canoa artesanal',  'Santa Marta'),
    ('STA-003',  'Lancha pequeña',   'Santa Marta'),
    ('MAG-002',  'Canoa artesanal',  'Magangué'),
    ('MAG-003',  'Lancha pequeña',   'Magangué'),
    ('LOR-002',  'Canoa artesanal',  'Lorica'),
    ('JUR-002',  'Canoa artesanal',  'Juradó'),
    ('NUQ-002',  'Lancha pequeña',   'Nuquí'),
    ('NUQ-003',  'Canoa artesanal',  'Nuquí'),
    ('BSO-002',  'Lancha pequeña',   'Bahía Solano')
) as v (matricula, nombre_tipo, nombre_municipio)
    join tipos_embarcacion te on te.nombre = v.nombre_tipo
    join municipios        m  on m.nombre  = v.nombre_municipio
order by v.matricula;


-- 2. faenas
-- Cada faena sale del municipio base de su embarcación.
insert into faenas (embarcacion_id, municipio_id, fecha_salida, fecha_retorno)
select e.id, e.municipio_id, v.fecha_salida, v.fecha_retorno
from (values
    ('CART-002', '2026-04-01 05:00:00'::timestamp, '2026-04-01 14:00:00'::timestamp),
    ('CART-001', '2026-04-02 04:30:00'::timestamp, '2026-04-04 18:00:00'::timestamp),
    ('STA-002',  '2026-04-01 06:00:00'::timestamp, '2026-04-01 13:30:00'::timestamp),
    ('STA-003',  '2026-04-03 05:15:00'::timestamp, '2026-04-03 16:45:00'::timestamp),
    ('MAG-002',  '2026-04-01 05:30:00'::timestamp, '2026-04-01 12:00:00'::timestamp),
    ('MAG-003',  '2026-04-04 06:00:00'::timestamp, '2026-04-05 10:00:00'::timestamp),
    ('LOR-002',  '2026-04-02 05:00:00'::timestamp, '2026-04-02 11:30:00'::timestamp),
    ('JUR-002',  '2026-04-01 04:45:00'::timestamp, '2026-04-01 12:15:00'::timestamp),
    ('NUQ-002',  '2026-04-03 05:00:00'::timestamp, '2026-04-03 17:00:00'::timestamp),
    ('BSO-001',  '2026-04-05 04:00:00'::timestamp, '2026-04-07 20:00:00'::timestamp),
    ('CART-002', '2026-04-08 05:00:00'::timestamp, '2026-04-08 14:30:00'::timestamp),
    ('STA-003',  '2026-04-09 05:30:00'::timestamp, '2026-04-09 15:00:00'::timestamp),
    ('MAG-001',  '2026-04-10 06:00:00'::timestamp, null),    -- faena en curso
    ('NUQ-002',  '2026-04-10 05:30:00'::timestamp, null),    -- faena en curso
    ('BSO-001',  '2026-04-11 04:30:00'::timestamp, null)     -- faena en curso
) as v (matricula, fecha_salida, fecha_retorno)
    join embarcaciones e on e.matricula = v.matricula
order by v.fecha_salida, v.matricula;


-- 3. faenas_pescadores
-- Tripulación de cada faena, con identificadores de pescador explícitos
-- (en la unidad 2 hay un pescador por municipio; el id está entre paréntesis).
-- Una faena puede llevar pescadores de otros municipios de la misma cuenca.
-- Cada faena respeta la capacidad de personas de su embarcación.
insert into faenas_pescadores (faena_id, pescador_id)
select f.id, v.pescador_id
from (values
    -- Cartagena (47)
    ('CART-002', '2026-04-01 05:00:00'::timestamp, 47),
    ('CART-001', '2026-04-02 04:30:00'::timestamp, 47),
    ('CART-002', '2026-04-08 05:00:00'::timestamp, 47),
    -- Santa Marta (54), con Ciénaga (35) y Puebloviejo (18) en la faena de tres
    ('STA-002',  '2026-04-01 06:00:00'::timestamp, 54),
    ('STA-003',  '2026-04-03 05:15:00'::timestamp, 54),
    ('STA-003',  '2026-04-03 05:15:00'::timestamp, 35),
    ('STA-003',  '2026-04-03 05:15:00'::timestamp, 18),
    ('STA-003',  '2026-04-09 05:30:00'::timestamp, 54),
    ('STA-003',  '2026-04-09 05:30:00'::timestamp, 35),
    -- Magangué (20), con Cicuco (38), Santa Cruz de Mompox (14) y Simití (15)
    ('MAG-002',  '2026-04-01 05:30:00'::timestamp, 20),
    ('MAG-003',  '2026-04-04 06:00:00'::timestamp, 20),
    ('MAG-003',  '2026-04-04 06:00:00'::timestamp, 38),
    ('MAG-003',  '2026-04-04 06:00:00'::timestamp, 14),
    ('MAG-003',  '2026-04-04 06:00:00'::timestamp, 15),
    ('MAG-001',  '2026-04-10 06:00:00'::timestamp, 20),
    ('MAG-001',  '2026-04-10 06:00:00'::timestamp, 38),
    -- Lorica (5)
    ('LOR-002',  '2026-04-02 05:00:00'::timestamp, 5),
    -- Juradó (23)
    ('JUR-002',  '2026-04-01 04:45:00'::timestamp, 23),
    -- Nuquí (29)
    ('NUQ-002',  '2026-04-03 05:00:00'::timestamp, 29),
    ('NUQ-002',  '2026-04-10 05:30:00'::timestamp, 29),
    -- Bahía Solano (40), con Bajo Baudó (51) y Nuquí (29)
    ('BSO-001',  '2026-04-05 04:00:00'::timestamp, 40),
    ('BSO-001',  '2026-04-05 04:00:00'::timestamp, 51),
    ('BSO-001',  '2026-04-05 04:00:00'::timestamp, 29),
    ('BSO-001',  '2026-04-11 04:30:00'::timestamp, 40),
    ('BSO-001',  '2026-04-11 04:30:00'::timestamp, 51)
) as v (matricula, fecha_salida, pescador_id)
    join embarcaciones e on e.matricula = v.matricula
    join faenas        f on f.embarcacion_id = e.id
                        and f.fecha_salida   = v.fecha_salida;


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
from (values
    -- Cartagena, 1 de abril
    ('CART-002', '2026-04-01 05:00:00'::timestamp, 47, 'Bocachico',        'Chinchorro',    12.50, '2026-04-01 09:00:00'::timestamp),
    -- Cartagena, faena de tres días: varias capturas del mismo pescador
    ('CART-001', '2026-04-02 04:30:00'::timestamp, 47, 'Jurel',            'Palangre',      15.20, '2026-04-02 09:00:00'::timestamp),
    ('CART-001', '2026-04-02 04:30:00'::timestamp, 47, 'Mero guasa',       'Palangre',      18.40, '2026-04-03 08:30:00'::timestamp),
    ('CART-001', '2026-04-02 04:30:00'::timestamp, 47, 'Cojinoa',          'Red',           11.10, '2026-04-04 07:45:00'::timestamp),
    -- Santa Marta, 1 de abril
    ('STA-002',  '2026-04-01 06:00:00'::timestamp, 54, 'Cojinoa',          'Chinchorro',     9.80, '2026-04-01 09:30:00'::timestamp),
    -- Santa Marta, 3 de abril: tres pescadores, cada uno con una especie distinta
    ('STA-003',  '2026-04-03 05:15:00'::timestamp, 54, 'Lisa',             'Buceo',          6.70, '2026-04-03 09:00:00'::timestamp),
    ('STA-003',  '2026-04-03 05:15:00'::timestamp, 35, 'Mero guasa',       'Linea de mano',  9.50, '2026-04-03 10:00:00'::timestamp),
    ('STA-003',  '2026-04-03 05:15:00'::timestamp, 18, 'Bocachico',        'Atarraya',       7.20, '2026-04-03 11:00:00'::timestamp),
    -- Magangué, 1 de abril
    ('MAG-002',  '2026-04-01 05:30:00'::timestamp, 20, 'Bagre rayado',     'Linea de mano', 10.30, '2026-04-01 08:00:00'::timestamp),
    -- Magangué, faena de dos días con cuatro pescadores
    ('MAG-003',  '2026-04-04 06:00:00'::timestamp, 20, 'Mojarra amarilla', 'Chinchorro',    14.20, '2026-04-04 09:00:00'::timestamp),
    ('MAG-003',  '2026-04-04 06:00:00'::timestamp, 38, 'Arenca',           'Nasa',           6.80, '2026-04-04 09:30:00'::timestamp),
    ('MAG-003',  '2026-04-04 06:00:00'::timestamp, 14, 'Capaz',            'Atarraya',       8.90, '2026-04-04 10:15:00'::timestamp),
    ('MAG-003',  '2026-04-04 06:00:00'::timestamp, 15, 'Doncella',         'Palangre',      11.40, '2026-04-05 07:00:00'::timestamp),
    -- Lorica, 2 de abril
    ('LOR-002',  '2026-04-02 05:00:00'::timestamp,  5, 'Lisa',             'Ballestilla',    7.40, '2026-04-02 08:00:00'::timestamp),
    -- Juradó, 1 de abril
    ('JUR-002',  '2026-04-01 04:45:00'::timestamp, 23, 'Pargo rojo',       'Buceo',          9.10, '2026-04-01 07:30:00'::timestamp),
    -- Nuquí, 3 de abril
    ('NUQ-002',  '2026-04-03 05:00:00'::timestamp, 29, 'Mero',             'Palangre',      10.60, '2026-04-03 09:00:00'::timestamp),
    -- Bahía Solano, faena de tres días con tres pescadores
    ('BSO-001',  '2026-04-05 04:00:00'::timestamp, 40, 'Corvina',          'Arpón',         12.80, '2026-04-05 08:00:00'::timestamp),
    ('BSO-001',  '2026-04-05 04:00:00'::timestamp, 51, 'Róbalo',           'Red',            6.40, '2026-04-06 09:30:00'::timestamp),
    -- Cartagena, 8 de abril
    ('CART-002', '2026-04-08 05:00:00'::timestamp, 47, 'Mapalé',           'Chinchorro',     8.90, '2026-04-08 09:15:00'::timestamp),
    -- Santa Marta, 9 de abril: dos pescadores
    ('STA-003',  '2026-04-09 05:30:00'::timestamp, 54, 'Jurel',            'Palangre',       9.70, '2026-04-09 09:00:00'::timestamp),
    ('STA-003',  '2026-04-09 05:30:00'::timestamp, 35, 'Mero guasa',       'Atarraya',      11.20, '2026-04-09 10:00:00'::timestamp),
    -- Magangué, en curso desde el 10 de abril: captura parcial
    ('MAG-001',  '2026-04-10 06:00:00'::timestamp, 20, 'Doncella',         'Nasa',           6.30, '2026-04-10 09:00:00'::timestamp),
    -- Bahía Solano, en curso desde el 11 de abril: captura parcial
    ('BSO-001',  '2026-04-11 04:30:00'::timestamp, 40, 'Mero',             'Arpón',          8.10, '2026-04-11 08:30:00'::timestamp)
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

-- ¿Qué faenas tienen más de un pescador participante?
select f.id as faena_id, emb.matricula, count(*) as total_pescadores
from faenas_pescadores fp
join faenas         f   on f.id   = fp.faena_id
join embarcaciones  emb on emb.id = f.embarcacion_id
group by f.id, emb.matricula
having count(*) > 1
order by total_pescadores desc, f.id;

-- ¿Qué faenas están actualmente en curso (sin fecha_retorno)?
select f.id as faena_id, emb.matricula, m.nombre as municipio, f.fecha_salida
from faenas f
join embarcaciones emb on emb.id = f.embarcacion_id
join municipios    m   on m.id   = f.municipio_id
where f.fecha_retorno is null
order by f.fecha_salida;

-- ¿Cuántas faenas tienen las embarcaciones que no son del tipo más grande?
select emb.matricula, te.nombre as tipo, count(f.id) as total_faenas
from embarcaciones emb
join tipos_embarcacion te on te.id = emb.tipo_embarcacion_id
left join faenas f on f.embarcacion_id = emb.id
where te.nombre <> 'Bote motor mediano'
group by emb.matricula, te.nombre
order by emb.matricula;
