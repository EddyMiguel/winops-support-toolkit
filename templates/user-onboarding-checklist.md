# Checklist Operativo — Onboarding y Offboarding TI (AD + Microsoft 365)

## A. Onboarding (Alta de Nuevo Colaborador)

### 1. Identidad y Accesos (Active Directory / Entra ID)
- [ ] Validar aprobación de RRHH y jefe directo en el ticket (`REQ-XXXX`).
- [ ] Generar cuenta con convención estándar (`SamAccountName` / `UPN`) usando `Invoke-UserOnboarding.ps1`.
- [ ] Ubicar usuario en la Unidad Organizativa (OU) del departamento correspondiente.
- [ ] Asignar grupos de seguridad siguiendo el principio de mínimo privilegio (RBAC).
- [ ] Configurar contraseña temporal con cambio obligatorio en el primer inicio de sesión.

### 2. Microsoft 365 y Colaboración
- [ ] Asignar licencia Microsoft 365 correspondiente (`Business Basic`, `Business Standard` o `E3`).
- [ ] Habilitar autenticación multifactor (**MFA**) en Microsoft Entra ID.
- [ ] Verificar creación de buzón en Exchange Online, Teams y OneDrive.
- [ ] Agregar a listas de distribución o canales de Teams del área.

### 3. Estación de Trabajo Windows y Aplicaciones
- [ ] Preparar equipo Windows 10/11 (parches actualizados, antivirus activo, BitLocker si aplica).
- [ ] Instalar software estándar (Office, navegador, VPN, AnyDesk/TeamViewer corporativo, impresoras de red).
- [ ] Desplegar aplicaciones internas con archivo de configuración externa validado.
- [ ] Registrar activo (serial, modelo, usuario asignado) en el inventario TI y firmar acta de entrega.

---

## B. Offboarding (Baja de Colaborador)

### 1. Contención Inmediata de Seguridad (Prioridad Alta)
- [ ] Deshabilitar cuenta en Active Directory (`Disable-ADAccount`) y mover a `OU=Deshabilitados`.
- [ ] Revocar sesiones activas y tokens en Microsoft Entra ID (`Revoke-MgUserSignInSession`).
- [ ] Retirar membresía de grupos de seguridad, VPN y accesos a bases de datos/ERP.

### 2. Respaldo de Datos y Licencias
- [ ] Convertir buzón de Exchange Online a **Shared Mailbox** y otorgar acceso al jefe directo si se solicita.
- [ ] Respaldar archivos de OneDrive y carpetas locales del equipo.
- [ ] Retirar licencia de Microsoft 365 para reutilización.

### 3. Recuperación de Activos Físicos
- [ ] Recibir laptop/PC, cargador, monitor y periféricos con acta de devolución.
- [ ] Ejecutar limpieza/reimagen del equipo antes de reasignarlo y actualizar inventario TI.
