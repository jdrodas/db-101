# db-101: Fundamentos de Bases de Datos Relacionales
## Unidad 3: diferencias entre motores

Este documento reúne las diferencias que aparecen en los scripts de esta unidad.
El modelo se describe en [DESCRIPCION_MODELO.md](DESCRIPCION_MODELO.md).

> **Estado del documento.** Las columnas de PostgreSQL y MariaDB están completas y
> validadas con los scripts de la unidad. Las columnas de Oracle y SQL Server recogen las
> diferencias previstas y se confirman, se corrigen o se completan cuando se valida el
> script de cada motor. Las celdas con *(por confirmar)* son las que todavía no se han
> probado.

## 1. Refactorización de `capturas` (`00_schema.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Agregar una columna | `alter table ... add column faena_id integer` | `add column` | `add (faena_id number(10))` | `add faena_id int` (sin la palabra `column`) |
| Activar `not null` | `alter column faena_id set not null` | `modify column faena_id int not null` | `modify (faena_id not null)` | `alter column faena_id int not null` |
| Quitar una llave foránea | `drop constraint captura_pescador_fk` | `drop foreign key captura_pescador_fk` | `drop constraint captura_pescador_fk` | `drop constraint captura_pescador_fk` |
| Retirar `municipio_id` | `drop column`; también elimina su llave foránea y su índice | Hay que quitar antes la llave foránea (`drop foreign key`) y el índice (`drop index`) | Hay que quitar antes la llave foránea, o usar `cascade constraints` *(por confirmar)* | Hay que quitar antes la llave foránea y el índice, o falla *(por confirmar)* |
| Asignar `faena_id` desde otra tabla | `update capturas c set ... from faenas f where ...` | `update capturas c join faenas f on ... set c.faena_id = f.id` | `update` con subconsulta correlacionada, o `merge` | `update c set ... from capturas c join faenas f on ...` |
| Llave foránea compuesta | En la tabla, con `foreign key (a, b) references t (a, b)` | Igual, como restricción de tabla | Igual | Igual |
| Quitar una restricción `unique` (`99_drop.sql`) | `drop constraint nombre` | `drop index nombre`; antes hay que quitar la llave foránea que usa ese índice | `drop constraint nombre` *(por confirmar)* | `drop constraint nombre` *(por confirmar)* |
| Cambiar una columna sin perder su comentario | El comentario es independiente (`comment on column`) | `modify column` reemplaza toda la definición: hay que repetir tipo y comentario | El comentario es independiente (`comment on column`) *(por confirmar)* | No aplica; usa propiedades extendidas *(por confirmar)* |
| Contador de identidad tras un `insert ... select` masivo | Continúa desde el último valor usado | Reserva bloques de valores y deja huecos (538 filas, el siguiente id sería 1025): se corrige con `alter table t auto_increment = 1`, que lo ajusta al máximo más uno | Continúa desde el último valor usado *(por confirmar)* | Continúa desde el último valor usado *(por confirmar)* |
| Privilegios del usuario del modelo | Propietario de los objetos | Necesita `create view, show view` además de los privilegios de la unidad 1 | Privilegio `create view` *(por confirmar)* | Permiso `create view` *(por confirmar)* |

