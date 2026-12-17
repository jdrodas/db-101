# db-101: Fundamentos de Bases de Datos Relacionales
## Unidad 2: diferencias entre motores

Este documento reúne las diferencias que aparecen en los scripts de esta unidad.
El modelo se describe en [DESCRIPCION_MODELO.md](DESCRIPCION_MODELO.md).
Se completa a medida que se implementa y prueba cada motor.

## PostgreSQL

| Aspecto | Implementación |
|---|---|
| Valor de fecha y hora | Texto: `'2026-03-28 07:15:00'` |
| Concatenar texto | `\|\|` |
| Longitud de un texto | `length()` |
| Extraer parte de un texto | `substring(texto from inicio for largo)` y `position()` |
| Búsqueda sin distinguir mayúsculas | `ilike` |
| Índices en claves foráneas | No se crean automáticamente; se usa `create index` |
| Fecha y hora sin zona horaria | `timestamp` (`timestamp without time zone`); con zona es `timestamptz` |
| Hora actual de Colombia | `now() at time zone 'America/Bogota'` |
| Limitar filas | `limit` |
| Agrupar por mes | `date_trunc('month', fecha)` |
| Extraer la hora | `extract(hour from fecha)` |
| Nombre del mes | `to_char(fecha, 'FMmonth yyyy')` |
| Transacción | `begin`, `commit`, `rollback` |
| Error dentro de una transacción | La transacción queda abortada hasta ejecutar `rollback` |

## SQL Server, Oracle y MariaDB

Pendientes de implementación.
