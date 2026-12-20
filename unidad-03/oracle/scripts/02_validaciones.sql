-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Oracle AI Database 26ai Free

-- Unidad 3: SQL avanzado
-- Archivo: 02_validaciones.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de la unidad 3 antes de este script.

-- Propósito:
-- Comprobar que las restricciones rechazan datos inválidos y verificar las reglas
-- del dominio que el esquema todavía no puede garantizar, entre ellas las
-- capacidades de personas y de carga de cada embarcación.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Validación de restricciones
-- Cada sentencia debe fallar con un error de integridad.
-- Ejecutar de forma independiente, no dentro de una transacción activa.
-- -----------------------------------------------------------------------------

-- Prueba 1: capacidad_personas = 0 debe violar tipo_embarcacion_capacidad_personas_ck
-- Resultado esperado: ORA-02290: check constraint (PESCA_USR.TIPO_EMBARCACION_CAPACIDAD_PERSONAS_CK) violated

insert into tipos_embarcacion (nombre, impulsion, capacidad_personas, capacidad_carga_kg)
values ('Balsa', 'remo', 0, 100.00);


-- Prueba 2: impulsion distinta de 'motor' o 'remo' debe violar tipo_embarcacion_impulsion_ck
-- Resultado esperado: ORA-02290: check constraint (PESCA_USR.TIPO_EMBARCACION_IMPULSION_CK) violated

insert into tipos_embarcacion (nombre, impulsion, capacidad_personas, capacidad_carga_kg)
values ('Velero', 'vela', 4, 300.00);


-- Prueba 3: matrícula duplicada debe violar embarcacion_matricula_uk
-- Resultado esperado: ORA-00001: unique constraint (PESCA_USR.EMBARCACION_MATRICULA_UK) violated

insert into embarcaciones (matricula, tipo_embarcacion_id, municipio_id)
select 'CART-001', te.id, m.id
from tipos_embarcacion te, municipios m
where te.nombre = 'Canoa artesanal'
  and m.nombre  = 'Cartagena De Indias';


-- Prueba 4: fecha_retorno anterior a fecha_salida debe violar faena_fechas_ck
-- Resultado esperado: ORA-02290: check constraint (PESCA_USR.FAENA_FECHAS_CK) violated

insert into faenas (embarcacion_id, municipio_id, fecha_salida, fecha_retorno)
select e.id, e.municipio_id, timestamp '2026-05-01 10:00:00', timestamp '2026-05-01 08:00:00'
from embarcaciones e
where e.matricula = 'CART-001';


-- Prueba 5: embarcación inexistente debe violar faena_embarcacion_fk
-- Resultado esperado: ORA-02291: integrity constraint (PESCA_USR.FAENA_EMBARCACION_FK) violated - parent key not found

insert into faenas (embarcacion_id, municipio_id, fecha_salida, fecha_retorno)
select 9999, m.id, timestamp '2026-05-01 05:00:00', timestamp '2026-05-01 14:00:00'
from municipios m
where m.nombre = 'Cartagena De Indias';


-- Prueba 6: el mismo pescador dos veces en una faena debe violar faenas_pescadores_pk
-- Resultado esperado: ORA-00001: unique constraint (PESCA_USR.FAENAS_PESCADORES_PK) violated

insert into faenas_pescadores (faena_id, pescador_id)
select fp.faena_id, fp.pescador_id
from faenas_pescadores fp
where fp.faena_id = (select min(id) from faenas);


-- Prueba 7: captura de un pescador que no participó en la faena debe violar
-- captura_faena_pescador_fk. El pescador 1 (Dibulla) no va en la faena de la
-- embarcación CART-002 del 1 de abril de 2026.
-- Resultado esperado: ORA-02291: integrity constraint (PESCA_USR.CAPTURA_FAENA_PESCADOR_FK) violated - parent key not found

insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 1, 11, 6, 5.00, timestamp '2026-04-01 10:00:00'
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
where e.matricula = 'CART-002'
  and f.fecha_salida = timestamp '2026-04-01 05:00:00';


-- Prueba 8: la misma captura dos veces en una faena debe violar
-- captura_faena_pescador_especie_metodo_cantidad_fecha_uk
-- Resultado esperado: ORA-00001: unique constraint
-- (PESCA_USR.CAPTURA_FAENA_PESCADOR_ESPECIE_METODO_CANTIDAD_FECHA_UK) violated

insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora
from capturas
where id = (select min(id) from capturas);


-- -----------------------------------------------------------------------------
-- 2. Reglas del dominio verificadas con consultas
-- Todas las consultas deben devolver cero filas.
-- Estas reglas involucran varias tablas. El esquema no puede garantizarlas con
-- los conceptos vistos hasta esta unidad: un check no valida datos de otras
-- tablas. Por ahora se verifican con consultas; en la unidad 4 los triggers
-- las hacen cumplir en cada inserción.
-- -----------------------------------------------------------------------------

-- Regla 1: una especie solo se captura en municipios de las cuencas donde está
-- registrada. El municipio de la captura es ahora el municipio de su faena.

select c.id, e.nombre_comun, m.nombre as municipio, cu.nombre as cuenca
from capturas c
join faenas     f  on f.id  = c.faena_id
join especies   e  on e.id  = c.especie_id
join municipios m  on m.id  = f.municipio_id
join cuencas    cu on cu.id = m.cuenca_id
where not exists (
    select 1
    from especies_cuencas ec
    where ec.especie_id = c.especie_id
      and ec.cuenca_id  = m.cuenca_id
);


-- Regla 2: toda faena tiene al menos un pescador.

