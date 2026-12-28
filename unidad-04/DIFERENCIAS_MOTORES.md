# db-101: Fundamentos de Bases de Datos Relacionales
## Unidad 4: diferencias entre motores

Este documento reúne las diferencias que aparecen en los scripts de esta unidad.
El modelo se describe en [DESCRIPCION_MODELO.md](DESCRIPCION_MODELO.md).

> **Estado del documento.** Las columnas de PostgreSQL, MariaDB y Oracle corresponden a
> los scripts de la unidad. La de SQL Server se completa al terminar ese motor.

## 1. Tablas (`00_schema.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Valor por defecto con la hora de Colombia | `default (current_timestamp at time zone 'America/Bogota')` | `default (utc_timestamp() - interval 5 hour)` | `default cast(systimestamp at time zone 'America/Bogota' as timestamp)` | Pendiente |
| Usuario que hace el cambio | `default current_user` | `default (session_user())`; dentro de un trigger `current_user` devuelve a quien lo definió | `default sys_context('USERENV', 'SESSION_USER')` | Pendiente |

## 2. Funciones (`02_functions.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Crear o reemplazar | `create or replace function` | `create or replace function` | `create or replace function` | Pendiente |
| Lenguaje | `sql` para una sola consulta; `plpgsql` cuando hay variables o control de flujo | El mismo lenguaje procedimental, con `begin ... end` o un solo `return` | PL/SQL; cada bloque termina con `/` | Pendiente |
| Funciones que solo leen | Se declaran `stable` | Se declaran `reads sql data` | No se declara; `deterministic` es para resultados que solo dependen de los parámetros | Pendiente |
| Funciones de tabla | `returns table (...)`; se consultan en `from`, también con `cross join lateral` | No existen: se usa un procedimiento que devuelve el resultado; no se puede consultar en `from` | Funciones `pipelined` sobre tipos de objeto y de colección; se consultan en `from` con `table(...)` | Pendiente |
| Tipo lógico | `boolean`, utilizable directamente en `if` | `boolean` es un sinónimo de `tinyint(1)`: se muestra como `1` o `0` | `boolean`; desde la versión 23 también se usa en consultas SQL | Pendiente |

## 3. Triggers (`03_triggers.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Estructura | Una función `returns trigger` y un trigger que la ejecuta | El código va dentro del trigger | El código va dentro del trigger | Pendiente |
| Varios eventos en un trigger | `after insert or update or delete` | `after insert or update or delete`, desde la versión 12.0 | `after insert or update or delete` | Pendiente |
| Saber qué evento ocurrió | Variable `tg_op` | `inserting`, `updating`, `deleting` | `inserting`, `updating`, `deleting` | Pendiente |
| Nivel | Por fila (`for each row`) o por sentencia | Solo por fila | Por fila, por sentencia o compuesto (`compound trigger`) | Pendiente |
| Valores anterior y nuevo | `old` y `new` | `old` y `new`; sus columnas son `NULL` cuando no aplican al evento | `:old` y `:new`; sus columnas son `NULL` cuando no aplican al evento | Pendiente |
| Condición en la declaración | Cláusula `when (...)`; los scripts no la usan | No existe: se usa un `if` en el cuerpo | Cláusula `when (...)`; los scripts no la usan | Pendiente |
| Rechazar la operación | `raise exception`; revierte la sentencia | `signal sqlstate '45000' set message_text`; revierte la sentencia | `raise_application_error`; revierte la sentencia | Pendiente |
| Consultar la tabla que disparó el trigger | Permitido en un trigger `after` por fila | Permitido leerla; no se puede modificar | No en un trigger por fila (error ORA-04091): se usa un trigger compuesto que valida al final de la sentencia | Pendiente |
| Bloqueo para evitar condiciones de carrera | `select ... for no key update` | `lock in share mode`; `for update` produce el error 1442 si la sentencia ya usa la tabla | `select ... for update` | Pendiente |
| Momentos disponibles | `before`, `after` e `instead of` (este, en vistas) | `before` y `after`; no hay `instead of` | `before`, `after` e `instead of` (este, en vistas) | Pendiente |

### Sobre `before`

Los scripts solo usan triggers `after`, porque el dominio no exige modificar un dato
antes de guardarlo. SQL Server no tiene triggers `before`: cuando se necesita ese
comportamiento, lo habitual es un trigger `instead of`, que hace la inserción o la
actualización con los datos ya ajustados, o un trigger `after` que corrige la fila.

### Sobre MariaDB

- **Herramienta cliente.** Los scripts definen triggers y rutinas entre `delimiter $$` y
  `delimiter ;`. Algunos IDE desactualizados no reconocen un trigger con varios eventos,
  aunque el servidor sí lo admite: en ese caso se usa la consola `mariadb` o un IDE reciente.
