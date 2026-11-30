# KB-007: Triage de Fallas de Aplicaciones con Event Viewer y Logs

- **Nivel:** N2 (Soporte de Aplicaciones) | **Categoría:** Troubleshooting de Software & Observabilidad | **Prioridad típica:** P2

## 1. Síntomas Frecuentes
- Una aplicación de escritorio (ej. WPF / .NET / ERP) se cierra inesperadamente al iniciar o ejecutar un módulo.
- La app arroja *"Error interno del servidor (500)"*, *"No autorizado (401)"* o falla tras una actualización.

## 2. Metodología de Triage Estructurado
1. **Recolectar contexto exacto antes de tocar nada:**
   - ¿Ocurre a un solo usuario o a toda el área?
   - ¿Cuándo fue la última vez que funcionó? ¿Hubo una actualización de Windows, cambio de red o nueva versión?
   - Capturar hora exacta y captura de pantalla del error.
2. **Extraer errores agrupados del Visor de Eventos:**
   ```powershell
   .\WinOps-Toolkit.ps1 -Action Events -HoursBack 24
   ```
   - Buscar **Event ID 1000** (*Application Error*) y **Event ID 1026** (*.NET Runtime*): ahí suele aparecer el *Stack Trace* exacto (archivo faltante, cadena de conexión inválida, permiso denegado, timeout).
3. **Revisar logs propios de la aplicación y archivos de configuración externa:**
   - Validar que `appsettings.json` / `config.json` / `.config` no tenga errores de sintaxis ni rutas apuntando a un servidor incorrecto (`.\WinOps-Toolkit.ps1 -Action AppSql`).
4. **Probar APIs y permisos con Postman / PowerShell:**
   - **HTTP 401 / 403:** token JWT expirado, rol/permiso faltante o reloj del equipo desincronizado.
   - **HTTP 404:** URL/endpoint desactualizado tras despliegue.
   - **HTTP 500 / 503:** excepción en backend, servicio caído o base de datos inaccesible → revisar logs del servidor/contenedor (`docker logs <contenedor> --tail 100`).

## 3. Regla de Oro para Escalamiento a Desarrollo (N3)
Nunca escalar un ticket diciendo solo *"la app no funciona"*. Adjuntar siempre:
1. Paquete generado con `.\WinOps-Toolkit.ps1 -Action Bundle -TicketId <ID>`.
2. Pasos exactos para reproducir el error.
3. Hora exacta, usuario afectado, versión instalada y extracto del log/Event ID.
