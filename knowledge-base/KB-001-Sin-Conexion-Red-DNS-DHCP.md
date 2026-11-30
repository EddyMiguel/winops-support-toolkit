# KB-001: Sin Conexión a Red, Fallas DNS y DHCP

- **Nivel:** N1 / N2 | **Categoría:** Redes (TCP/IP, Modelo OSI) | **Prioridad típica:** P2 (si afecta un área) / P3 (usuario individual)

## 1. Síntomas Frecuentes
- El usuario reporta *"No tengo internet"*, *"Sin acceso a red"* o *"Las páginas no cargan, pero la red corporativa sí"*.
- Aparece el ícono de globo sin acceso a red en Windows.
- El equipo muestra una IP `169.254.x.x` (APIPA).

## 2. Diagnóstico Estructurado por Capas OSI

Ejecuta primero:
```powershell
.\WinOps-Toolkit.ps1 -Action Network
```

Si diagnosticas manualmente por consola:
1. **Capa 1 y 2 (Física / Enlace):** verificar cable Ethernet (LED de enlace), estado del Wi-Fi, modo avión y adaptador habilitado (`ncpa.cpl` o `Get-NetAdapter`).
2. **Capa 3 (Red — IPv4 y DHCP):**
   ```cmd
   ipconfig /all
   ```
   - Si la IP empieza por **`169.254.x.x`**, el cliente no obtuvo IP del servidor DHCP. Renovar concesión:
     ```cmd
     ipconfig /release
     ipconfig /renew
     ```
   - Probar conectividad al Default Gateway y a una IP externa pública:
     ```cmd
     ping <DefaultGateway>
     ping 1.1.1.1
     ```
3. **Capa 7 (Aplicación — DNS):**
   - Si `ping 1.1.1.1` **responde**, pero el navegador no abre sitios, la falla es **DNS** (no de Internet):
     ```cmd
     ipconfig /flushdns
     nslookup microsoft.com
     ```
4. **Capa 4 (Transporte — Puertos / Proxy):**
   - Validar puerto HTTPS saliente (`443`) y verificar si quedó un proxy manual activado en *Configuración > Red e Internet > Proxy*.

## 3. Soluciones Habituales
- Reiniciar interfaz de red o ejecutar `netsh winsock reset` y `netsh int ip reset` (requiere reinicio).
- Corregir servidor DNS en el adaptador (apuntar al DNS interno corporativo / Controlador de Dominio).
- Reemplazar cable patch cord dañado o reconectar al SSID corporativo correcto.

## 4. Criterios de Escalamiento a N2 / Redes
- Más de 3 usuarios en la misma oficina/VLAN presentan pérdida de red simultánea (posible falla de switch, AP, servidor DHCP o ISP).
- La puerta de enlace no responde desde múltiples equipos.

## 5. Verificación de Cierre
- Confirmar navegación web, acceso a recursos internos (carpeta compartida / ERP) y adjuntar evidencia de `WinOps-Toolkit.ps1 -Action Network` al ticket.
