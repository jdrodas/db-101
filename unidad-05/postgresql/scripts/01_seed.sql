-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 5: Transacciones, concurrencia y pruebas
-- Archivo: 01_seed.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql de esta unidad. Ejecutar este script completo, una
-- sola vez.

-- Propósito:
-- Insertar las faenas abiertas y las capturas que usan las pruebas de la unidad.
-- Las cuotas no se insertan aquí: se registran cuando ya existen los triggers,
-- porque el saldo inicial lo calcula la base de datos a partir de estas
-- capturas.
-- Todos los datos tienen propósitos académicos: no representan la realidad de la
-- pesca artesanal en Colombia.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Faenas abiertas de agosto de 2026
-- Dos en la cuenca Caribe (CIEN-001 y BAQ-001), para que dos sesiones puedan
-- registrar capturas en faenas distintas contra la misma cuota, y una en la
-- cuenca Magdalena (MAG-003), para las cuotas nacionales.
-- -----------------------------------------------------------------------------

insert into faenas (embarcacion_id, municipio_id, fecha_salida)
select e.id, e.municipio_id, v.fecha_salida
from (values
    (1, 'CIEN-001', timestamp '2026-08-03 05:00:00'),
    (2, 'BAQ-001',  timestamp '2026-08-03 05:30:00'),
    (3, 'MAG-003',  timestamp '2026-08-03 06:00:00')
) as v (orden, matricula, fecha_salida)
    join embarcaciones e on e.matricula = v.matricula
order by v.orden;

insert into faenas_pescadores (faena_id, pescador_id)
select f.id, v.pescador_id
from (values
    ('CIEN-001', timestamp '2026-08-03 05:00:00', 35),
    ('BAQ-001',  timestamp '2026-08-03 05:30:00', 56),
    ('MAG-003',  timestamp '2026-08-03 06:00:00', 8)
) as v (matricula, fecha_salida, pescador_id)
    join embarcaciones e on e.matricula = v.matricula
    join faenas        f on f.embarcacion_id = e.id
                        and f.fecha_salida = v.fecha_salida;


-- -----------------------------------------------------------------------------
-- 2. Capturas anteriores a las cuotas
--      Bocachico   40 kg en el Caribe y 60 kg en el Magdalena
--      Jurel       20 kg en el Caribe
-- El jurel se busca por su cuenca: hay una especie con ese nombre en el Caribe
-- y otra en el Pacífico.
-- -----------------------------------------------------------------------------

insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
select f.id, v.pescador_id, e.id, mp.id, v.cantidad_kg, v.fecha_hora, 'Captura previa a las cuotas'
from (values
    (1, 'CIEN-001', 35, 'Bocachico', 'Atarraya',   40.00, timestamp '2026-08-03 08:00:00'),
    (2, 'CIEN-001', 35, 'Jurel',     'Chinchorro', 20.00, timestamp '2026-08-03 09:00:00'),
    (3, 'MAG-003',  8,  'Bocachico', 'Atarraya',   60.00, timestamp '2026-08-03 10:00:00')
) as v (orden, matricula, pescador_id, nombre_especie, metodo, cantidad_kg, fecha_hora)
    join embarcaciones    emb on emb.matricula = v.matricula
    join faenas           f   on f.embarcacion_id = emb.id
                             and cast(f.fecha_salida as date) = date '2026-08-03'
    join municipios       m   on m.id = f.municipio_id
    join especies_cuencas ec  on ec.cuenca_id = m.cuenca_id
    join especies         e   on e.id = ec.especie_id
                             and e.nombre_comun = v.nombre_especie
    join metodos_pesca    mp  on mp.nombre = v.metodo
order by v.orden;


-- -----------------------------------------------------------------------------
-- Consulta de verificación
-- Resultado esperado: 3 faenas; CIEN-001 con 2 capturas y 60 kg, BAQ-001 sin
-- capturas y MAG-003 con 1 captura y 60 kg.
-- -----------------------------------------------------------------------------

select
    emb.matricula,
    cu.nombre                       as cuenca,
    count(c.id)                     as capturas,
    coalesce(sum(c.cantidad_kg), 0) as kg
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join municipios    m   on m.id = f.municipio_id
    join cuencas       cu  on cu.id = m.cuenca_id
    left join capturas c   on c.faena_id = f.id
where cast(f.fecha_salida as date) = date '2026-08-03'
group by emb.matricula, cu.nombre
order by emb.matricula;
