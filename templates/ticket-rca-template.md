# Informe de Análisis de Causa Raíz (RCA) y Cierre de Incidente

| Campo | Detalle |
|---|---|
| **ID de Ticket** | `INC-2026-XXXX` |
| **Prioridad / SLA** | `P2 — Alta (Respuesta: 30 min / Resolución: 4 h)` |
| **Fecha de Apertura / Cierre** | `YYYY-MM-DD HH:MM` / `YYYY-MM-DD HH:MM` |
| **Nivel de Atención** | `N1 / N2` |
| **Técnico Responsable** | `Eddy Martínez` |
| **Usuario / Área Afectada** | `[Nombre / Departamento]` |
| **Equipo / Servicio Afectado** | `[Hostname / Aplicación / Base de Datos]` |

---

## 1. Resumen del Incidente
Descripción breve del síntoma reportado por el usuario y el impacto operativo en el negocio.

## 2. Línea de Tiempo (Timeline)
- **HH:MM** — Usuario reporta el incidente en Mesa de Ayuda.
- **HH:MM** — Técnico N1 ejecuta `WinOps-Toolkit.ps1` y recopila evidencia inicial (HTML/logs).
- **HH:MM** — Se identifica la causa raíz y se aplica la corrección.
- **HH:MM** — Usuario confirma operatividad y se cierra el ticket dentro del SLA.

## 3. Evidencia Técnica Recolectada
- Reporte generado: `Reporte_Diagnostico_INC-2026-XXXX.html`
- Logs relevantes (Event Viewer / Aplicación / SQL):
  ```text
  [Pegar Event ID, mensaje de error o resultado de comando]
  ```

## 4. Causa Raíz (Root Cause)
Explicación técnica clara de **por qué** ocurrió el incidente (no solo el síntoma).

## 5. Solución Aplicada
Pasos concretos ejecutados para restaurar el servicio.

## 6. Acciones Preventivas (Evitar Recurrencia)
- [ ] Actualizar artículo en Knowledge Base (`KB-XXX`).
- [ ] Aplicar cambio de configuración / mantenimiento preventivo.
- [ ] Comunicar buena práctica al usuario final.
