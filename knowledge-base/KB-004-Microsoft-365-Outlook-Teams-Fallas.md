# KB-004: Incidencias Frecuentes en Microsoft 365 (Outlook, Teams, OneDrive)

- **Nivel:** N1 | **Categoría:** Colaboración Cloud / Microsoft 365 | **Prioridad típica:** P3 (P2 si es masivo)

## 1. Síntomas Frecuentes
- **Outlook:** solicita contraseña en bucle, queda en *"Desconectado"*, no sincroniza correos nuevos o el archivo OST está dañado/lleno.
- **Teams:** no carga chats/reuniones, falla audio/micrófono o no inicia sesión tras cambio de clave.
- **OneDrive:** ícono con `X` roja, archivos en bucle *"Procesando cambios"* o error de ruta demasiado larga.

## 2. Verificación Inicial Obligatoria
1. Comprobar conectividad básica (`.\WinOps-Toolkit.ps1 -Action Network`) y acceso a **Outlook Web (`outlook.office.com`)**.
   - Si funciona en Web pero falla en la app de escritorio → **el problema es local (perfil/caché/credenciales)**, no del servidor.
   - Si falla también en Web para varios usuarios → revisar *Microsoft 365 Service Health* (posible incidente global del proveedor).
2. Confirmar que el usuario tiene licencia asignada y MFA activo en Microsoft Entra ID.

## 3. Resolución Paso a Paso

### A. Outlook (Escritorio)
1. Verificar que *"Trabajar sin conexión"* no esté activado en la pestaña *Enviar y recibir*.
2. Limpiar credenciales antiguas de Office/ADAL en **Administrador de Credenciales de Windows**.
3. Ejecutar **Reparación Rápida** de Microsoft 365 desde *Aplicaciones instaladas*.
4. Si el buzón no sincroniza o el OST está corrupto: cerrar Outlook, renombrar el archivo `.ost` en `%LOCALAPPDATA%\Microsoft\Outlook` a `.ost.bak` (nunca borrar sin validar que exista en el servidor) y reabrir para reconstruir caché, o crear un nuevo perfil de Outlook (`outlook.exe /profiles`).

### B. Microsoft Teams
1. Cerrar Teams completamente (desde la bandeja del sistema).
2. Limpiar caché local de Teams (`%LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache` en nuevo Teams) y reiniciar sesión.
3. Para audio/video: verificar permisos de micrófono/cámara en *Privacidad de Windows* y dispositivo predeterminado en Teams.

### C. OneDrive
1. Verificar espacio disponible tanto en disco local `C:` como en cuota de OneDrive.
2. Revisar nombres de archivos con caracteres inválidos (`* : < > ? / \ |`) o rutas > 400 caracteres.
3. Restablecer cliente OneDrive sin borrar archivos locales:
   ```cmd
   %localappdata%\Microsoft\OneDrive\onedrive.exe /reset
   ```

## 4. Criterios de Escalamiento a N2 / Admin M365
- Problemas de cuarentena de correo, reglas de transporte, buzón al 100% de cuota (50/100 GB) o errores de licenciamiento/MFA bloqueado.
