# db-101: Fundamentos de Bases de Datos Relacionales
## Unidad 2: Fundamentos de SQL y operaciones básicas

### Descripción

Partiendo del modelo relacional construido en la unidad anterior, profundizas en el
lenguaje SQL como herramienta fundamental para interactuar con bases de datos
relacionales. A través del estudio de la sintaxis básica, las operaciones de
manipulación de datos y las funciones de agrupamiento, desarrollas la capacidad de
formular consultas precisas y transformar datos en información útil. La unidad
consolida las habilidades de diseño iniciadas en la Unidad 1 mediante la extensión
del modelo con nuevas entidades. También incorpora los índices como primera herramienta de
optimización de consultas.


### Competencia

Implementa operaciones SQL sobre modelos relacionales, aplicando criterios de
precisión, integridad y eficiencia en la manipulación y consulta de datos.


### Propósitos de aprendizaje

- P2.1. Extender el modelo relacional existente incorporando nuevas entidades y
  relaciones que soporten operaciones de consulta y agrupamiento sobre el dominio
  de problema.
- P2.2. Aplicar criterios de nomenclatura, restricciones y decisiones de diseño con
  mayor autonomía respecto a la unidad anterior.
- P2.3. Implementar en SQL la extensión del modelo diseñado, incorporando índices de soporte para las consultas frecuentes y operaciones de
  inserción, actualización y eliminación de datos.
- P2.4. Formular consultas con filtrado, ordenamiento y funciones de agrupamiento que respondan a preguntas de negocio del dominio trabajado.


### Criterios de evaluación

| Componente | Criterio |
|---|---|
| Diagrama relacional | Extiende coherentemente el modelo de la Actividad 1. Las nuevas entidades están correctamente normalizadas. Se evidencia progreso en la calidad de las decisiones de diseño respecto a la entrega anterior. |
| Script SQL | Implementa correctamente la extensión del modelo. Crea índices sobre las columnas usadas con frecuencia para relacionar o filtrar datos. Incluye operaciones `INSERT`, `UPDATE` y `DELETE` con manejo básico de transacciones. Las consultas hacen uso de `GROUP BY`, `HAVING` y funciones agregadas. Se evidencia uso apropiado de tipos `varchar` y `timestamp` en consultas y funciones de fecha-hora. |


### Contenidos de la unidad

1. Introducción a SQL y tipos de datos — sintaxis fundamental, énfasis en `varchar`
   para texto y `timestamp` para registro de eventos y fechas.
2. Consultas básicas y filtrado — `SELECT`, `WHERE`, `ORDER BY` y `LIMIT` aplicados
   al dominio de la cohorte. Introducción a `JOIN` para consultar varias tablas.
3. Manipulación de datos — `INSERT`, `UPDATE` y `DELETE` con introducción a
   transacciones básicas.
4. Funciones y agrupamiento — funciones agregadas (`SUM`, `AVG`, `COUNT`, `MAX`,
   `MIN`), `GROUP BY` y `HAVING`, y funciones de cadena y fecha-hora.
5. Introducción a la optimización — índices: propósito, creación con `CREATE INDEX`
   y criterios para elegir las columnas.


### Recursos de esta carpeta - unidad 2

| Recurso | Descripción |
|---------|-------------|
| [README.md](README.md) | Este archivo |
| [DESCRIPCION_MODELO.md](DESCRIPCION_MODELO.md) | Descripción del dominio y modelo lógico |
| [DIFERENCIAS_MOTORES.md](DIFERENCIAS_MOTORES.md) | Diferencias entre los motores en esta unidad |

Antes de comenzar se deben ejecutar los scripts `00_schema.sql` y `01_seed.sql` de
la unidad 1. Cada motor tiene su carpeta con los scripts, que se ejecutan en este orden:

| Script | Propósito |
|---|---|
| `00_schema.sql` | Tablas nuevas, restricciones e índices |
| `01_seed.sql` | Datos semilla y consultas de verificación |
| `02_validaciones.sql` | Pruebas de restricciones y reglas del dominio |
| `03_consultas.sql` | Consultas básicas, transacciones y agrupamiento |
| `99_drop.sql` | Borrado de las tablas de la unidad |

| Motor | Scripts | Diagramas |
|---|---|---|
| PostgreSQL | [postgresql/scripts/](postgresql/scripts/) | [postgresql/diagramas/](postgresql/diagramas/) |
| SQL Server | [sqlserver/scripts/](sqlserver/scripts/) | [sqlserver/diagramas/](sqlserver/diagramas/) |
| Oracle | [oracle/scripts/](oracle/scripts/) | [oracle/diagramas/](oracle/diagramas/) |
| MariaDB | [mariadb/scripts/](mariadb/scripts/) | [mariadb/diagramas/](mariadb/diagramas/) |


### Glosario rápido

| Término | Significado |
|---|---|
| DDL (Data Definition Language) | Subconjunto de SQL para definir y modificar la estructura de la base de datos: `CREATE`, `ALTER`, `DROP`. |
| DML (Data Manipulation Language) | Subconjunto de SQL para manipular el contenido de las tablas: `INSERT`, `UPDATE`, `DELETE`. |
| Función agregada | Función que opera sobre un conjunto de filas y retorna un único valor resumen: `SUM`, `AVG`, `COUNT`, `MAX`, `MIN`. |
| Índice | Estructura auxiliar que permite localizar filas sin recorrer toda la tabla. Acelera las consultas, pero ocupa espacio y añade trabajo en cada inserción, actualización o eliminación. |
| JOIN | Operación que combina filas de dos o más tablas según una condición, normalmente la relación entre clave foránea y clave primaria. |
| INNER JOIN | Tipo de `JOIN` que solo devuelve las filas con correspondencia en ambas tablas. Es el que se usa al escribir `JOIN`. |
| Timestamp sin zona horaria | Fecha y hora que se almacenan tal como se escriben, sin conversiones. En este modelo representan la hora local de Colombia (UTC-5). |
| Cláusula GROUP BY | Agrupa las filas de un resultado según los valores de uno o más atributos, permitiendo aplicar funciones agregadas por grupo. |
| Cláusula HAVING | Filtra grupos resultantes de GROUP BY, equivalente a WHERE pero aplicado después de la agregación |
| Transacción básica | Unidad lógica de trabajo compuesta por una o más operaciones SQL que se ejecutan de forma conjunta o no tienen efecto. |