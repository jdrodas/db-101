-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

-- Unidad 3: SQL avanzado
-- Archivo: 00_schema.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Haber ejecutado 00_schema.sql y 01_seed.sql de las unidades 1 y 2.

-- Propósito:
--   1. Crear cuatro tablas nuevas:
--      - tipos_embarcacion   catálogo de tipos con capacidades operativas
--      - embarcaciones       embarcaciones individuales registradas
--      - faenas              viajes de pesca organizados
--      - faenas_pescadores   participación de pescadores en cada faena (N:M)
--   2. Refactorizar la tabla capturas: retira municipio_id y agrega faena_id.
--      La estrategia usa ALTER TABLE y asigna cada captura existente a una
--      faena real, para conservar todos los datos de la unidad 2.

-- Importante:
-- La refactorización modifica la estructura de capturas. Ejecutarla una sola
-- vez, sobre una base de datos con los datos de las unidades anteriores
-- correctamente cargados. Para volver al estado de la unidad 2 se ejecuta
-- 99_drop.sql de esta unidad.
-- =============================================================================

use pesca_db;
set names utf8mb4;

-- -----------------------------------------------------------------------------
-- Conexión (desde la terminal del equipo anfitrión)
-- Ejecutarlas solo si se hace desde consola. Todas tienen alternativas desde
--  las GUI del IDE o del Docker Desktop
-- Las líneas están comentadas porque no son instrucciones SQL.
-- -----------------------------------------------------------------------------

-- Iniciar el contenedor creado en la unidad 1
--   docker start mariadb-pesca

-- Ingresar a la base de datos con el usuario del modelo (pide la contraseña)
--   docker exec -it mariadb-pesca mariadb --default-character-set=utf8mb4 -u pesca_usr -p pesca_db


-- -----------------------------------------------------------------------------
-- Creación de tablas nuevas en el modelo de datos (con el usuario pesca_usr)
-- -----------------------------------------------------------------------------

-- 1. tipos_embarcacion
create table tipos_embarcacion (
    id                  int             not null auto_increment comment 'Identificador del tipo de embarcación.',
    nombre              varchar(100)    not null comment 'Nombre del tipo de embarcación.',
    impulsion           varchar(20)     not null comment 'Forma de impulsión: motor o remo.',
    capacidad_personas  int             not null comment 'Número máximo de personas a bordo.',
    capacidad_carga_kg  decimal(8,2)    not null comment 'Capacidad máxima de carga en kilogramos.',
    primary key (id),
    constraint tipo_embarcacion_nombre_uk unique (nombre),
    constraint tipo_embarcacion_impulsion_ck check (impulsion in ('motor', 'remo')),
    constraint tipo_embarcacion_capacidad_personas_ck check (capacidad_personas > 0),
    constraint tipo_embarcacion_capacidad_carga_ck check (capacidad_carga_kg > 0)
) comment = 'Catálogo de tipos de embarcación con sus características operativas.';


-- 2. embarcaciones
create table embarcaciones (
    id                  int             not null auto_increment comment 'Identificador de la embarcación.',
    matricula           varchar(50)     not null comment 'Matrícula oficial de la embarcación.',
    tipo_embarcacion_id int             not null comment 'Tipo de embarcación con sus características operativas.',
    municipio_id        int             not null comment 'Municipio donde opera habitualmente la embarcación (puerto base).',
    primary key (id),
    constraint embarcacion_matricula_uk unique (matricula),
    constraint embarcacion_tipo_fk foreign key (tipo_embarcacion_id) references tipos_embarcacion (id),
    constraint embarcacion_municipio_fk foreign key (municipio_id) references municipios (id)
) comment = 'Embarcaciones individuales registradas en el dominio pesquero.';


-- 3. faenas
    -- fecha_salida y fecha_retorno son datetime: guardan la hora local de
    -- Colombia (UTC-5) tal como se escribe, igual que fecha_hora en capturas.
    -- En MariaDB el tipo timestamp no sirve para esto: convierte a UTC.
