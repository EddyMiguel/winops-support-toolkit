# Casos Prácticos de Laboratorio — Operación N1/N2 Documentada

Ejemplos de incidentes simulados de laboratorio resueltos aplicando los módulos de **WinOps Support Toolkit** y los runbooks de la Base de Conocimiento (`KB-001` a `KB-010`), estructurados bajo el estándar ITSM/ITIL.

---

## Caso 1 — `INC-LAB-001`: Usuario sin acceso web pese a tener red local activa
- **Prioridad:** P3 | **Nivel:** N1 | **Runbook:** `KB-001` | **SLA:** Cumplido (18 min)
- **Síntoma:** Colaborador del área de Ventas reporta que *"no abre ninguna página ni Outlook, pero la impresora local responde"*.
- **Diagnóstico (`WinOps-Toolkit.ps1 -Action Network`):**
  - Capa 2/3 (NIC): IPv4 válida `192.168.10.45/24`, Gateway `192.168.10.1` responde (`1.2 ms`).
  - Capa 3 (WAN): `ping 1.1.1.1` responde (`24 ms`) → **sí hay salida a Internet**.
  - Capa 7 (DNS): `Resolve-DnsName microsoft.com` falla por timeout; DNS configurado manualmente en una IP obsoleta (`192.168.10.250`).
- **Causa Raíz:** Configuración estática heredada con un servidor DNS retirado.
- **Solución:** Cambio de DNS a obtención automática por DHCP + `ipconfig /flushdns`. Validación de navegación y correo con el usuario.

---

## Caso 2 — `INC-LAB-002`: Estación Windows extremadamente lenta al generar reportes Excel
- **Prioridad:** P3 | **Nivel:** N1 | **Runbook:** `KB-002` | **SLA:** Cumplido (35 min)
- **Síntoma:** Analista financiero reporta congelamientos al abrir Excel y alertas de memoria insuficiente.
- **Diagnóstico (`WinOps-Toolkit.ps1 -Action Health`):**
  - Disco `C:` al **94.8% ocupado** (solo 11 GB libres).
  - Uptime de **26 días** con **Reinicio pendiente** por Windows Update.
  - RAM al **91%** con 2 procesos de navegador consumiendo >3.8 GB.
- **Causa Raíz:** Saturación de disco en `C:` que impedía la paginación normal + acumulación de sesiones sin reinicio.
- **Solución:** Limpieza de temporales (`%TEMP%`, caché Update) recuperando 38 GB libres (disco bajó a 78%), cierre de procesos innecesarios, reinicio controlado y registro para mantenimiento preventivo (`KB-009`).

---

## Caso 3 — `INC-LAB-003`: Bloqueo recurrente de cuenta en Active Directory tras cambio de clave
- **Prioridad:** P2 | **Nivel:** N1 → N2 | **Runbook:** `KB-003` | **SLA:** Cumplido (42 min)
- **Síntoma:** Usuario cambia contraseña corporativa y su cuenta vuelve a bloquearse cada 15 minutos después de desbloquearla.
- **Diagnóstico:**
  - Validación de identidad por ticket + verificación en AD (`LockedOut = True`, `BadPwdCount = 5`).
  - Revisión de **Event ID 4740** señaló el propio equipo laptop y sincronización de correo móvil con contraseña antigua.
  - Se detectaron credenciales antiguas cacheadas en el *Administrador de Credenciales de Windows*.
- **Causa Raíz:** Reintentos automáticos con la contraseña anterior desde credenciales guardadas de Windows y app de correo en el teléfono.
- **Solución:** Eliminación de credenciales cacheadas, actualización de contraseña en el móvil, `Unlock-ADAccount` y monitoreo durante 30 minutos sin nuevos bloqueos.

---

## Caso 4 — `INC-LAB-004`: Aplicación WPF falla al iniciar tras actualización en 3 estaciones Windows
- **Prioridad:** P2 | **Nivel:** N2 (Soporte de Aplicaciones) | **Runbook:** `KB-007` | **SLA:** Cumplido (55 min)
- **Síntoma:** Al abrir el cliente de escritorio en 3 equipos recién desplegados, la aplicación se cierra sin mensaje claro.
- **Diagnóstico (`WinOps-Toolkit.ps1 -Action Events` + `AppSql`):**
  - Event Viewer mostró **Event ID 1026 (`.NET Runtime`)** indicando `JsonReaderException` al leer la configuración externa.
  - `Test-AppSqlReadiness.ps1` confirmó error de sintaxis JSON (coma faltante en la cadena de endpoint de API) en el archivo de configuración copiado manualmente.
- **Causa Raíz:** Edición manual sin validación sintáctica del archivo de configuración externa durante el despliegue.
- **Solución:** Corrección del archivo JSON, re-validación automática con `Test-AppSqlReadiness.ps1` (`OK`), redistribución en las 3 estaciones y actualización de guía de despliegue.

---

## Caso 5 — `REQ-LAB-005`: Onboarding masivo de 4 nuevos ingresos y 1 baja de personal
- **Prioridad:** P4 (Alta) / P2 (Baja) | **Nivel:** N1 / N2 | **Runbook:** `KB-003` + `user-onboarding-checklist.md` | **SLA:** Cumplido (25 min)
- **Solicitud:** RRHH envía archivo `onboarding-users.csv` con 4 ingresos (Finanzas, Operaciones, TI, Ventas) y 1 baja inmediata.
- **Ejecución (`WinOps-Toolkit.ps1 -Action Onboarding`):**
  - Procesamiento automatizado de nombres (normalización sin tildes, prevención de colisión entre `apena` y `mpena`).
  - Generación automática del script de aprovisionamiento AD (`New-ADUser`, `Add-ADGroupMember`, `Disable-ADAccount`) con protección `-WhatIf` y asignación de grupos RBAC por departamento.
  - Exportación del archivo CSV de auditoría adjunto al ticket y ejecución del checklist de licencias Microsoft 365 y revocación de sesiones para la baja.
