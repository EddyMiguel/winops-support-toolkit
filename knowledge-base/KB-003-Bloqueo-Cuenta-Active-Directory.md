# KB-003: Bloqueo de Cuenta y Restablecimiento en Active Directory

- **Nivel:** N1 / N2 | **Categoría:** Identidad, Accesos y Active Directory | **Prioridad típica:** P2 / P3

## 1. Síntomas Frecuentes
- El usuario recibe *"La cuenta a la que hace referencia está bloqueada y no se puede iniciar sesión"* al entrar a Windows, VPN o aplicaciones integradas con AD.
- La cuenta vuelve a bloquearse pocos minutos después de ser desbloqueada (bloqueo recurrente).

## 2. Protocolo de Verificación de Identidad (Seguridad Obligatoria)
Antes de desbloquear o restablecer cualquier contraseña:
1. Verificar identidad del solicitante mediante canal autorizado (ticket corporativo, validación telefónica con datos internos o confirmación del supervisor directo).
2. **Nunca** enviar contraseñas temporales sin marcar *"El usuario debe cambiar la contraseña en el siguiente inicio de sesión"*.

## 3. Procedimiento en Active Directory (PowerShell / ADUC)
1. Verificar estado de la cuenta y fecha de expiración:
   ```powershell
   Get-ADUser -Identity <SamAccountName> -Properties LockedOut, PasswordExpired, BadPwdCount, LastBadPasswordAttempt, AccountExpirationDate |
       Select-Object SamAccountName, Enabled, LockedOut, PasswordExpired, BadPwdCount, LastBadPasswordAttempt
   ```
2. Desbloquear cuenta:
   ```powershell
   Unlock-ADAccount -Identity <SamAccountName>
   ```
3. Si requiere restablecimiento de contraseña temporal:
   ```powershell
   $pass = ConvertTo-SecureString 'Temporal.2026!' -AsPlainText -Force
   Set-ADAccountPassword -Identity <SamAccountName> -Reset -NewPassword $pass
   Set-ADUser -Identity <SamAccountName> -ChangePasswordAtLogon $true
   ```

## 4. Diagnóstico de Bloqueos Recurrentes (Causa Raíz)
Si la cuenta se bloquea repetidamente tras el desbloqueo, revisar las causas más comunes:
- **Credenciales cacheadas en Administrador de Credenciales de Windows** (`control /name Microsoft.CredentialManager`).
- **Dispositivo móvil** (correo corporativo en celular con contraseña antigua intentando sincronizar).
- **Sesión desconectada (no cerrada) en otro equipo o servidor RDP** con la contraseña anterior.
- **Tareas programadas o unidades de red mapeadas** con credenciales guardadas.
- Consultar **Event ID 4740** en el Controlador de Dominio (campo *Caller Computer Name*) para identificar exactamente el equipo origen del bloqueo.

## 5. Cierre del Ticket
- Confirmar acceso exitoso del usuario a Windows y Microsoft 365, y registrar la causa raíz si fue bloqueo recurrente.
