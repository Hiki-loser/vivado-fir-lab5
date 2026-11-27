param(
    [string]$VivadoBin='D:/Profession/Vivado/2026.1/Vivado/bin',
    [string]$VerifyPart
)

$ErrorActionPreference = 'Stop'
$lab = Split-Path $PSScriptRoot -Parent
& "$PSScriptRoot/simulate.ps1" -VivadoBin $VivadoBin

$previousPart = $env:LAB5_VERIFY_PART
Push-Location $lab
try {
    $env:LAB5_VERIFY_PART = $VerifyPart
    $log = if ($VerifyPart) { 'build/verification_impl.log' } else { 'build/implement.log' }
    & "$VivadoBin/vivado.bat" -mode batch -source scripts/implement.tcl -nolog -nojournal 2>&1 |
        Tee-Object -FilePath $log
    if ($LASTEXITCODE -ne 0 -or !(Select-String -Path $log -Pattern '^LAB5_IMPLEMENTATION_PASSED' -Quiet)) {
        throw "Lab 5 implementation failed. See $log."
    }
} finally {
    $env:LAB5_VERIFY_PART = $previousPart
    Pop-Location
}
