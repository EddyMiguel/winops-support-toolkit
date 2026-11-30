# KB-005: Fallas de Acceso Remoto (RDP, VPN, AnyDesk y TeamViewer)

- **Nivel:** N1 / N2 | **Categoría:** Soporte Remoto y Conectividad | **Prioridad típica:** P2 (usuarios remotos bloqueados)

## 1. Síntomas Frecuentes
- Error al conectar por Escritorio Remoto (**RDP**): *"Escritorio remoto no puede conectarse al equipo remoto"* o error de **CredSSP / NLA**.
- El cliente **VPN** no autentica o conecta pero no permite acceder a servidores internos.
- **AnyDesk / TeamViewer** muestran *"Sin conexión a la red"* o pantalla bloqueada/sin control en ventanas UAC.

## 2. Diagnóstico Paso a Paso

### A. Escritorio Remoto (RDP — Puerto TCP 3389)
1. Verificar que la **VPN corporativa** esté conectada primero (RDP nunca debe exponerse directamente a Internet sin VPN/Gateway).
2. Probar resolución DNS y puerto TCP `3389` hacia el equipo destino:
   ```powershell
   Test-NetConnection -ComputerName <IP_o_Hostname> -Port 3389
   ```
3. En el equipo destino (si se tiene acceso local o consola de administración):
   - Confirmar que el servicio `TermService` esté en estado `Running`.
   - Verificar habilitación de Escritorio Remoto y que el usuario pertenezca al grupo **Usuarios de escritorio remoto**.
   - Validar regla de Firewall de Windows para **Escritorio remoto (TCP-In 3389)**.

### B. VPN Corporativa
1. Confirmar conexión estable a Internet del usuario (`ping 1.1.1.1`) y hora/fecha sincronizada (desfases de reloj rompen certificados/MFA).
2. Validar cuenta AD desbloqueada y membresía en el grupo de seguridad de VPN (`GRP_VPN_Acceso`).
3. Si conecta VPN pero no resuelve nombres internos: revisar sufijo DNS asignado por el túnel VPN (`ipconfig /all`) y probar acceso por IP privada.

### C. AnyDesk / TeamViewer (Soporte Asistido)
1. Confirmar salida HTTPS (`443`) y DNS desde `WinOps-Toolkit.ps1 -Action Network`.
2. Si el técnico no puede interactuar con ventanas de **Control de Cuentas de Usuario (UAC)**: ejecutar la herramienta remota **con servicio instalado / privilegios elevados**, no en modo portable sin elevación.
3. Por política de seguridad: solicitar siempre consentimiento verbal o por ticket al usuario antes de tomar control remoto y cerrar sesión al terminar.

## 3. Criterios de Escalamiento a N2 / Infraestructura
- Falla masiva de acceso VPN (posible caída de firewall perimetral, certificado expirado o servidor RADIUS/NPS).
- Equipo remoto apagado físicamente o en estado congelado (requiere reinicio en sitio o iDRAC/iLO).
