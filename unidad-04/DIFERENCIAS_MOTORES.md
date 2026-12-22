# db-101: Fundamentos de Bases de Datos Relacionales
## Unidad 4: diferencias entre motores

Este documento reúne las diferencias que aparecen en los scripts de esta unidad.
El modelo se describe en [DESCRIPCION_MODELO.md](DESCRIPCION_MODELO.md).

> **Estado del documento.** La columna de PostgreSQL corresponde a los scripts de la
> unidad. Las demás se completan cuando se termine cada motor.

## 1. Tablas (`00_schema.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Valor por defecto con la hora de Colombia | `default (current_timestamp at time zone 'America/Bogota')` | Pendiente | Pendiente | Pendiente |
| Usuario que hace el cambio | `default current_user` | Pendiente | Pendiente | Pendiente |

## 2. Funciones (`02_functions.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Crear o reemplazar | `create or replace function` | Pendiente | Pendiente | Pendiente |
| Lenguaje | `sql` para una sola consulta; `plpgsql` cuando hay variables o control de flujo | Pendiente | Pendiente | Pendiente |
| Funciones que solo leen | Se declaran `stable` | Pendiente | Pendiente | Pendiente |
| Funciones de tabla | `returns table (...)`; se consultan en `from`, también con `cross join lateral` | Pendiente | Pendiente | Pendiente |
| Tipo lógico | `boolean`, utilizable directamente en `if` | Pendiente | Pendiente | Pendiente |

## 3. Triggers (`03_triggers.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Estructura | Una función `returns trigger` y un trigger que la ejecuta | Pendiente | Pendiente | Pendiente |
| Varios eventos en un trigger | `after insert or update or delete` | Pendiente | Pendiente | Pendiente |
| Saber qué evento ocurrió | Variable `tg_op` | Pendiente | Pendiente | Pendiente |
| Nivel | Por fila (`for each row`) o por sentencia | Pendiente | Pendiente | Pendiente |
| Valores anterior y nuevo | `old` y `new` | Pendiente | Pendiente | Pendiente |
| Condición en la declaración | Cláusula `when (...)`; los scripts no la usan | Pendiente | Pendiente | Pendiente |
| Rechazar la operación | `raise exception`; revierte la sentencia | Pendiente | Pendiente | Pendiente |
| Consultar la tabla que disparó el trigger | Permitido en un trigger `after` por fila | Pendiente | Pendiente | Pendiente |
| Bloqueo para evitar condiciones de carrera | `select ... for no key update` | Pendiente | Pendiente | Pendiente |
| Momentos disponibles | `before`, `after` e `instead of` (este, en vistas) | Pendiente | Pendiente | Pendiente |

### Sobre `before`

Los scripts solo usan triggers `after`, porque el dominio no exige modificar un dato
antes de guardarlo. SQL Server no tiene triggers `before`: cuando se necesita ese
comportamiento, lo habitual es un trigger `instead of`, que hace la inserción o la
actualización con los datos ya ajustados, o un trigger `after` que corrige la fila.

## 4. Procedimientos (`04_stored_procedures.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Invocación | `call` | Pendiente | Pendiente | Pendiente |
| Parámetros de salida | `out`; en `call` desde un bloque se pasa una variable | Pendiente | Pendiente | Pendiente |
| Subconsultas como argumento | No se admiten en `call`: se guardan antes en variables | Pendiente | Pendiente | Pendiente |
| Lanzar un error | `raise exception` | Pendiente | Pendiente | Pendiente |
| Capturar errores | Bloque `exception when condición then` | Pendiente | Pendiente | Pendiente |
| Mensaje y código del error | `sqlerrm` y `sqlstate` | Pendiente | Pendiente | Pendiente |
| Alcance de la reversión | El bloque con `exception` deshace todo lo que hizo antes del error | Pendiente | Pendiente | Pendiente |
| Lista de identificadores como parámetro | Texto separado por comas, convertido con `string_to_array(...)::integer[]` y recorrido con `foreach` | Pendiente | Pendiente | Pendiente |

## 5. Texto y fechas (`06_texto_y_fechas.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Enmascarar | `left` y `rpad` | Pendiente | Pendiente | Pendiente |
| Expresiones regulares | `regexp_substr` y `regexp_replace`; la bandera `'g'` reemplaza todas las apariciones | Pendiente | Pendiente | Pendiente |
| Texto a fecha | `to_date`, `to_timestamp` | Pendiente | Pendiente | Pendiente |
| Sumar meses y hallar el fin de mes | `+ interval '1 month'` y `date_trunc` | Pendiente | Pendiente | Pendiente |
| Diferencia entre fechas | Resta de `date` (días) y `age` (años, meses y días) | Pendiente | Pendiente | Pendiente |
| Contar con condición | `count(*) filter (where ...)` | Pendiente | Pendiente | Pendiente |
| Calendario | CTE con `with recursive` | Pendiente | Pendiente | Pendiente |
| Concatenar filas | `string_agg` | Pendiente | Pendiente | Pendiente |

## 6. Privilegios y limpieza (`99_drop.sql`)

| Aspecto | PostgreSQL 19 | MariaDB 13.1 | Oracle 26ai | SQL Server 2025 |
|---|---|---|---|---|
| Privilegios adicionales del usuario del modelo | Ninguno: es el dueño de los objetos | Pendiente | Pendiente | Pendiente |
| Borrar un trigger | `drop trigger nombre on tabla` | Pendiente | Pendiente | Pendiente |
| Reiniciar el contador de `id` | `setval` sobre la secuencia | Pendiente | Pendiente | Pendiente |