## 2. Fecha y hora (`00_schema.sql`, `08_texto_y_fechas.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Truncar a la hora | `date_trunc('hour', f)` | `cast(date_format(f, '%Y-%m-%d %H:00:00') as datetime)` | `trunc(f, 'hh24')` | `datetrunc(hour, f)` |
| Sumar o restar horas | `f + interval '2 hours'` | `f + interval 2 hour` | `f + interval '2' hour` | `dateadd(hour, 2, f)` |
| Solo la fecha de un `timestamp` | `f::date` o `date(f)` | `date(f)` | `trunc(f)` | `cast(f as date)` |
| Duración o diferencia entre fechas | La resta de `timestamp` devuelve un `interval`; en horas, `extract(epoch from a - b) / 3600.0`. La resta de `date` devuelve días enteros | `timediff(a, b)` devuelve `HH:MM:SS`; en horas, `timestampdiff(second, b, a) / 3600.0`. La resta con `-` no sirve: opera sobre números. Entre dos fechas, `datediff(a, b)` | La resta devuelve días; se multiplica por 24 para horas *(por confirmar)* | `datediff(hour, b, a)` |
| Extraer una parte de la fecha | `extract(hour from f)` | `extract(hour from f)` | `extract(hour from f)` | `datepart(hour, f)` |
| Truncar a mes o semana | `date_trunc('month', f)`, `date_trunc('week', f)` (la semana empieza en lunes) | `cast(date_format(f, '%Y-%m-01') as date)`; la semana, `date(f) - interval weekday(f) day` | `trunc(f, 'mm')`, `trunc(f, 'iw')` *(por confirmar)* | `datetrunc(month, f)`, `datetrunc(iso_week, f)` *(por confirmar)* |
| Dar formato a una fecha | `to_char(f, 'DD/MM/YYYY HH24:MI')` | `date_format(f, '%d/%m/%Y %H:%i')` | `to_char(f, 'DD/MM/YYYY HH24:MI')` | `format(f, 'dd/MM/yyyy HH:mm')` |
| Hora actual de la sesión | `current_timestamp` (con zona), `localtimestamp` (sin zona) | `now()` (en la zona `time_zone` de la sesión; sin zona en el valor), `utc_timestamp()` | `systimestamp`, `localtimestamp` | `sysdatetime()` |
| Día de la semana ISO (1 = lunes) | `extract(isodow from f)` | `weekday(f) + 1` | `to_char(f, 'D')` depende de la configuración regional *(por confirmar)* | `datepart(iso_week, f)` no es el día; se usa `(datepart(weekday, f) + @@datefirst - 2) % 7 + 1` *(por confirmar)* |
| Tipo de dato para la hora local | `timestamp` (sin zona) | `datetime`; `timestamp` convierte a UTC | `timestamp` (sin zona) *(por confirmar)* | `datetime2` *(por confirmar)* |
| Fecha sin fin ("infinito") | `'infinity'` | Una fecha lejana, como `'9999-12-31'` | Una fecha lejana, como `timestamp '9999-12-31 00:00:00'` | Una fecha lejana, como `'9999-12-31'` |

## 3. JOINs, subconsultas y CTEs

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Lista de valores como tabla | `(values (...), (...)) as v (a, b)` | No admite alias de columnas; se reescribe con `select ... union all select ...`, y el primer `select` nombra las columnas | `(values ...)` admitido desde 23ai *(por confirmar)* | `(values (...), (...)) as v (a, b)` |
| `full join` | Sí | No existe; se combina `left join` y `right join` con `union` (o `union all` si se filtran las filas sin pareja) | Sí | Sí |
| CTE recursiva | `with recursive` | `with recursive` | `with` (sin la palabra `recursive`) y con la lista de columnas | `with` (sin la palabra `recursive`) |
| Sumar un día en la recursión | `dia + interval '1 day'` | `dia + interval 1 day` | `dia + 1` | `dateadd(day, 1, dia)` |
| Ordenar con los nulos al final | `order by x nulls last` | `order by x is null, x` | `order by x nulls last` | `order by case when x is null then 1 else 0 end, x` |
| Limitar filas | `limit` | `limit` | `fetch first n rows only` | `top (n)` |
| Referencia correlacionada dentro de una tabla derivada anidada (`04_subqueries.sql`, 4.2) | Sí | No (`ERROR 1054`, columna desconocida); la correlación se mueve al `where` de la subconsulta y el cálculo se repite | Puede rechazarla (`ORA-00904`); se reescribe sin el anidamiento *(por confirmar)* | Sí *(por confirmar)* |

