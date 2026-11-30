# KB-008: Troubleshooting SQL Server — Conexiones, Permisos y Consultas

- **Nivel:** N2 (Soporte de Aplicaciones / BD) | **Categoría:** Bases de Datos (SQL Server / T-SQL) | **Prioridad típica:** P1 / P2

## 1. Síntomas Frecuentes
- Error `A network-related or instance-specific error occurred while establishing a connection to SQL Server`.
- Error `Login failed for user '...'` (Error 18456) o `The SELECT/EXECUTE permission was denied`.
- Reportes o pantallas del sistema se quedan cargando indefinidamente (posible bloqueo / *blocking*).

## 2. Diagnóstico de Conectividad (Red y Servicio)
1. Ejecutar validación automatizada de puertos y servicios SQL:
   ```powershell
   .\WinOps-Toolkit.ps1 -Action AppSql
   ```
2. Verificar manualmente el puerto TCP de SQL Server (`1433` por defecto):
   ```powershell
   Test-NetConnection -ComputerName <ServidorSQL> -Port 1433
   ```
3. Si el puerto no responde en el servidor:
   - Confirmar que el servicio `MSSQLSERVER` (o instancia nombrada) esté en estado `Running`.
   - En **SQL Server Configuration Manager**, confirmar que el protocolo **TCP/IP** esté habilitado.
   - Validar regla entrante de Firewall para el puerto `1433` (o puerto configurado).

## 3. Diagnóstico de Permisos, Bloqueos y Salud en T-SQL (Solo Lectura Segura)
*(Ejecutar en SSMS con cuenta autorizada de soporte/auditoría)*

```sql
-- 1. Verificar sesiones activas y bloqueos (blocking)
SELECT
    r.session_id,
    r.blocking_session_id,
    r.status,
    r.wait_type,
    r.total_elapsed_time / 1000 AS elapsed_sec,
    DB_NAME(r.database_id) AS database_name,
    s.login_name,
    s.host_name
FROM sys.dm_exec_requests r
INNER JOIN sys.dm_exec_sessions s ON r.session_id = s.session_id
WHERE r.session_id > 50
ORDER BY r.total_elapsed_time DESC;

-- 2. Revisar permisos efectivos de un usuario en la base de datos actual
SELECT dp.name AS principal_name, dp.type_desc, r.name AS role_name
FROM sys.database_role_members drm
INNER JOIN sys.database_principals dp ON drm.member_principal_id = dp.principal_id
INNER JOIN sys.database_principals r  ON drm.role_principal_id = r.principal_id
ORDER BY dp.name;

-- 3. Verificar fecha del último respaldo (Backup) por base de datos
SELECT
    d.name AS database_name,
    MAX(b.backup_finish_date) AS last_full_backup
FROM sys.databases d
LEFT JOIN msdb.dbo.backupset b
    ON d.name = b.database_name AND b.type = 'D'
WHERE d.database_id > 4
GROUP BY d.name
ORDER BY last_full_backup ASC;
```

## 4. Criterios de Escalamiento a DBA / N3
- Bloqueo persistente que afecta procesos críticos y requiere evaluar `KILL <spid>` con aprobación.
- Base de datos en estado `SUSPECT`, `RECOVERY PENDING` o log de transacciones lleno (`Error 9002`).
- Cambios de esquema o consultas `UPDATE`/`DELETE` masivas en producción (nunca ejecutar sin respaldo y aprobación de cambio).
