# KB-009: Mantenimiento Preventivo y Correctivo de Estaciones Windows

- **Nivel:** N1 | **Categoría:** Mantenimiento TI & Gestión de Activos | **Prioridad típica:** P4 (Programado)

## 1. Objetivo
Reducir fallas imprevistas, prolongar la vida útil del hardware y asegurar que las estaciones Windows operen con parches de seguridad, espacio libre saludable y rendimiento estable.

## 2. Rutina de Mantenimiento Preventivo (Recomendado Trimestral/Semestral)

### A. Diagnóstico Inicial (Línea Base)
1. Ejecutar `.\WinOps-Toolkit.ps1 -Action Health` y guardar evidencia antes de intervenir.
2. Confirmar que el usuario no tenga archivos críticos sin respaldar antes de cambios mayores.

### B. Mantenimiento de Software y Sistema Operativo
- [ ] **Espacio en disco:** liberar temporales (`%TEMP%`, `C:\Windows\Temp`), papelera y actualizaciones obsoletas (`cleanmgr`), manteniendo idealmente **>20% de espacio libre**.
- [ ] **Windows Update y Drivers:** instalar actualizaciones de seguridad acumulativas y drivers críticos (BIOS/chipset/red) validados por TI.
- [ ] **Antivirus / Endpoint Security:** verificar motor activo, firmas al día y realizar escaneo rápido.
- [ ] **Integridad del sistema:** ejecutar `sfc /scannow` si el equipo presentó errores recientes.
- [ ] **Inicio y software no autorizado:** deshabilitar apps innecesarias al arranque y revisar programas no aprobados por política corporativa.
- [ ] **Verificación de logs:** revisar con `.\WinOps-Toolkit.ps1 -Action Events -HoursBack 168` (7 días) posibles alertas tempranas de disco o energía.

### C. Mantenimiento Físico (Hardware)
- [ ] Limpieza externa segura (pantalla, teclado, ventilas con aire comprimido sin girar ventiladores bruscamente).
- [ ] Revisar estado físico de batería (en laptops: `powercfg /batteryreport`), cargador, bisagras, puertos USB y cable Ethernet.
- [ ] Verificar temperaturas normales y ausencia de ruidos anómalos en ventiladores o discos.

### D. Registro y Cierre
- Actualizar fecha de último mantenimiento y observaciones en el **Inventario de Activos TI**.
- Entregar el equipo verificado junto con la confirmación del usuario final.
