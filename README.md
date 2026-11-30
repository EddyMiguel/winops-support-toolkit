# WinOps Support Toolkit & ITIL Knowledge Base (N1/N2)

Herramienta modular de diagnóstico en **PowerShell** + **Base de Conocimiento Operativa (estándar ITIL)** diseñada para estandarizar y acelerar la atención de incidentes de **Soporte Técnico TI (N1/N2)** y **Soporte de Aplicaciones Windows / SQL**.

---

## ¿Qué problema resuelve?

En una Mesa de Ayuda (*Help Desk / Service Desk*), gran parte del tiempo de resolución (**MTTR**) se pierde recolectando datos básicos a mano en el equipo del usuario o escalando tickets sin evidencia técnica clara. **WinOps Support Toolkit** automatiza la recolección de diagnóstico en segundos y entrega un **paquete listo para adjuntar a Jira Service Management, GLPI, ServiceNow o Freshdesk**, acompañado de 10 runbooks paso a paso para incidencias reales.

---

## Capacidades Principales

| Módulo | Script | Qué diagnostica / automatiza |
|---|---|---|
| **1. Salud Windows & Hardware** | `modules/Get-SystemHealth.ps1` | CPU, RAM, discos locales (alertas 80%/90%), uptime, reinicio pendiente, servicios críticos (`Dhcp`, `Dnscache`, `Spooler`, `W32Time`, `TermService`, etc.) y Top 5 procesos. |
| **2. Diagnóstico de Red (Modelo OSI)** | `modules/Test-NetworkDiagnostics.ps1` | Interfaces activas, IPv4/CIDR y máscara de subred, detección de falla DHCP (**APIPA `169.254.x.x`**), ping a Gateway y WAN (`1.1.1.1`), resolución **DNS** y puertos TCP (`443`, `3389`). |
| **3. Triage de Event Viewer** | `modules/Get-EventLogTriage.ps1` | Extrae y agrupa errores Críticos/Error de `System` y `Application` con sugerencias de resolución para Event IDs clave (`41`, `6008`, `1014`, `1000`, `1026`, `7000`, `7/51/55`). |
| **4. Onboarding / Offboarding AD & M365** | `modules/Invoke-UserOnboarding.ps1` | Procesa solicitudes CSV de RRHH, normaliza `SamAccountName`/`UPN` sin tildes, asigna OU y grupos RBAC por departamento y genera scripts PowerShell (`New-ADUser`, `Disable-ADAccount` con `-WhatIf`) + auditoría CSV. |
| **5. Soporte de Aplicaciones & SQL** | `modules/Test-AppSqlReadiness.ps1` | Valida sintaxis JSON de archivos de configuración externa, disponibilidad/latencia de APIs REST, puertos TCP de bases de datos (`1433` SQL Server, `5432` PostgreSQL) y servicios locales de BD/Docker. |
| **6. Paquete Completo de Ticket** | `modules/New-SupportBundle.ps1` | Ejecuta todos los diagnósticos y genera un **Reporte HTML visual**, JSON estructurado, CSV de eventos, **nota lista para copiar al ticket** y archivo `.zip` consolidado. |

---

## Inicio Rápido

### Requisitos
- Windows 10 / 11 o Windows Server
- Windows PowerShell **5.1** (incluido por defecto en Windows) o PowerShell **7+**
- No requiere privilegios de Administrador para diagnósticos estándar (detecta automáticamente si se ejecuta elevado)

### 1. Abrir la consola interactiva
```powershell
powershell -ExecutionPolicy Bypass -File .\WinOps-Toolkit.ps1
```