create table faenas (
    id                  int             not null auto_increment comment 'Identificador de la faena.',
    embarcacion_id      int             not null comment 'Embarcación utilizada en la faena.',
    municipio_id        int             not null comment 'Municipio de salida de la faena.',
    fecha_salida        datetime        not null comment 'Fecha y hora local de Colombia (UTC-5) de inicio de la faena.',
    fecha_retorno       datetime        comment 'Fecha y hora local de Colombia (UTC-5) de retorno. NULL indica faena en curso.',
    primary key (id),
    constraint faena_embarcacion_fk foreign key (embarcacion_id) references embarcaciones (id),
    constraint faena_municipio_fk foreign key (municipio_id) references municipios (id),
    constraint faena_fechas_ck check (fecha_retorno > fecha_salida)
) comment = 'Viaje de pesca organizado. Agrupa las capturas de un mismo viaje.';


-- 4. faenas_pescadores
create table faenas_pescadores (
    faena_id            int             not null comment 'Referencia a la faena.',
    pescador_id         int             not null comment 'Referencia al pescador participante.',
    primary key (faena_id, pescador_id),
    constraint faena_pescador_faena_fk foreign key (faena_id) references faenas (id),
    constraint faena_pescador_pescador_fk foreign key (pescador_id) references pescadores (id)
) comment = 'Participación de pescadores en faenas. Resuelve la relación N:M entre faenas y pescadores.';


-- -----------------------------------------------------------------------------
-- Refactorización de la tabla capturas
-- -----------------------------------------------------------------------------

-- Objetivo: retirar municipio_id y agregar faena_id.
--
-- En la unidad 2 cada captura guarda el municipio donde ocurrió. Ahora el
-- municipio es un dato de la faena, y la captura pertenece a una faena.
-- Estrategia en cuatro pasos para conservar los datos existentes:
--
--   Paso 1 - Agregar faena_id como columna sin NOT NULL ni FK todavía.
--            Las filas existentes no tienen valor para esta columna.
--
--   Paso 2 - Crear el catálogo de tipos, una embarcación por municipio y una
--            faena por cada pescador y día con capturas, con su tripulación,
--            y asignar cada captura a su faena.
--
--   Paso 3 - Activar NOT NULL, la llave foránea compuesta y retirar
--            municipio_id.
--
--   Paso 4 - Agregar una restricción de unicidad que impida registrar la
--            misma captura dos veces en una faena.
--
-- IMPORTANTE: este proceso ilustra cómo migrar un esquema sin perder datos.
-- Las capturas de la unidad 2 no dicen en qué embarcación ni en qué viaje se
-- hicieron. Aquí se infiere con una regla simple, válida para estos datos: un
-- pescador sale a faena un día y captura en su municipio. En un sistema real
-- este paso exige analizar los datos y confirmar con los pescadores.


-- Paso 1: agregar faena_id sin restricciones

alter table capturas
    add column faena_id int comment 'Faena en la que se realizó la captura.';


-- Paso 2: catálogo de tipos, embarcaciones, faenas y tripulación

-- Verificación previa: la regla de asignación supone un solo pescador por
-- municipio y por día. Esta consulta debe devolver cero filas.
select c.municipio_id, date(c.fecha_hora) as dia, count(distinct c.pescador_id) as pescadores
from capturas c
group by c.municipio_id, date(c.fecha_hora)
having count(distinct c.pescador_id) > 1;

-- Catálogo de tipos de embarcación
insert into tipos_embarcacion (nombre, impulsion, capacidad_personas, capacidad_carga_kg)
values
    ('Piragua',             'remo',  1,  40.00),
    ('Canoa artesanal',     'remo',  2,  80.00),
    ('Lancha pequeña',      'motor', 4, 250.00),
    ('Bote motor mediano',  'motor', 6, 500.00);

-- Una embarcación por municipio, con el tipo de mayor capacidad.
-- Las capturas no indican qué embarcación se usó; ante la duda se asigna la
-- más grande, para que ninguna faena supere la capacidad de su embarcación.
-- La matrícula combina un prefijo del municipio y un consecutivo de tres dígitos.
-- MariaDB no permite darle nombres a las columnas de una lista VALUES en el
-- FROM, así que la lista se escribe como una unión de SELECT; los nombres
-- de las columnas los toma del primero.
insert into embarcaciones (matricula, tipo_embarcacion_id, municipio_id)
select
    concat(v.prefijo, '-001'),
    (select id from tipos_embarcacion where nombre = 'Bote motor mediano'),
    m.id