- **Sesiones simultáneas.** Los triggers leen con `lock in share mode`. Si dos sentencias
  directas compiten por el mismo cupo o la misma carga, una puede fallar con un error de
  interbloqueo (*deadlock*) y debe repetirse. Los procedimientos bloquean antes con
  `for update`.

### Sobre Oracle

- **Tabla mutante.** Un trigger compuesto guarda las filas afectadas (`after each row`) y
  las valida cuando la sentencia termina (`after statement`). Así se conserva un trigger de
  validación por tabla.
- **Mensaje de cupos.** Como la validación ocurre al final de la sentencia, el conteo incluye
  a todos los pescadores que esta agregó; el mensaje se refiere a la tripulación y no a un
  pescador en particular.
- **Texto vacío.** Oracle trata `''` como `NULL`.

## 4. Procedimientos (`04_stored_procedures.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Invocación | `call` | `call` | Desde un bloque PL/SQL (`begin ... end;`); en SQL*Plus también `exec` | Pendiente |
| Parámetros de salida | `out`; en `call` desde un bloque se pasa una variable | `out`; desde el cliente se reciben en variables de sesión (`@mensaje`) | `out`; se reciben en variables de un bloque PL/SQL | Pendiente |
| Subconsultas como argumento | No se admiten en `call`: se guardan antes en variables | Se admiten; los scripts usan variables, como en PostgreSQL | Se guardan antes en variables, con `select ... into` | Pendiente |
| Lanzar un error | `raise exception` | `signal sqlstate '45000'` | `raise_application_error(-20001, mensaje)` | Pendiente |
| Capturar errores | Bloque `exception when condición then` | `declare exit handler for sqlexception` | Bloque `exception when excepción then` | Pendiente |
| Mensaje y código del error | `sqlerrm` y `sqlstate` | `get diagnostics condition 1` (`message_text`, `returned_sqlstate`, `mysql_errno`) | `sqlerrm` y `sqlcode` | Pendiente |
| Alcance de la reversión | El bloque con `exception` deshace todo lo que hizo antes del error | No es automática: cada procedimiento hace `rollback` o `rollback to savepoint` | El procedimiento hace `rollback to savepoint`; no confirma la transacción | Pendiente |
| Lista de identificadores como parámetro | Texto separado por comas, convertido con `string_to_array(...)::integer[]` y recorrido con `foreach` | Texto separado por comas, validado con `regexp` y recorrido con `while` y `substring_index` | Texto separado por comas, validado con `regexp_like` y recorrido con `regexp_substr` | Pendiente |

## 5. Texto y fechas (`06_texto_y_fechas.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Enmascarar | `left` y `rpad` | `left` y `rpad`; el largo en caracteres es `char_length` | `substr` y `rpad` | Pendiente |
| Expresiones regulares | `regexp_substr` y `regexp_replace`; la bandera `'g'` reemplaza todas las apariciones | `regexp_substr` (solo la primera coincidencia) y `regexp_replace` (todas) | `regexp_substr` y `regexp_replace` (reemplaza todas las apariciones) | Pendiente |
| Texto a fecha | `to_date`, `to_timestamp` | `str_to_date` | `to_date`, `to_timestamp` | Pendiente |
| Sumar meses y hallar el fin de mes | `+ interval '1 month'` y `date_trunc` | `+ interval 1 month` y `last_day` | `add_months` y `last_day` | Pendiente |
| Diferencia entre fechas | Resta de `date` (días) y `age` (años, meses y días) | `datediff` (días) y `timestampdiff` (meses completos); no hay `age` | Resta de `date` (días) y `months_between` (meses); no hay `age` | Pendiente |
| Contar con condición | `count(*) filter (where ...)` | `sum(condición)` | `count(case when ... then 1 end)` | Pendiente |
| Calendario | CTE con `with recursive` | CTE con `with recursive` | CTE recursiva sin la palabra `recursive` | Pendiente |
| Concatenar filas | `string_agg` | `group_concat(... order by ... separator ...)` | `listagg(...) within group (order by ...)` | Pendiente |

## 6. Privilegios y limpieza (`99_drop.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Privilegios adicionales del usuario del modelo | Ninguno: es el dueño de los objetos | `create routine`, `alter routine`, `execute`, `trigger` | `create procedure`, `create trigger`, `create type` | Pendiente |
| Borrar un trigger | `drop trigger nombre on tabla` | `drop trigger nombre` | `drop trigger nombre` | Pendiente |
| Reiniciar el contador de `id` | `setval` sobre la secuencia | `alter table ... auto_increment = 1` | `alter table ... modify id ... (restart start with limit value)` | Pendiente |
