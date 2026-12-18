# db-101: Fundamentos de Bases de Datos Relacionales
## Unidad 3: SQL avanzado

### Descripción

En esta unidad amplías tu dominio del lenguaje SQL hacia técnicas de consulta
avanzada, trabajando con relaciones entre múltiples tablas, subconsultas,
expresiones de tabla comunes y funciones de ventana. El modelo relacional acumulado
durante las unidades anteriores se convierte en el escenario ideal para formular
consultas de mayor complejidad que responden a preguntas de negocio más elaboradas.
La unidad continúa fortaleciendo las habilidades de diseño al incorporar al modelo
relaciones que soporten estos patrones de consulta avanzada.


### Competencia

Diseña e implementa consultas SQL avanzadas que explotan las relaciones entre
entidades del modelo para responder preguntas de negocio complejas.


### Propósitos de aprendizaje

- P3.1. Enriquecer el modelo relacional incorporando relaciones entre entidades que
  habiliten consultas con múltiples JOINs y análisis agregado avanzado.
- P3.2. Demostrar consolidación en las decisiones de diseño: nomenclatura,
  normalización y restricciones aplicadas con autonomía y criterio.
- P3.3. Implementar consultas con JOINs entre múltiples tablas que recuperen
  información integrada del dominio de problema.
- P3.4. Utilizar subconsultas, CTEs y funciones de ventana para resolver preguntas
  de análisis que no son posibles con consultas simples.


### Criterios de evaluación

| Componente | Criterio |
|---|---|
| Diagrama relacional | Incorpora relaciones que justifican el uso de JOINs y subconsultas. Es coherente con las entregas anteriores y evidencia madurez creciente en las decisiones de diseño. Las nuevas entidades y relaciones están correctamente normalizadas. |
| Script SQL | Incluye al menos un ejemplo de cada tipo de JOIN trabajado. Implementa subconsultas correlacionadas y al menos una CTE. Las funciones de ventana se aplican para cálculos de ranking o acumulados sobre el dominio. Las consultas responden a preguntas de negocio claramente enunciadas. |


### Contenidos de la unidad

1. JOINs y relaciones entre tablas — tipos `INNER`, `LEFT`, `RIGHT`, `FULL` y
   `CROSS JOIN`, con técnicas para escribir JOINs eficientes.
2. Subconsultas y expresiones de tabla comunes (CTE) — subconsultas en contextos
   `SELECT`, `WHERE` y `FROM`; subconsultas correlacionadas; CTEs simples y
   recursivas.
3. Funciones de ventana y análisis avanzado — ranking, numeración de filas,
   cálculos móviles y acumulativos; manejo avanzado de `varchar` y `timestamp`
   en análisis temporal y textual.


### Recursos de esta carpeta - unidad 3

| Recurso | Descripción |
|---------|-------------|
| [README.md](README.md) | Este archivo |
| [DESCRIPCION_MODELO.md](DESCRIPCION_MODELO.md) | Descripción del dominio y modelo lógico |
| [DIFERENCIAS_MOTORES.md](DIFERENCIAS_MOTORES.md) | Diferencias entre los motores en esta unidad |

Antes de comenzar se deben ejecutar los scripts `00_schema.sql` y `01_seed.sql` de
las unidades 1 y 2. Cada motor tiene su carpeta con los scripts, que se ejecutan en
este orden:

| Script | Propósito |
|---|---|
| `00_schema.sql` | Tablas nuevas, refactorización de `capturas`, restricciones e índices |
| `01_seed.sql` | Datos semilla nuevos y consultas de verificación |
| `02_validaciones.sql` | Pruebas de restricciones y reglas del dominio |
| `03_joins.sql` | `INNER`, `LEFT`, `RIGHT`, `FULL` y `CROSS JOIN`, y JOINs encadenados |
| `04_subqueries.sql` | Subconsultas simples y correlacionadas |
| `05_ctes.sql` | CTEs simples, encadenadas y recursivas |
| `06_window_functions.sql` | Funciones de ventana: ranking, acumulados y valores de filas vecinas |
| `07_views.sql` | Vistas que encapsulan consultas de referencia |
| `08_texto_y_fechas.sql` | Análisis de texto (`varchar`) y de fecha y hora (`timestamp`) |
| `99_drop.sql` | Retorno de `capturas` al estado de la unidad 2 y borrado de las tablas de la unidad |

| Motor | Scripts | Diagramas |
|---|---|---|
| PostgreSQL | [postgresql/scripts/](postgresql/scripts/) | [postgresql/diagramas/](postgresql/diagramas/) |
| SQL Server | [sqlserver/scripts/](sqlserver/scripts/) | [sqlserver/diagramas/](sqlserver/diagramas/) |
| Oracle | [oracle/scripts/](oracle/scripts/) | [oracle/diagramas/](oracle/diagramas/) |
| MariaDB | [mariadb/scripts/](mariadb/scripts/) | [mariadb/diagramas/](mariadb/diagramas/) |


### Glosario rápido

| Término | Significado |
|---|---|
| `JOIN` | Operación que combina filas de dos o más tablas según una condición, normalmente la relación entre una clave foránea y una clave primaria. |
| `INNER JOIN` | Devuelve solo las filas que tienen correspondencia en ambas tablas. |
| `LEFT JOIN` | Devuelve todas las filas de la tabla izquierda y, cuando no hay correspondencia en la derecha, rellena con `NULL`. |
| `RIGHT JOIN` | Equivale a un `LEFT JOIN` con las tablas invertidas: conserva todas las filas de la tabla derecha. |
| `FULL JOIN` | Devuelve todas las filas de ambas tablas, con `NULL` donde no hay correspondencia en el otro lado. |
| `CROSS JOIN` | Producto cartesiano: combina cada fila de una tabla con cada fila de la otra. |
| `NULL` | Marca de ausencia de valor. No es cero ni texto vacío y se compara con `IS NULL`, no con `=`. |
| Subconsulta | Consulta anidada dentro de otra consulta, usada en `SELECT`, `WHERE` o `FROM`. |
| Subconsulta correlacionada | Subconsulta que referencia columnas de la consulta exterior y se evalúa una vez por cada fila de esta. |
| Tabla derivada | Subconsulta escrita en la cláusula `FROM`, a la que se le asigna un alias y se trata como una tabla. |
| CTE (Common Table Expression) | Resultado intermedio con nombre, definido con `WITH`, que existe solo durante la ejecución de la consulta que lo contiene. |
| CTE recursiva | CTE que se referencia a sí misma: una consulta ancla produce las filas iniciales y una consulta recursiva genera las siguientes hasta que no se produzcan filas nuevas. |
| Función de ventana | Función que calcula un valor sobre un conjunto de filas relacionadas con la fila actual, sin colapsar el resultado en una fila por grupo. |
| Partición (`PARTITION BY`) | Subconjunto de filas dentro del cual se evalúa una función de ventana; el cálculo se reinicia en cada partición. |
| Vista | Consulta guardada bajo un nombre, que se ejecuta cada vez que se referencia. No almacena datos propios. |
| Refactorización | Cambio en la estructura de un modelo que conserva los datos existentes. |
| Llave foránea compuesta | Llave foránea formada por más de una columna, que referencia una clave de las mismas columnas en otra tabla. |