from (
    select 'ACAN' as prefijo, 'Acandí' as nombre_municipio
    union all select 'ACHI', 'Achí'
    union all select 'ALRO', 'Altos Del Rosario'
    union all select 'AYAP', 'Ayapel'
    union all select 'BSO', 'Bahía Solano'
    union all select 'BBAU', 'Bajo Baudó'
    union all select 'BARR', 'Barrancabermeja'
    union all select 'BAQ', 'Barranquilla'
    union all select 'BUEN', 'Buenavista'
    union all select 'CAIM', 'Caimito'
    union all select 'CART', 'Cartagena De Indias'
    union all select 'CAUC', 'Caucasia'
    union all select 'CHIM', 'Chimichagua'
    union all select 'CICU', 'Cicuco'
    union all select 'CIEN', 'Ciénaga'
    union all select 'CORD', 'Córdoba'
    union all select 'DIBU', 'Dibulla'
    union all select 'EBAN', 'El Banco'
    union all select 'GALE', 'Galeras'
    union all select 'HOBO', 'Hobo'
    union all select 'JUR', 'Juradó'
    union all select 'LDOR', 'La Dorada'
    union all select 'LOR', 'Lorica'
    union all select 'MAG', 'Magangué'
    union all select 'MALA', 'Malambo'
    union all select 'MANA', 'Manaure'
    union all select 'MOMI', 'Momil'
    union all select 'MONT', 'Montecristo'
    union all select 'NECH', 'Nechí'
    union all select 'NECO', 'Necoclí'
    union all select 'NUQ', 'Nuquí'
    union all select 'PELA', 'Pelaya'
    union all select 'PINI', 'Pinillos'
    union all select 'PUEB', 'Puebloviejo'
    union all select 'PWIL', 'Puerto Wilches'
    union all select 'RIOH', 'Riohacha'
    union all select 'SANT', 'San Antero'
    union all select 'SBEN', 'San Benito Abad'
    union all select 'SBVI', 'San Bernardo Del Viento'
    union all select 'SJAC', 'San Jacinto Del Cauca'
    union all select 'SJUR', 'San Juan De Urabá'
    union all select 'SMAR', 'San Marcos'
    union all select 'SONO', 'San Onofre'
    union all select 'SCAT', 'Santa Catalina'
    union all select 'MOMP', 'Santa Cruz De Mompox'
    union all select 'STA', 'Santa Marta'
    union all select 'TOLU', 'Santiago De Tolú'
    union all select 'SIMI', 'Simití'
    union all select 'SUCR', 'Sucre'
    union all select 'TAMA', 'Tamalameque'
    union all select 'TENE', 'Tenerife'
    union all select 'TIER', 'Tierralta'
    union all select 'TURB', 'Turbo'
    union all select 'URIB', 'Uribia'
    union all select 'VENE', 'Venecia'
    union all select 'YAGU', 'Yaguará'
) as v
join municipios m on m.nombre = v.nombre_municipio
order by m.id;

-- Una faena por cada pescador y día con capturas, desde el municipio de las
-- capturas y con la embarcación de ese municipio.
-- La salida es una hora antes de la hora de la primera captura, y el retorno
-- es dos horas después de la hora de la última captura (se trunca a la hora
-- en punto antes de sumar). Así la faena empieza antes de la primera captura
-- y termina después de la última.
-- MariaDB no tiene date_trunc: se trunca con date_format a la hora en punto y
-- se convierte de nuevo a datetime con cast.
insert into faenas (embarcacion_id, municipio_id, fecha_salida, fecha_retorno)
select
    e.id,
    c.municipio_id,
    cast(date_format(min(c.fecha_hora), '%Y-%m-%d %H:00:00') as datetime) - interval 1 hour,
    cast(date_format(max(c.fecha_hora), '%Y-%m-%d %H:00:00') as datetime) + interval 2 hour
from capturas c
    join embarcaciones e on e.municipio_id = c.municipio_id
group by e.id, c.municipio_id, c.pescador_id, date(c.fecha_hora)
order by min(c.fecha_hora), c.municipio_id;

-- Tripulación: el pescador que hizo las capturas de cada faena
insert into faenas_pescadores (faena_id, pescador_id)
select distinct f.id, c.pescador_id
from capturas c
    join faenas f on f.municipio_id = c.municipio_id
                 and date(f.fecha_salida) = date(c.fecha_hora);

