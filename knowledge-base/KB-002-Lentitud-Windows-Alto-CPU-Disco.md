# KB-002: Lentitud en Windows, Alto CPU/RAM y Disco Lleno

- **Nivel:** N1 | **Categoría:** Sistemas Operativos Windows & Hardware | **Prioridad típica:** P3

## 1. Síntomas Frecuentes
- El sistema tarda minutos en iniciar sesión o abrir Office/navegadores.
- Ventilador al máximo, congelamientos intermitentes o alertas de *"Poco espacio en disco C:"*.

## 2. Diagnóstico Paso a Paso
1. Ejecutar auditoría automatizada:
   ```powershell
   .\WinOps-Toolkit.ps1 -Action Health
   ```
2. Revisar métricas clave:
   - **Uso de Disco `C:` > 85–90%:** Windows degrada drásticamente el rendimiento y falla al paginar memoria o aplicar parches.
   - **RAM > 85%:** revisar los Top 5 procesos (navegadores con decenas de pestañas, Teams/Electron, fugas de memoria).
   - **Uptime > 14 días o Reinicio pendiente:** sesiones largas acumulan procesos huérfanos y bloqueos de Windows Update.
3. Revisar programas al inicio (`Ctrl + Shift + Esc` → *Aplicaciones de arranque*) y procesos en segundo plano.
4. Verificar salud física del almacenamiento:
   ```powershell
   Get-PhysicalDisk | Select-Object FriendlyName, MediaType, HealthStatus, OperationalStatus
   ```

## 3. Acciones Correctivas Seguras
- Limpiar archivos temporales del usuario (`%TEMP%`) y del sistema (`C:\Windows\Temp`), Papelera y caché de navegadores.
- Ejecutar `cleanmgr` (Liberador de espacio en disco) o Sensor de Almacenamiento de Windows.
- Deshabilitar programas innecesarios del inicio automático.
- Validar integridad de archivos de Windows si hay lentitud persistente:
  ```cmd
  sfc /scannow
  DISM /Online /Cleanup-Image /RestoreHealth
  ```
- Coordinar un reinicio limpio del equipo con el usuario.

## 4. Criterios de Escalamiento a N2 / Hardware
- `HealthStatus` distinto de `Healthy` o errores Event ID `7`, `51`, `55` (posible falla inminente de SSD/HDD → **respaldar urgente**).
- Equipo con HDD mecánico antiguo o ≤ 4–8 GB de RAM insuficiente para la carga operativa (solicitar upgrade a SSD / RAM).
- Sospecha de malware o consumo anómalo de CPU por proceso desconocido (escalar a Seguridad / N2).
