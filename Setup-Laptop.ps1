# Setup-Laptop.ps1
# Requiere ejecutarse como Administrador en PowerShell 5.1+
# Sintaxis de ejecución: Set-ExecutionPolicy Bypass -Scope Process -Force; .\Setup-Laptop.ps1

#region 1. Bloquear Telemetría
Write-Host "[+] Deshabilitando telemetría de Windows..." -ForegroundColor Yellow

# Servicios de telemetría
$telemetryServices = @("DiagTrack", "dmwappushservice")
foreach ($svc in $telemetryServices) {
    Stop-Service $svc -Force -ErrorAction SilentlyContinue
    Set-Service $svc -StartupType Disabled -ErrorAction SilentlyContinue
    Write-Host "   Servicio $svc detenido y deshabilitado." -ForegroundColor Gray
}

# Tareas programadas de telemetría [citation:6]
$telemetryTasks = @(
    "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser",
    "\Microsoft\Windows\Application Experience\ProgramDataUpdater",
    "\Microsoft\Windows\Application Experience\StartupAppTask"
)
foreach ($task in $telemetryTasks) {
    Disable-ScheduledTask -TaskPath (Split-Path $task) -TaskName (Split-Path $task -Leaf) -ErrorAction SilentlyContinue
    Write-Host "   Tarea programada deshabilitada: $task" -ForegroundColor Gray
}

# Reglas de Firewall para ejecutables de telemetría [citation:6]
$telemetryExecutables = @(
    "C:\Windows\System32\CompatTelRunner.exe",
    "C:\Windows\System32\DiagTrack.exe"
)
foreach ($exe in $telemetryExecutables) {
    if (Test-Path $exe) {
        $name = "Block-Telemetry-$((Get-Item $exe).BaseName)"
        netsh advfirewall firewall add rule name=$name dir=out program=$exe action=block > $null 2>&1
        Write-Host "   Firewall: Bloqueo de salida para $exe" -ForegroundColor Gray
    }
}
#endregion

#region 2. Validar y Bloquear Puertos SMB y RDP
Write-Host "`n[+] Asegurando que los puertos SMB y RDP estén bloqueados..." -ForegroundColor Yellow

# Puertos SMB: 445 (y 137-139 por NetBIOS, aunque con 445 es suficiente) [citation:2][citation:7]
# Puerto RDP: 3389 [citation:7]
$blockPorts = @(445, 3389)

foreach ($port in $blockPorts) {
    $inboundRuleName = "Block-Port-$port-Inbound"
    $outboundRuleName = "Block-Port-$port-Outbound"

    # Verifica reglas de entrada
    $inRule = Get-NetFirewallRule -DisplayName $inboundRuleName -ErrorAction SilentlyContinue
    if (-not $inRule) {
        New-NetFirewallRule -DisplayName $inboundRuleName -Direction Inbound -Protocol TCP -LocalPort $port -Action Block > $null
        Write-Host "   Firewall: Bloqueo de entrada puerto $port" -ForegroundColor Gray
    } else {
        Write-Host "   Firewall: Regla de entrada puerto $port ya existe. Se omite." -ForegroundColor Gray
    }

    # Verifica reglas de salida
    $outRule = Get-NetFirewallRule -DisplayName $outboundRuleName -ErrorAction SilentlyContinue
    if (-not $outRule) {
        New-NetFirewallRule -DisplayName $outboundRuleName -Direction Outbound -Protocol TCP -LocalPort $port -Action Block > $null
        Write-Host "   Firewall: Bloqueo de salida puerto $port" -ForegroundColor Gray
    } else {
        Write-Host "   Firewall: Regla de salida puerto $port ya existe. Se omite." -ForegroundColor Gray
    }
}
#endregion

#region 3. Instalación de Software Base
# 3.1 Google Chrome
Write-Host "`n[+] Instalando Google Chrome..." -ForegroundColor Yellow
$chromeUrl = "https://dl.google.com/dl/chrome/install/googlechromestandaloneenterprise64.msi"
$chromeInstaller = "$env:TEMP\chrome_installer.msi"
Invoke-WebRequest -Uri $chromeUrl -OutFile $chromeInstaller
Start-Process msiexec.exe -ArgumentList "/i `"$chromeInstaller`" /qn /norestart" -Wait
Remove-Item $chromeInstaller -Force
Write-Host "   Google Chrome instalado." -ForegroundColor Gray

# 3.2 Visual Studio Code
Write-Host "`n[+] Instalando Visual Studio Code..." -ForegroundColor Yellow
# Se utiliza winget, que viene preinstalado en Windows 10/11.
# Si no funciona, ejecuta 'winget upgrade' una vez o instálalo desde la Microsoft Store.
winget install -e --id Microsoft.VisualStudioCode --silent --accept-package-agreements --accept-source-agreements
Write-Host "   VSCode instalado." -ForegroundColor Gray

# 3.3 Git for Windows
Write-Host "`n[+] Instalando Git..." -ForegroundColor Yellow
$gitUrl = "https://github.com/git-for-windows/git/releases/download/v2.44.0.windows.1/Git-2.44.0-64-bit.exe"
$gitInstaller = "$env:TEMP\git_installer.exe"
Invoke-WebRequest -Uri $gitUrl -OutFile $gitInstaller
# La instalación silenciosa de Git requiere más parámetros [citation:10]
Start-Process $gitInstaller -ArgumentList '/VERYSILENT /NORESTART /NOCANCEL /SP- /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS' -Wait
Remove-Item $gitInstaller -Force
Write-Host "   Git instalado." -ForegroundColor Gray
# Actualiza la variable PATH para la sesión actual
$env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")
#endregion

Write-Host "`n[+] Tareas completadas. Es recomendable reiniciar el equipo." -ForegroundColor Green