## 4. Funciones de ventana y vistas

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| `rank`, `dense_rank`, `row_number`, `lag`, `lead`, `sum() over` | Sí | Sí | Sí | Sí |
| Acumulado sobre un agregado, `sum(sum(x)) over (...)` | Sí | Sí | Sí | Sí |
| Días entre una fecha y la siguiente (`lead`) | `lead(date(f)) over (...) - date(f)` | `datediff(lead(date(f)) over (...), date(f))`; el operador `-` no da días | `lead(trunc(f)) over (...) - trunc(f)` *(por confirmar)* | `datediff(day, f, lead(f) over (...))` |
| Crear o reemplazar una vista | `create view` | `create view` | `create or replace view` | `create view` |
| Comentario sobre una vista | `comment on view` | No disponible | `comment on table` *(por confirmar)* | No disponible; se usan propiedades extendidas |

## 5. Texto (`08_texto_y_fechas.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Parte de un texto antes del guion (`CART` de `CART-001`) | `split_part(m, '-', 1)` | `substring_index(m, '-', 1)` | `substr(m, 1, instr(m, '-') - 1)` | `left(m, charindex('-', m) - 1)` |
| Concatenar | `\|\|` | `concat()`; `\|\|` es el operador `or` | `\|\|` | `concat()` o `+` |
| Rellenar con ceros | `lpad(cast(x as varchar), 4, '0')` | `lpad(x, 4, '0')` | `lpad(x, 4, '0')` | `right('0000' + cast(x as varchar), 4)` |
| Posición de un carácter | `position('-' in m)` | `locate('-', m)` | `instr(m, '-')` | `charindex('-', m)` |
| Tramo de un texto | `substring(m from p)`; `left(m, n)` | `substring(m, p)`; `left(m, n)` | `substr(m, p)` | `substring(m, p, len(m))`; `left(m, n)` |
| Buscar sin distinguir mayúsculas | `ilike` | `lower(m) like ...`; `like` distingue mayúsculas con la intercalación `utf8mb4_uca1400_as_cs` | `lower(m) like ...` | `like` (depende de la collation) *(por confirmar)* |
| Agrupar textos en una lista | `string_agg(m, ', ' order by m)` | `group_concat(m order by m separator ', ')` | `listagg(m, ', ') within group (order by m)` | `string_agg(m, ', ') within group (order by m)` |
| Validar un formato con expresión regular | `m !~ '^[A-Z]+-[0-9]{3}$'` | `m not regexp '^[A-Z]+-[0-9]{3}$'` (distingue mayúsculas por la intercalación) | `not regexp_like(m, '^[A-Z]+-[0-9]{3}$')` | No hay expresiones regulares; se usa `like '[A-Z]%-[0-9][0-9][0-9]'` *(por confirmar)* |
| Contar caracteres | `length(m)` | `char_length(m)`; `length()` cuenta bytes | `length(m)` | `len(m)` |
| Convertir texto a entero | `cast(x as integer)` | `cast(x as signed)` (o `signed integer`) | `to_number(x)` | `cast(x as int)` |

## 6. Validaciones (`02_validaciones.sql`)

Mensajes que producen las pruebas de la sección 1 del script:

| Violación | PostgreSQL (SQLSTATE) | MariaDB | Oracle | SQL Server |
|---|---|---|---|---|
| Restricción `check` (capacidad, impulsión, fechas) | `23514` | `ERROR 4025` | `ORA-02290` | `Msg 547` |
| Clave foránea simple o compuesta | `23503` | `ERROR 1452` | `ORA-02291` | `Msg 547` |
| Clave primaria o valor único duplicado | `23505` | `ERROR 1062` | `ORA-00001` | `Msg 2627` |

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Iniciar la transacción de la sección 3 | `begin` | `start transaction` | Implícito, con la primera instrucción que modifica datos | `begin transaction` |
| Un error rechazado consume un valor de identidad | Sí (la siguiente faena empieza en 554) | Sí (también consumen valor las inserciones rechazadas de `capturas`) | Sí *(por confirmar)* | Sí *(por confirmar)* |
