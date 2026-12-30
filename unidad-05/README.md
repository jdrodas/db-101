# db-101: Fundamentos de Bases de Datos Relacionales
## Unidad 5: Transacciones, concurrencia y pruebas

### Descripción

En esta unidad de cierre integras lo aprendido en el curso para que la base de datos
sea confiable cuando varias personas la usan a la vez y cuando algo falla. Con las
cuotas de captura verás que no basta con escribir una regla: hay que garantizar que
se cumpla aunque dos transacciones compitan por el mismo saldo, y demostrarlo con
pruebas que cualquiera pueda repetir.


### Competencia

Diseña e implementa bases de datos relacionales confiables mediante el uso de
transacciones, control de concurrencia y pruebas unitarias que garantizan su
integridad en entornos de producción.


### Propósitos de aprendizaje

- P5.1. Diseñar un modelo relacional orientado a escenarios donde la integridad
  transaccional y el acceso concurrente son requisitos críticos del dominio de
  problema.
- P5.2. Demostrar dominio pleno de las decisiones de diseño: nomenclatura,
  normalización, restricciones y relaciones aplicadas con criterio experto.
- P5.3. Implementar transacciones que garanticen las propiedades ACID ante
  escenarios de éxito y fallo en el dominio trabajado.
- P5.4. Diseñar y ejecutar casos de prueba unitaria que validen el comportamiento de
  las operaciones de la base de datos bajo condiciones normales y de concurrencia.


### Criterios de evaluación

| Componente | Criterio |
|---|---|
| Diagrama relacional | Modela con precisión un escenario transaccional del dominio de la cohorte. Las entidades y relaciones identificadas justifican el uso de transacciones y control de concurrencia. El diseño refleja el nivel de madurez y autonomía esperado al cierre del curso. |
| Script SQL | Implementa transacciones con `BEGIN`, `COMMIT` y `ROLLBACK` (o sus equivalentes en el motor) para escenarios de éxito y fallo. Gestiona situaciones de error mediante reversión controlada. Analiza implicaciones de los niveles de aislamiento. Incluye casos de prueba unitaria que validan el comportamiento esperado bajo condiciones normales y de concurrencia. |


### Contenidos de la unidad

1. Fundamentos de transacciones: propiedades ACID; inicio, confirmación y reversión;
   puntos de salvaguarda (`SAVEPOINT`) y manejo de errores.
2. Concurrencia y control de acceso: lecturas sucias, lecturas no repetibles,
   lecturas fantasma y actualizaciones perdidas; niveles de aislamiento; bloqueos;
   identificación y resolución de deadlocks.
3. Pruebas unitarias para bases de datos: diseño de casos con bloques nativos del
   motor y uso de un framework de pruebas.


### Antes de comenzar

Se deben ejecutar los scripts de las unidades 1 a 4, incluida la lógica almacenada de
la unidad 4: esta unidad la extiende.


### Orden de los scripts

Cada motor tiene su carpeta con los scripts:

| Script | Propósito | Cómo se ejecuta |
|---|---|---|
| `00_schema.sql` | Tabla `cuotas_especies` | Completo |
| `01_seed.sql` | Faenas y capturas de prueba | Completo, una sola vez |
| `02_functions.sql` | Reglas reutilizables de las cuotas | Completo |
| `03_triggers.sql` | Cumplimiento de las cuotas | Completo |
| `04_stored_procedures.sql` | Registro de cuotas y capturas | Completo |
| `05_transactions.sql` | Éxito, fallo y reversión | Por bloques |
| `06_isolation.sql` | Aislamiento, bloqueos y deadlocks | Paso a paso, en dos sesiones |
| `07_unit_tests.sql` | Pruebas con bloques nativos | Completo |
| `08_framework_tests` | Pruebas con un framework (opcional) | Según el framework; requiere instalación |
| `99_drop.sql` | Retorno al estado de la unidad 4 | Completo |

Las cuotas de prueba se registran después de crear los triggers, porque el saldo
inicial lo calcula la base de datos.


### Frameworks de pruebas

| Motor | Framework |
|---|---|
| PostgreSQL | pgTAP |
| MariaDB | mariadb-test |
| Oracle | utPLSQL |
| SQL Server | tSQLt |

Los bloques nativos funcionan con los usuarios y privilegios del curso. Los
frameworks pueden requerir paquetes, usuarios o privilegios adicionales. Como
`mariadb-test` usa sus propios archivos, en MariaDB `08_framework_tests` no es un
script SQL.


### Recursos de esta carpeta - unidad 5

| Recurso | Descripción |
|---------|-------------|
| [README.md](README.md) | Este archivo |
| [DESCRIPCION_MODELO.md](DESCRIPCION_MODELO.md) | Descripción del dominio, reglas, transacciones y pruebas |
| [DIFERENCIAS_MOTORES.md](DIFERENCIAS_MOTORES.md) | Diferencias entre los motores en esta unidad |

| Motor | Scripts | Diagramas |
|---|---|---|
| PostgreSQL | [postgresql/scripts/](postgresql/scripts/) | [postgresql/diagramas/](postgresql/diagramas/) |
| SQL Server | [sqlserver/scripts/](sqlserver/scripts/) | [sqlserver/diagramas/](sqlserver/diagramas/) |
| Oracle | [oracle/scripts/](oracle/scripts/) | [oracle/diagramas/](oracle/diagramas/) |
| MariaDB | [mariadb/scripts/](mariadb/scripts/) | [mariadb/diagramas/](mariadb/diagramas/) |


### Glosario rápido

| Término | Significado |
|---|---|
| Transacción | Conjunto de operaciones que se confirman o se revierten como una sola. |
| ACID | Atomicidad, consistencia, aislamiento y durabilidad. |
| Nivel de aislamiento | Configuración que determina cuánto ve una transacción de lo que hacen las demás. |
| Bloqueo | Reserva de un dato que obliga a otras transacciones a esperar para modificarlo. |
| Deadlock | Dos o más transacciones que se esperan entre sí; el motor cancela una. |
| Actualización perdida | Un cambio que se sobrescribe porque otra transacción calculó con un valor anterior. |
| Prueba unitaria | Caso que verifica una operación de forma aislada y repetible. |
