<# Read-only Windows release gate. Does not install, launch, sign, or change credentials. #>
param([Parameter(Mandatory=$true)][string]$Installer)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Installer -PathType Leaf)) { throw 'Installer is required.' }
if ([IO.Path]::GetExtension($Installer) -ne '.exe') { throw 'Expected an EXE installer.' }
$signature = Get-AuthenticodeSignature -LiteralPath $Installer
if ($signature.Status -ne 'Valid' -or $null -eq $signature.SignerCertificate) { throw 'A valid trusted Authenticode signature is required.' }
if ($null -eq $signature.TimeStamperCertificate) { throw 'A trusted signing timestamp is required.' }
$signature | Select-Object Status, StatusMessage, @{Name='Publisher';Expression={$_.SignerCertificate.Subject}}
Get-FileHash -LiteralPath $Installer -Algorithm SHA256
Write-Output 'Signature gate passed. Windows install, upgrade, offline and hardware acceptance remain required.'
