# Base de Conocimiento TI (Knowledge Base — Estándar ITIL N1/N2)

Repositorio operativo de procedimientos estandarizados (**SOPs / Runbooks**) para la atención, diagnóstico, resolución y escalamiento de incidentes de Soporte Técnico TI y Soporte de Aplicaciones.

## Índice de Artículos (KB)

| Código | Artículo / Runbook | Área | Nivel | Comando WinOps Relacionado |
|---|---|---|---|---|
| **KB-001** | [Sin Conexión a Red, Fallas DNS y DHCP](./KB-001-Sin-Conexion-Red-DNS-DHCP.md) | Redes (OSI / TCP-IP) | N1 / N2 | `.\WinOps-Toolkit.ps1 -Action Network` |
| **KB-002** | [Lentitud en Windows, Alto CPU/RAM y Disco Lleno](./KB-002-Lentitud-Windows-Alto-CPU-Disco.md) | Windows / Hardware | N1 | `.\WinOps-Toolkit.ps1 -Action Health` |
| **KB-003** | [Bloqueo de Cuenta y Restablecimiento en Active Directory](./KB-003-Bloqueo-Cuenta-Active-Directory.md) | Identidad / AD | N1 / N2 | `.\WinOps-Toolkit.ps1 -Action Onboarding` |
| **KB-004** | [Incidencias Frecuentes en Microsoft 365 (Outlook, Teams, OneDrive)](./KB-004-Microsoft-365-Outlook-Teams-Fallas.md) | Microsoft 365 | N1 | `.\WinOps-Toolkit.ps1 -Action Network` |
| **KB-005** | [Fallas de Acceso Remoto (RDP, VPN, AnyDesk y TeamViewer)](./KB-005-Acceso-Remoto-RDP-VPN-AnyDesk.md) | Soporte Remoto | N1 / N2 | `.\WinOps-Toolkit.ps1 -Action Network` |
| **KB-006** | [Fallas de Impresoras, Cola de Impresión (Spooler) y Periféricos](./KB-006-Impresoras-Perifericos-Spooler.md) | Periféricos / Hardware | N1 | `.\WinOps-Toolkit.ps1 -Action Health` |
| **KB-007** | [Triage de Fallas de Aplicaciones con Event Viewer y Logs](./KB-007-Fallas-Aplicaciones-Logs-EventViewer.md) | Soporte de Aplicaciones | N2 | `.\WinOps-Toolkit.ps1 -Action Events` |
| **KB-008** | [Troubleshooting SQL Server: Conexiones, Permisos y Consultas](./KB-008-Troubleshooting-SQL-Server-Conexiones-Permisos.md) | Bases de Datos / SQL | N2 | `.\WinOps-Toolkit.ps1 -Action AppSql` |
| **KB-009** | [Mantenimiento Preventivo y Correctivo de Estaciones Windows](./KB-009-Mantenimiento-Preventivo-Correctivo-Windows.md) | Mantenimiento TI | N1 | `.\WinOps-Toolkit.ps1 -Action Health` |
| **KB-010** | [Verificación de Respaldos, Integridad de Datos y Recuperación](./KB-010-Respaldos-Recuperacion-Integridad-Datos.md) | Continuidad Operativa | N2 | `.\WinOps-Toolkit.ps1 -Action Bundle` |

## Regla de Operación para el Técnico
1. Clasifica el incidente según impacto y urgencia (ver [Matriz de Escalamiento y SLA](../docs/matriz-escalamiento-sla.md)).
2. Ejecuta el módulo correspondiente de `WinOps-Toolkit.ps1` para recopilar evidencia objetiva.
3. Si el incidente requiere escalamiento a **N2/N3**, adjunta siempre el paquete generado con `.\WinOps-Toolkit.ps1 -Action Bundle -TicketId <ID>`.
