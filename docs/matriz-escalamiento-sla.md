# Matriz de Prioridades, SLAs y Escalamiento TI (Estándar ITIL)

Guía de clasificación de incidentes y solicitudes para garantizar cumplimiento de Acuerdos de Nivel de Servicio (**SLA**) y escalamientos limpios entre **N1 (Help Desk)**, **N2 (Soporte Especializado / Aplicaciones)** y **N3 (Infraestructura / DBA / Desarrollo)**.

## 1. Matriz de Prioridad y SLAs Objetivo

| Prioridad | Impacto / Urgencia | Ejemplos Típicos | Tiempo de Primera Respuesta | Tiempo Objetivo de Resolución |
|---|---|---|---|---|
| **P1 — Crítica** | Caída total de servicio crítico / toda la empresa o área clave detenida | Caída de ERP/SQL Server, red corporativa caída, ransomware, falla masiva VPN | ≤ 15 min | ≤ 2 horas |
| **P2 — Alta** | Servicio degradado para un departamento o usuario clave bloqueado sin alternativa | Usuario bloqueado sin acceso a sistema principal, falla de aplicación WPF/API, bloqueo AD recurrente | ≤ 30 min | ≤ 4 horas |
| **P3 — Media** | Incidente individual con alternativa temporal o afectación parcial | Lentitud en Windows, Outlook desconectado (Web funciona), impresora local atascada, OneDrive | ≤ 2 horas | ≤ 1 día hábil (8 h) |
| **P4 — Baja** | Solicitud estándar, consulta o mantenimiento programado | Onboarding programado, instalación de software aprobado, mantenimiento preventivo | ≤ 4 horas | ≤ 2–3 días hábiles |

---

## 2. Responsabilidades por Nivel de Soporte

### Nivel 1 (N1 — Mesa de Ayuda / Help Desk)
- Registro, clasificación y priorización del ticket.
- Diagnóstico inicial en Windows, red local (IPv4, DHCP, DNS), Microsoft 365, impresoras y desbloqueos AD.
- Resolución en primer contacto (*First Contact Resolution — FCR*) apoyado en los artículos `KB-001` a `KB-010`.
- Comunicación clara con el usuario final y cierre confirmado.

### Nivel 2 (N2 — Soporte de Aplicaciones / Técnico Especializado)
- Diagnóstico profundo de aplicaciones internas (`.NET` / WPF / Web), lectura avanzada de logs (**Event Viewer** y logs de app).
- Validación de APIs REST (Postman), archivos de configuración externa, despliegues multi-equipo Windows y consultas de diagnóstico en **SQL Server**.
- Resolución de bloqueos recurrentes AD/GPO, incidencias complejas de red/VPN y redacción de informes **RCA**.

### Nivel 3 (N3 — Infraestructura Senior / DBA / Desarrollo)
- Cambios de código fuente (bugs confirmados con pasos de reproducción), ajustes de esquema/índices en producción, fallas de hardware en servidores, firewall perimetral o enlaces ISP.

---

## 3. Regla de Escalamiento Limpio (Sin Ping-Pong de Tickets)
Antes de escalar un ticket de **N1 → N2** o **N2 → N3**, el técnico debe adjuntar obligatoriamente:
1. Paquete generado con `.\WinOps-Toolkit.ps1 -Action Bundle -TicketId <ID>`.
2. Usuario afectado, hostname, hora exacta del fallo y si el problema es individual o masivo.
3. Acciones ya probadas (para evitar repetir pasos) y evidencia del error (Event ID, código HTTP o mensaje SQL).