-- Asignar a cada captura la faena de su municipio y su día.
-- En MariaDB el UPDATE con otra tabla se escribe con JOIN antes del SET.
update capturas c
    join faenas f on f.municipio_id = c.municipio_id
                 and date(f.fecha_salida) = date(c.fecha_hora)
set c.faena_id = f.id;


-- Contadores de identificadores.
-- En un INSERT ... SELECT, MariaDB (InnoDB) reserva los identificadores en
-- bloques cuyo tamaño no conoce de antemano. Al terminar sobran identificadores
-- reservados que no se usaron, y la siguiente fila insertada saltaría de 538 a
-- 1025, por ejemplo. Es inofensivo, pero se reinicia el contador para que
-- continúe desde el último identificador existente, igual que en los demás
-- motores. Con valor 1, MariaDB lo ajusta al mayor id existente más uno.
alter table embarcaciones auto_increment = 1;
alter table faenas        auto_increment = 1;


-- Paso 3: activar restricciones y retirar municipio_id

-- Verificar que todas las capturas tienen faena_id antes de activar NOT NULL.
-- Si este SELECT devuelve un valor mayor que cero, detenerse y revisar.
select count(*) as capturas_sin_faena
from capturas
where faena_id is null;

-- En MariaDB MODIFY reemplaza la definición completa de la columna: hay que
-- repetir el tipo y el comentario, o se pierden.
alter table capturas
    modify column faena_id int not null comment 'Faena en la que se realizó la captura.';

-- Llave foránea compuesta: una captura solo puede ser de un pescador que
-- participó en la faena. También garantiza que la faena exista.
-- Reemplaza a la llave foránea simple sobre pescador_id de la unidad 2.
-- En MariaDB las llaves foráneas se eliminan con DROP FOREIGN KEY. El índice
-- captura_pescador_ix de la unidad 2 se conserva.
alter table capturas
    drop foreign key captura_pescador_fk;

alter table capturas
    add constraint captura_faena_pescador_fk
        foreign key (faena_id, pescador_id) references faenas_pescadores (faena_id, pescador_id);

-- Retirar municipio_id de capturas. El municipio se obtiene ahora a través de
-- faenas. A diferencia de PostgreSQL, MariaDB no permite quitar la columna
-- mientras exista su llave foránea: primero se elimina la llave y luego el
-- índice captura_municipio_ix, y al final la columna.
alter table capturas
    drop foreign key captura_municipio_fk;

drop index captura_municipio_ix on capturas;

alter table capturas
    drop column municipio_id;


-- Paso 4: unicidad de la captura dentro de la faena

alter table capturas
    add constraint captura_faena_pescador_especie_metodo_cantidad_fecha_uk
        unique (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora);


-- -----------------------------------------------------------------------------
-- Índices de soporte
-- MariaDB indexa las claves primarias, las restricciones unique y también las
-- claves foráneas. Al crear un índice propio sobre una clave foránea, este
-- reemplaza al que se había generado automáticamente.
-- En capturas no hace falta un índice propio para faena_id: lo cubren la llave
-- foránea compuesta (faena_id, pescador_id) y la restricción de unicidad, que
-- empiezan por esa columna. La clave primaria de faenas_pescadores ya cubre
-- faena_id.
-- -----------------------------------------------------------------------------

create index embarcacion_tipo_ix        on embarcaciones        (tipo_embarcacion_id);
create index embarcacion_municipio_ix   on embarcaciones        (municipio_id);

create index faena_embarcacion_ix       on faenas               (embarcacion_id);
create index faena_municipio_ix         on faenas               (municipio_id);
create index faena_fecha_salida_ix      on faenas               (fecha_salida);

create index faena_pescador_ix          on faenas_pescadores    (pescador_id);


-- -----------------------------------------------------------------------------
-- Verificación de la refactorización
-- Los datos de la unidad 2 se conservan: 593 capturas y 3615.01 kg en total.
-- -----------------------------------------------------------------------------

select count(*) as total_capturas, sum(cantidad_kg) as total_kg
from capturas;

-- Una embarcación por municipio (56) y una faena por pescador y día (538)
select
    (select count(*) from embarcaciones)       as embarcaciones,
    (select count(*) from faenas)              as faenas,
    (select count(*) from faenas_pescadores)   as participaciones;