### 2. Ejecutar módulos directamente (modo CLI / Soporte Remoto)
```powershell
# Auditoría rápida de hardware, discos y servicios Windows
powershell -ExecutionPolicy Bypass -File .\WinOps-Toolkit.ps1 -Action Health

# Diagnóstico de red por capas OSI (IPv4, DHCP, DNS, puertos)
powershell -ExecutionPolicy Bypass -File .\WinOps-Toolkit.ps1 -Action Network

# Triage del Visor de Eventos (últimas 48 horas)
powershell -ExecutionPolicy Bypass -File .\WinOps-Toolkit.ps1 -Action Events -HoursBack 48

# Simulación segura de Onboarding/Offboarding Active Directory & M365
powershell -ExecutionPolicy Bypass -File .\WinOps-Toolkit.ps1 -Action Onboarding

# Paquete completo de evidencia para ticket ITSM (HTML + JSON + CSV + ZIP)
powershell -ExecutionPolicy Bypass -File .\WinOps-Toolkit.ps1 -Action Bundle -TicketId INC-2026-0142 -OpenReport
```

### 3. Ejecutar pruebas de verificación
```powershell
powershell -ExecutionPolicy Bypass -File .\tests\Verify-Toolkit.ps1
```

---

## Estructura del Repositorio

```text
winops-support-toolkit/
├── WinOps-Toolkit.ps1                     # Punto de entrada interactivo y CLI
├── modules/
│   ├── WinOps.Common.psm1                 # Utilidades compartidas y generador de reportes HTML
│   ├── Get-SystemHealth.ps1               # Salud de SO, hardware, discos y servicios
│   ├── Test-NetworkDiagnostics.ps1        # Diagnóstico de red por capas del Modelo OSI
│   ├── Get-EventLogTriage.ps1             # Triage y agrupación del Visor de Eventos
│   ├── Invoke-UserOnboarding.ps1          # Automatización segura AD & Microsoft 365
│   ├── Test-AppSqlReadiness.ps1           # Verificación de APIs, SQL y configuración externa
│   └── New-SupportBundle.ps1              # Orquestador de evidencia HTML/JSON/CSV/ZIP
├── knowledge-base/                        # 10 Runbooks ITIL N1/N2 (KB-001 a KB-010)
├── docs/
│   ├── matriz-escalamiento-sla.md         # Matriz de prioridades P1–P4, SLAs y escalamiento
│   └── casos-practicos-resueltos.md       # 5 casos de laboratorio resueltos de extremo a extremo
├── templates/
│   ├── onboarding-users.csv               # Plantilla CSV de altas y bajas de personal
│   ├── app-endpoints.json                 # Configuración de endpoints HTTP y puertos SQL
│   ├── ticket-rca-template.md             # Plantilla de Análisis de Causa Raíz (RCA)
│   └── user-onboarding-checklist.md       # Checklist operativo de Onboarding/Offboarding
└── tests/
    └── Verify-Toolkit.ps1                 # Pruebas automatizadas de sintaxis y ejecución
```

---

## Base de Conocimiento ITIL Incluida

Consulta el [Índice completo de la Knowledge Base](./knowledge-base/README.md):
- **KB-001:** Sin conexión a red, fallas DNS y DHCP (APIPA)
- **KB-002:** Lentitud en Windows, alto consumo CPU/RAM y disco lleno
- **KB-003:** Bloqueo de cuenta y restablecimiento seguro en Active Directory
- **KB-004:** Incidencias frecuentes en Microsoft 365 (Outlook, Teams, OneDrive)
- **KB-005:** Fallas de acceso remoto (RDP, VPN, AnyDesk y TeamViewer)
- **KB-006:** Impresoras, cola de impresión (Print Spooler) y periféricos
- **KB-007:** Triage de fallas de aplicaciones con Event Viewer y logs
- **KB-008:** Troubleshooting SQL Server (conexiones, permisos, bloqueos y backups)
- **KB-009:** Mantenimiento preventivo y correctivo de estaciones Windows
- **KB-010:** Verificación de respaldos (regla 3-2-1), integridad de datos y recuperación

---

## Autor

**Eddy Martínez** — Tecnólogo en Desarrollo de Software (ITLA) | Soporte Técnico TI & Aplicaciones  
- LinkedIn: [linkedin.com/in/eddy-martinez0004](https://www.linkedin.com/in/eddy-martinez0004)
- GitHub: [github.com/EddyMiguel](https://github.com/EddyMiguel)