select f.id as faena_id, emb.matricula, f.fecha_salida
from faenas f
join embarcaciones emb on emb.id = f.embarcacion_id
where not exists (
    select 1
    from faenas_pescadores fp
    where fp.faena_id = f.id
);


-- Regla 3: el número de pescadores de una faena no supera la capacidad de
-- personas del tipo de su embarcación.

select f.id as faena_id,
       emb.matricula,
       te.nombre as tipo,
       te.capacidad_personas,
       count(fp.pescador_id) as total_pescadores
from faenas f
join embarcaciones     emb on emb.id = f.embarcacion_id
join tipos_embarcacion te  on te.id  = emb.tipo_embarcacion_id
join faenas_pescadores fp  on fp.faena_id = f.id
group by f.id, emb.matricula, te.nombre, te.capacidad_personas
having count(fp.pescador_id) > te.capacidad_personas;


-- Regla 4: la suma de kg capturados en una faena no supera la capacidad de
-- carga del tipo de su embarcación.

select f.id as faena_id,
       emb.matricula,
       te.nombre as tipo,
       te.capacidad_carga_kg,
       sum(c.cantidad_kg) as total_kg
from faenas f
join embarcaciones     emb on emb.id = f.embarcacion_id
join tipos_embarcacion te  on te.id  = emb.tipo_embarcacion_id
join capturas          c   on c.faena_id = f.id
group by f.id, emb.matricula, te.nombre, te.capacidad_carga_kg
having sum(c.cantidad_kg) > te.capacidad_carga_kg;


-- Regla 5: cada captura ocurre entre la salida y el retorno de su faena.
-- En una faena en curso (fecha_retorno nula) solo cuenta la salida.

select c.id as captura_id, f.id as faena_id, c.fecha_hora, f.fecha_salida, f.fecha_retorno
from capturas c
join faenas f on f.id = c.faena_id
where c.fecha_hora < f.fecha_salida
   or c.fecha_hora > f.fecha_retorno;


-- Regla 6: un pescador no participa en dos faenas que se solapan en el tiempo.
-- Una faena en curso se trata como si no terminara nunca. Oracle no tiene el
-- valor 'infinity' de PostgreSQL: se usa una fecha lejana, '9999-12-31'.

select fp1.pescador_id, f1.id as faena_a, f2.id as faena_b
from faenas_pescadores fp1
join faenas_pescadores fp2 on fp2.pescador_id = fp1.pescador_id
                          and fp2.faena_id    > fp1.faena_id
join faenas f1 on f1.id = fp1.faena_id
join faenas f2 on f2.id = fp2.faena_id
where f1.fecha_salida < coalesce(f2.fecha_retorno, timestamp '9999-12-31 00:00:00')
  and f2.fecha_salida < coalesce(f1.fecha_retorno, timestamp '9999-12-31 00:00:00');


-- Regla 7: una embarcación no está en dos faenas que se solapan en el tiempo.

select f1.embarcacion_id, f1.id as faena_a, f2.id as faena_b
from faenas f1
join faenas f2 on f2.embarcacion_id = f1.embarcacion_id
              and f2.id > f1.id
where f1.fecha_salida < coalesce(f2.fecha_retorno, timestamp '9999-12-31 00:00:00')
  and f2.fecha_salida < coalesce(f1.fecha_retorno, timestamp '9999-12-31 00:00:00');


-- -----------------------------------------------------------------------------
-- 3. Las reglas se detectan, pero no se impiden
-- El esquema acepta datos que rompen las reglas 3 y 4. Las consultas de la
-- sección anterior los encuentran, pero solo después de insertarlos. Se usa una
-- transacción para deshacer los cambios al final.
-- Ejecutar el bloque completo, de la primera instrucción a rollback. Oracle no
-- tiene una instrucción para iniciar la transacción: empieza con el primer
-- INSERT. Comprobar que la herramienta no confirma automáticamente (autocommit).
-- -----------------------------------------------------------------------------

-- La faena STA-002 del 1 de abril va en una canoa para 2 personas y 80 kg.
-- Se agregan dos pescadores más (3 en total) y una captura de 120 kg.
insert into faenas_pescadores (faena_id, pescador_id)
select f.id, p.id
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
    cross join pescadores p
where e.matricula = 'STA-002'
  and f.fecha_salida = timestamp '2026-04-01 06:00:00'
  and p.id in (9, 35);

insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 54, 11, 6, 120.00, timestamp '2026-04-01 11:00:00'
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
where e.matricula = 'STA-002'
  and f.fecha_salida = timestamp '2026-04-01 06:00:00';

-- Regla 3: ahora devuelve la faena con 3 pescadores en una canoa de 2
select f.id as faena_id, emb.matricula, te.capacidad_personas, count(fp.pescador_id) as total_pescadores
from faenas f
join embarcaciones     emb on emb.id = f.embarcacion_id
join tipos_embarcacion te  on te.id  = emb.tipo_embarcacion_id
join faenas_pescadores fp  on fp.faena_id = f.id
group by f.id, emb.matricula, te.capacidad_personas
having count(fp.pescador_id) > te.capacidad_personas;

-- Regla 4: ahora devuelve la faena con 129.80 kg en una canoa de 80 kg
select f.id as faena_id, emb.matricula, te.capacidad_carga_kg, sum(c.cantidad_kg) as total_kg
from faenas f
join embarcaciones     emb on emb.id = f.embarcacion_id
join tipos_embarcacion te  on te.id  = emb.tipo_embarcacion_id
join capturas          c   on c.faena_id = f.id
group by f.id, emb.matricula, te.capacidad_carga_kg
having sum(c.cantidad_kg) > te.capacidad_carga_kg;

rollback;
