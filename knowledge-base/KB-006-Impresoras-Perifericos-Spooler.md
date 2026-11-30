# KB-006: Fallas de Impresoras, Cola de Impresión (Spooler) y Periféricos

- **Nivel:** N1 | **Categoría:** Periféricos, Impresión y Hardware | **Prioridad típica:** P3

## 1. Síntomas Frecuentes
- Documentos atascados permanentemente en estado *"Imprimiendo"* o *"Eliminando"*.
- La impresora de red aparece como *"Sin conexión (Offline)"* aunque esté encendida.
- Escáneres, lectores de código de barras o cámaras USB dejan de ser reconocidos.

## 2. Resolución Paso a Paso — Impresoras y Print Spooler
1. **Validación física y de red:** confirmar papel, tóner, ausencia de atascos y que la impresora responda en red:
   ```cmd
   ping <IP_Impresora>
   ```
   *(Verificar si la impresora cambió de IP por DHCP; en entornos corporativos debe tener IP estática o reserva DHCP).*
2. **Limpiar cola de impresión atascada (requiere PowerShell como Administrador):**
   ```powershell
   Stop-Service -Name Spooler -Force
   Remove-Item -Path 'C:\Windows\System32\spool\PRINTERS\*' -Force -ErrorAction SilentlyContinue
   Start-Service -Name Spooler
   ```
3. **Verificar configuración del puerto TCP/IP:** en *Propiedades de impresora > Puertos > Configurar puerto*, desactivar **"Estado de SNMP habilitado"** si muestra *Sin conexión* de forma falsa pese a responder al `ping`.
4. **Reinstalación limpia del driver:** evitar drivers genéricos *WSD* que pierden conexión frecuentemente; usar puerto estándar **TCP/IP** con driver oficial del fabricante (PCL6 / Universal Driver).

## 3. Resolución — Periféricos USB / Audio / Monitores
- Probar en otro puerto USB físico (evitar hubs sin alimentación para escáneres/discos externos).
- Revisar **Administrador de dispositivos** (`devmgmt.msc`) en busca de íconos amarillos (`!` o `?`) y actualizar/reinstalar el controlador.
- Confirmar en *Configuración > Sistema > Sonido / Pantalla* que no haya cambiado el dispositivo predeterminado tras conectar un dock o HDMI.

## 4. Criterios de Escalamiento
- Falla mecánica del equipo de impresión (fusor, rodillos, tarjeta de red interna) → escalar a proveedor de mantenimiento de impresión con el serial y código de error en pantalla.
