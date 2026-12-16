-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 1: Fundamentos y diseño de bases de datos relacionales
-- Archivo: 01_seed.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql antes de este script.

-- Propósito:
-- Insertar los datos semilla y verificar que quedaron correctos.
-- =============================================================================

use pesca_db;
go

-- =============================================================================
-- Inserción de datos semilla
-- =============================================================================

-- 1. cuencas
insert into cuencas (nombre, descripcion) values
    (N'Caribe',
     N'Cuenca que comprende los ríos y cuerpos de agua que desembocan en el mar caribe colombiano.'),
    (N'Magdalena',
     N'Cuenca del río magdalena, principal arteria fluvial de colombia y eje de la pesca artesanal continental.'),
    (N'Pacífico',
     N'Cuenca que comprende los ríos y cuerpos de agua que desembocan en el océano pacífico colombiano.'),
    (N'Sinú',
     N'Cuenca del río sinú, ubicada en la región caribe colombiana, con importante actividad pesquera artesanal.');
go

-- 2. departamentos
insert into departamentos (nombre) values
    (N'Antioquia'),
    (N'Atlántico'),
    (N'Bolívar'),
    (N'Caldas'),
    (N'Cesar'),
    (N'Chocó'),
    (N'Córdoba'),
    (N'Huila'),
    (N'La Guajira'),
    (N'Magdalena'),
    (N'Santander'),
    (N'Sucre');
go

-- 3. municipios
insert into municipios (nombre, departamento_id, cuenca_id)
values  (N'Venecia', 1, 2),
        (N'Turbo', 1, 1),
        (N'San Juan De Urabá', 1, 1),
        (N'Necoclí', 1, 1),
        (N'Nechí', 1, 2),
        (N'Caucasia', 1, 2),
        (N'Malambo', 2, 2),
        (N'Barranquilla', 2, 1),
        (N'Simití', 3, 2),
        (N'Santa Cruz De Mompox', 3, 2),
        (N'Santa Catalina', 3, 1),
        (N'San Jacinto Del Cauca', 3, 2),
        (N'Pinillos', 3, 2),
        (N'Montecristo', 3, 2),
        (N'Magangué', 3, 2),
        (N'Córdoba', 3, 2),
        (N'Cicuco', 3, 2),
        (N'Cartagena De Indias', 3, 1),
        (N'Altos Del Rosario', 3, 2),
        (N'Achí', 3, 2),
        (N'La Dorada', 4, 2),
        (N'Tamalameque', 5, 2),
        (N'Pelaya', 5, 2),
        (N'Chimichagua', 5, 2),
        (N'Nuquí', 6, 3),
        (N'Juradó', 6, 3),
        (N'Bajo Baudó', 6, 3),
        (N'Bahía Solano', 6, 3),
        (N'Acandí', 6, 1),
        (N'Tierralta', 7, 4),
        (N'San Bernardo Del Viento', 7, 1),
        (N'San Antero', 7, 1),
        (N'Momil', 7, 4),
        (N'Lorica', 7, 4),
        (N'Buenavista', 7, 2),
        (N'Ayapel', 7, 2),
        (N'Yaguará', 8, 2),
        (N'Hobo', 8, 2),
        (N'Uribia', 9, 1),
        (N'Riohacha', 9, 1),
        (N'Manaure', 9, 1),
        (N'Dibulla', 9, 1),
        (N'Tenerife', 10, 2),
        (N'Santa Marta', 10, 1),
        (N'Puebloviejo', 10, 1),
        (N'El Banco', 10, 2),
        (N'Ciénaga', 10, 1),
        (N'Puerto Wilches', 11, 2),
        (N'Barrancabermeja', 11, 2),
        (N'Sucre', 12, 2),
        (N'Santiago De Tolú', 12, 1),
        (N'San Onofre', 12, 1),
        (N'San Marcos', 12, 2),
        (N'San Benito Abad', 12, 2),
        (N'Galeras', 12, 2),
        (N'Caimito', 12, 2);
go

-- 4. especies
insert into especies (nombre_comun, nombre_cientifico) values
    (N'Pargo rojo',      N'Lutjanus colorado'),
    (N'Corvina',         N'Cynoscion reticulatus'),
    (N'Jurel',           N'Caranx hippos'),
    (N'Mero',            N'Epinephelus analogus'),
    (N'Róbalo',          N'Centropomus viridis'),
    (N'Sierra',          N'Scomberomorus sierra'),
    (N'Pargo lunarejo',  N'Lutjanus guttatus'),
    (N'Cojinoa',         N'Caranx crysos'),
    (N'Mero guasa',      N'Epinephelus itajara'),
    (N'Lisa',            N'Mugil incilis'),
    (N'Bocachico',       N'Prochilodus magdalenae'),
    (N'Bagre rayado',    N'Pseudoplatystoma magdaleniatum'),
    (N'Nicuro',          N'Pimelodus yuma'),
    (N'Blanquillo',      N'Sorubim cuspicaudus'),
    (N'Mojarra amarilla',N'Caquetaia kraussii'),
    (N'Arenca',          N'Triportheus magdalenae'),
    (N'Capaz',           N'Pimelodus grosskopfii'),
    (N'Moncholo',        N'Hoplias malabaricus'),
    (N'Doncella',        N'Ageneiosus pardalis'),
    (N'Mapalé',          N'Cathorops mapale'),
    (N'Jurel',           N'Caranx caninus');
go


-- 5. especies_cuencas
insert into especies_cuencas (especie_id, cuenca_id, es_nativa)
values  (11, 1, 0),
        (10, 1, 1),
        (9, 1, 1),
        (8, 1, 1),
        (3, 1, 1),
        (20, 1, 1),
        (19, 2, 1),
        (17, 2, 1),
        (16, 2, 1),
        (15, 2, 1),
        (14, 2, 1),
        (13, 2, 1),
        (12, 2, 1),
        (11, 2, 1),
        (21, 3, 1),
        (7, 3, 1),
        (6, 3, 1),
        (5, 3, 1),
        (4, 3, 1),
        (2, 3, 1),
        (1, 3, 1),
        (19, 4, 1),
        (18, 4, 1),
        (15, 4, 1),
        (14, 4, 1),
        (13, 4, 1),
        (11, 4, 1),
        (10, 4, 1);
go


-- =============================================================================
-- Consultas de verificación
--
-- Ejecutar después de la inserción de los datos semilla para confirmar que los datos quedaron correctos.
-- =============================================================================

-- ¿Cuántos municipios hay por cuenca?
select c.nombre as cuenca, count(*) as total_municipios
from municipios m
join cuencas c on c.id = m.cuenca_id
group by c.nombre
order by total_municipios desc;
go

-- ¿En qué cuencas habita el bocachico y en cuáles es nativa?
select e.nombre_comun, e.nombre_cientifico, c.nombre as cuenca, ec.es_nativa
from especies_cuencas ec
join especies e on e.id = ec.especie_id
join cuencas  c on c.id  = ec.cuenca_id
where e.nombre_cientifico = N'Prochilodus magdalenae'
order by c.nombre;
go

-- ¿Qué municipios pertenecen a la cuenca del Sinú?
select m.nombre as municipio, d.nombre as departamento
from municipios m
join departamentos d on d.id = m.departamento_id
join cuencas       c on c.id       = m.cuenca_id
where c.nombre = N'Sinú'
order by m.nombre;
go

-- Verificación de tildes: la longitud debe ser 4 y el código del último
-- carácter 250 (ú). Otro resultado indica un problema de codificación.
select nombre, len(nombre) as longitud, unicode(right(nombre, 1)) as codigo
from cuencas
where id = 4;
go
