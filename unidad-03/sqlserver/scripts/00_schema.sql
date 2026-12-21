-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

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

-- -----------------------------------------------------------------------------
-- Conexión (desde la terminal del equipo anfitrión)
-- Ejecutarlas solo si se hace desde consola. Todas tienen alternativas desde
--  las GUI del IDE o del Docker Desktop
-- Las líneas están comentadas porque no son instrucciones SQL.
-- -----------------------------------------------------------------------------

-- Iniciar el contenedor creado en la unidad 1
--   docker start mssql-pesca

-- Ingresar a sqlcmd con el usuario del modelo
--   docker exec -it -e LANG=C.UTF-8 mssql-pesca /opt/mssql-tools18/bin/sqlcmd -S localhost -C -W -U pesca_usr -P unaClav3 -d pesca_db

-- En sqlcmd las instrucciones se ejecutan al escribir go en una línea aparte

use pesca_db;
go

-- =============================================================================
-- Creación de tablas nuevas en el modelo de datos (con el usuario pesca_usr)
-- =============================================================================

-- 1. tipos_embarcacion
create table tipos_embarcacion (
    id                  int identity(1,1)
                                    constraint tipos_embarcacion_pk primary key,
    nombre              nvarchar(100)   not null,
    impulsion           nvarchar(20)    not null,
    capacidad_personas  int             not null,
    capacidad_carga_kg  decimal(8,2)    not null,
    constraint tipo_embarcacion_nombre_uk unique (nombre),
    constraint tipo_embarcacion_impulsion_ck check (impulsion in (N'motor', N'remo')),
    constraint tipo_embarcacion_capacidad_personas_ck check (capacidad_personas > 0),
    constraint tipo_embarcacion_capacidad_carga_ck check (capacidad_carga_kg > 0)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Catálogo de tipos de embarcación con sus características operativas.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'tipos_embarcacion';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Identificador del tipo de embarcación.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'tipos_embarcacion',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Nombre del tipo de embarcación.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'tipos_embarcacion',
    @level2type = N'COLUMN', @level2name = N'nombre';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Forma de impulsión: motor o remo.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'tipos_embarcacion',
    @level2type = N'COLUMN', @level2name = N'impulsion';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Número máximo de personas a bordo.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'tipos_embarcacion',
    @level2type = N'COLUMN', @level2name = N'capacidad_personas';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Capacidad máxima de carga en kilogramos.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'tipos_embarcacion',
    @level2type = N'COLUMN', @level2name = N'capacidad_carga_kg';
go


-- 2. embarcaciones
create table embarcaciones (
    id                  int identity(1,1)
                                    constraint embarcaciones_pk primary key,
    matricula           nvarchar(50)    not null,
    tipo_embarcacion_id int             not null constraint embarcacion_tipo_fk references tipos_embarcacion (id),
    municipio_id        int             not null constraint embarcacion_municipio_fk references municipios (id),
    constraint embarcacion_matricula_uk unique (matricula)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Embarcaciones individuales registradas en el dominio pesquero.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'embarcaciones';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Identificador de la embarcación.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'embarcaciones',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Matrícula oficial de la embarcación.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'embarcaciones',
    @level2type = N'COLUMN', @level2name = N'matricula';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Tipo de embarcación con sus características operativas.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'embarcaciones',
    @level2type = N'COLUMN', @level2name = N'tipo_embarcacion_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Municipio donde opera habitualmente la embarcación (puerto base).',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'embarcaciones',
    @level2type = N'COLUMN', @level2name = N'municipio_id';
go


-- 3. faenas
-- fecha_salida y fecha_retorno son datetime2(0): no almacenan zona horaria,
-- guardan la hora local de Colombia (UTC-5) tal como se escribe, igual que
-- fecha_hora en capturas.
create table faenas (
    id                  int identity(1,1)
                                    constraint faenas_pk primary key,
    embarcacion_id      int             not null constraint faena_embarcacion_fk references embarcaciones (id),
    municipio_id        int             not null constraint faena_municipio_fk references municipios (id),
    fecha_salida        datetime2(0)    not null,
    fecha_retorno       datetime2(0),
    constraint faena_fechas_ck check (fecha_retorno > fecha_salida)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Viaje de pesca organizado. Agrupa las capturas de un mismo viaje.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'faenas';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Identificador de la faena.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'faenas',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Embarcación utilizada en la faena.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'faenas',
    @level2type = N'COLUMN', @level2name = N'embarcacion_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Municipio de salida de la faena.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'faenas',
    @level2type = N'COLUMN', @level2name = N'municipio_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Fecha y hora local de Colombia (UTC-5) de inicio de la faena.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'faenas',
    @level2type = N'COLUMN', @level2name = N'fecha_salida';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Fecha y hora local de Colombia (UTC-5) de retorno. NULL indica faena en curso.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'faenas',
    @level2type = N'COLUMN', @level2name = N'fecha_retorno';
go


-- 4. faenas_pescadores
create table faenas_pescadores (
    faena_id            int             not null constraint faena_pescador_faena_fk references faenas (id),
    pescador_id         int             not null constraint faena_pescador_pescador_fk references pescadores (id),
    constraint faenas_pescadores_pk primary key (faena_id, pescador_id)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Participación de pescadores en faenas. Resuelve la relación N:M entre faenas y pescadores.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'faenas_pescadores';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Referencia a la faena.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'faenas_pescadores',
    @level2type = N'COLUMN', @level2name = N'faena_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Referencia al pescador participante.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'faenas_pescadores',
    @level2type = N'COLUMN', @level2name = N'pescador_id';
go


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
--
-- En SQL Server cada instrucción se separa con go: una columna nueva solo se
-- puede usar en el lote siguiente al que la agrega.


-- Paso 1: agregar faena_id sin restricciones

alter table capturas add faena_id int;
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Faena en la que se realizó la captura.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'capturas',
    @level2type = N'COLUMN', @level2name = N'faena_id';
go


-- Paso 2: catálogo de tipos, embarcaciones, faenas y tripulación

-- Verificación previa: la regla de asignación supone un solo pescador por
-- municipio y por día. Esta consulta debe devolver cero filas.
select c.municipio_id, cast(c.fecha_hora as date) as dia, count(distinct c.pescador_id) as pescadores
from capturas c
group by c.municipio_id, cast(c.fecha_hora as date)
having count(distinct c.pescador_id) > 1;
go

-- Catálogo de tipos de embarcación
insert into tipos_embarcacion (nombre, impulsion, capacidad_personas, capacidad_carga_kg)
values
    (N'Piragua',            N'remo',  1,  40.00),
    (N'Canoa artesanal',    N'remo',  2,  80.00),
    (N'Lancha pequeña',     N'motor', 4, 250.00),
    (N'Bote motor mediano', N'motor', 6, 500.00);
go

-- Una embarcación por municipio, con el tipo de mayor capacidad.
-- Las capturas no indican qué embarcación se usó; ante la duda se asigna la
-- más grande, para que ninguna faena supere la capacidad de su embarcación.
-- La matrícula combina un prefijo del municipio y un consecutivo de tres dígitos.
-- La lista de valores se escribe con values y un alias de tabla con sus columnas.
-- SQL Server concatena textos con + (o con concat()).
insert into embarcaciones (matricula, tipo_embarcacion_id, municipio_id)
select
    v.prefijo + N'-001',
    (select id from tipos_embarcacion where nombre = N'Bote motor mediano'),
    m.id
from (
    values
        (N'ACAN', N'Acandí'),
        (N'ACHI', N'Achí'),
        (N'ALRO', N'Altos Del Rosario'),
        (N'AYAP', N'Ayapel'),
        (N'BSO', N'Bahía Solano'),
        (N'BBAU', N'Bajo Baudó'),
        (N'BARR', N'Barrancabermeja'),
        (N'BAQ', N'Barranquilla'),
        (N'BUEN', N'Buenavista'),
        (N'CAIM', N'Caimito'),
        (N'CART', N'Cartagena De Indias'),
        (N'CAUC', N'Caucasia'),
        (N'CHIM', N'Chimichagua'),
        (N'CICU', N'Cicuco'),
        (N'CIEN', N'Ciénaga'),
        (N'CORD', N'Córdoba'),
        (N'DIBU', N'Dibulla'),
        (N'EBAN', N'El Banco'),
        (N'GALE', N'Galeras'),
        (N'HOBO', N'Hobo'),
        (N'JUR', N'Juradó'),
        (N'LDOR', N'La Dorada'),
        (N'LOR', N'Lorica'),
        (N'MAG', N'Magangué'),
        (N'MALA', N'Malambo'),
        (N'MANA', N'Manaure'),
        (N'MOMI', N'Momil'),
        (N'MONT', N'Montecristo'),
        (N'NECH', N'Nechí'),
        (N'NECO', N'Necoclí'),
        (N'NUQ', N'Nuquí'),
        (N'PELA', N'Pelaya'),
        (N'PINI', N'Pinillos'),
        (N'PUEB', N'Puebloviejo'),
        (N'PWIL', N'Puerto Wilches'),
        (N'RIOH', N'Riohacha'),
        (N'SANT', N'San Antero'),
        (N'SBEN', N'San Benito Abad'),
        (N'SBVI', N'San Bernardo Del Viento'),
        (N'SJAC', N'San Jacinto Del Cauca'),
        (N'SJUR', N'San Juan De Urabá'),
        (N'SMAR', N'San Marcos'),
        (N'SONO', N'San Onofre'),
        (N'SCAT', N'Santa Catalina'),
        (N'MOMP', N'Santa Cruz De Mompox'),
        (N'STA', N'Santa Marta'),
        (N'TOLU', N'Santiago De Tolú'),
        (N'SIMI', N'Simití'),
        (N'SUCR', N'Sucre'),
        (N'TAMA', N'Tamalameque'),
        (N'TENE', N'Tenerife'),
        (N'TIER', N'Tierralta'),
        (N'TURB', N'Turbo'),
        (N'URIB', N'Uribia'),
        (N'VENE', N'Venecia'),
        (N'YAGU', N'Yaguará')
) as v (prefijo, nombre_municipio)
    join municipios m on m.nombre = v.nombre_municipio
order by m.id;
go

-- Una faena por cada pescador y día con capturas, desde el municipio de las
-- capturas y con la embarcación de ese municipio.
-- La salida es una hora antes de la hora de la primera captura, y el retorno
-- es dos horas después de la hora de la última captura (se trunca a la hora
-- en punto antes de sumar). Así la faena empieza antes de la primera captura
-- y termina después de la última.
-- datetrunc(hour, fecha) trunca a la hora en punto; dateadd(hour, n, fecha)
-- suma o resta horas. Con order by, SQL Server asigna los identificadores en
-- ese orden.
insert into faenas (embarcacion_id, municipio_id, fecha_salida, fecha_retorno)
select
    e.id,
    c.municipio_id,
    dateadd(hour, -1, datetrunc(hour, min(c.fecha_hora))),
    dateadd(hour,  2, datetrunc(hour, max(c.fecha_hora)))
from capturas c
    join embarcaciones e on e.municipio_id = c.municipio_id
group by e.id, c.municipio_id, c.pescador_id, cast(c.fecha_hora as date)
order by min(c.fecha_hora), c.municipio_id;
go

-- Tripulación: el pescador que hizo las capturas de cada faena
insert into faenas_pescadores (faena_id, pescador_id)
select distinct f.id, c.pescador_id
from capturas c
    join faenas f on f.municipio_id = c.municipio_id
                 and cast(f.fecha_salida as date) = cast(c.fecha_hora as date);
go

-- Asignar a cada captura la faena de su municipio y su día.
-- En SQL Server el UPDATE con datos de otra tabla se escribe con FROM y JOIN:
-- update alias set ... from tabla alias join otra ...
-- Hay una faena por municipio y día, así que cada captura recibe una sola.
update c
set c.faena_id = f.id
from capturas c
    join faenas f on f.municipio_id = c.municipio_id
                 and cast(f.fecha_salida as date) = cast(c.fecha_hora as date);
go


-- Paso 3: activar restricciones y retirar municipio_id

-- Verificar que todas las capturas tienen faena_id antes de activar NOT NULL.
-- Si este SELECT devuelve un valor mayor que cero, detenerse y revisar.
select count(*) as capturas_sin_faena
from capturas
where faena_id is null;
go

alter table capturas alter column faena_id int not null;
go

-- Llave foránea compuesta: una captura solo puede ser de un pescador que
-- participó en la faena. También garantiza que la faena exista.
-- Reemplaza a la llave foránea simple sobre pescador_id de la unidad 2.
-- El índice captura_pescador_ix de la unidad 2 se conserva.
alter table capturas drop constraint captura_pescador_fk;
go

alter table capturas
    add constraint captura_faena_pescador_fk
        foreign key (faena_id, pescador_id) references faenas_pescadores (faena_id, pescador_id);
go

-- Retirar municipio_id de capturas. El municipio se obtiene ahora a través de
-- faenas. SQL Server no deja retirar una columna con una restricción o un
-- índice que dependan de ella: primero se quitan la llave foránea y el índice.
-- Al retirar la columna también desaparece su descripción (propiedad extendida).
alter table capturas drop constraint captura_municipio_fk;
go

drop index captura_municipio_ix on capturas;
go

alter table capturas drop column municipio_id;
go


-- Paso 4: unicidad de la captura dentro de la faena

alter table capturas
    add constraint captura_faena_pescador_especie_metodo_cantidad_fecha_uk
        unique (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora);
go


-- -----------------------------------------------------------------------------
-- Índices de soporte
-- SQL Server indexa las claves primarias y las restricciones unique, pero no las
-- claves foráneas.
-- En capturas no hace falta un índice propio para faena_id: lo cubre el índice
-- de la restricción de unicidad, que empieza por (faena_id, pescador_id), las
-- mismas columnas de la llave foránea compuesta. La clave primaria de
-- faenas_pescadores ya cubre faena_id.
-- -----------------------------------------------------------------------------

create index embarcacion_tipo_ix        on embarcaciones        (tipo_embarcacion_id);
go
create index embarcacion_municipio_ix   on embarcaciones        (municipio_id);
go
create index faena_embarcacion_ix       on faenas               (embarcacion_id);
go
create index faena_municipio_ix         on faenas               (municipio_id);
go
create index faena_fecha_salida_ix      on faenas               (fecha_salida);
go
create index faena_pescador_ix          on faenas_pescadores    (pescador_id);
go


-- -----------------------------------------------------------------------------
-- Verificación de la refactorización
-- Los datos de la unidad 2 se conservan: 593 capturas y 3615.01 kg en total.
-- -----------------------------------------------------------------------------

select count(*) as total_capturas, sum(cantidad_kg) as total_kg
from capturas;
go

-- Una embarcación por municipio (56) y una faena por pescador y día (538)
select
    (select count(*) from embarcaciones)       as embarcaciones,
    (select count(*) from faenas)              as faenas,
    (select count(*) from faenas_pescadores)   as participaciones;
go

-- Los identificadores de faena siguen el orden cronológico: la primera faena
-- (id 1) debe ser la de salida más temprana, con id consecutivos
select top (3) id, embarcacion_id, fecha_salida, fecha_retorno
from faenas
order by id;
go
