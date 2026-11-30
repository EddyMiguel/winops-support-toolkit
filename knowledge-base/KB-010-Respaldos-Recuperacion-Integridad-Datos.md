# KB-010: Verificación de Respaldos, Integridad de Datos y Recuperación

- **Nivel:** N2 | **Categoría:** Continuidad Operativa, Backups y Seguridad | **Prioridad típica:** P1 (si falla recuperación) / P3 (verificación rutinaria)

## 1. Principio Base: Regla 3-2-1
Todo dato crítico del negocio o estación clave debe seguir la estrategia **3-2-1**:
- **3** copias de los datos (producción + 2 respaldos).
- **2** tipos de medios distintos (ej. servidor local/NAS + nube Azure/OneDrive/S3).
- **1** copia fuera de sitio (*off-site*) e idealmente inmutable para protección ante ransomware.

> **Regla crítica de soporte:** un respaldo que nunca se ha probado restaurar **no es un respaldo garantizado**.

## 2. Checklist Diario/Semanal de Verificación de Respaldos
1. **Confirmar ejecución reciente (RPO):** verificar que el último respaldo exitoso esté dentro de la ventana esperada (ej. < 24 horas).
2. **Validar tamaño e integridad:** descartar archivos `.bak` / `.zip` de `0 KB` o truncados; verificar hash SHA-256 si aplica:
   ```powershell
   Get-FileHash -Path 'C:\Backups\db_produccion_20261129.bak' -Algorithm SHA256
   ```
3. **Verificar espacio en destino:** asegurar que el volumen de respaldos tenga espacio suficiente para la política de retención.
4. **En SQL Server:** validar integridad lógica de un respaldo antes de confiar en él (en entorno de pruebas):
   ```sql
   RESTORE VERIFYONLY FROM DISK = 'C:\Backups\AppDB_Full.bak';
   ```

## 3. Procedimiento de Recuperación ante Incidente (Usuario / Estación / App)
1. **No sobrescribir** el archivo o base de datos afectada antes de tomar una copia de respaldo del estado actual (permite análisis forense / RCA).
2. Identificar el punto de recuperación válido (última versión íntegra previa al incidente o historial de versiones en OneDrive/SharePoint).
3. Restaurar preferiblemente en una ubicación temporal o base de datos de prueba primero y validar integridad de datos junto al usuario/dueño del proceso.
4. Documentar el evento completo usando la plantilla [Informe RCA](../templates/ticket-rca-template.md) y registrar tiempos reales de recuperación (**RTO**).
