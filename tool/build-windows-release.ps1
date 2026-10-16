<#
  Builds the Windows release and installer, stages it for the website and
  updates the download page and update feed.

  Usage (from the repository root):
    powershell -File tool\build-windows-release.ps1
    powershell -File tool\build-windows-release.ps1 -SkipBuild   # reuse build\windows

  Needs: Flutter, and Inno Setup 6 (winget install -e --id JRSoftware.InnoSetup --source winget).
  The version comes from pubspec.yaml. Publishing is a separate step:
    firebase deploy --only hosting --project cave-pos
#>
param([switch]$SkipBuild)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

$version = ((Select-String -Path pubspec.yaml -Pattern '^version:\s*([\d.]+)').Matches[0].Groups[1].Value)
$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe") |
  Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw 'Inno Setup 6 not found. Install it with: winget install -e --id JRSoftware.InnoSetup --source winget' }

if (-not $SkipBuild) {
  flutter build windows --release
  if ($LASTEXITCODE -ne 0) { throw 'flutter build windows failed' }
}

& $iscc /Qp "/DAppVersion=$version" windows\installer\cave_pos.iss
if ($LASTEXITCODE -ne 0) { throw 'Inno Setup failed' }

$built = "build\installer\CavePOS-$version-windows-x64-setup.exe"
$name = "CavePOS-$version-beta-windows-x64-setup.exe"
New-Item -ItemType Directory -Force website\files | Out-Null
Copy-Item $built "website\files\$name" -Force
$sha = (Get-FileHash "website\files\$name" -Algorithm SHA256).Hash.ToLower()
$url = "https://pos.cave.technology/files/$name"

# Download page: link and checksum.
$utf8 = New-Object Text.UTF8Encoding($false)   # no BOM; read as UTF-8 too (PowerShell 5.1 defaults to ANSI)
$page = [IO.File]::ReadAllText("$PWD\website\downloads.html", $utf8)
$page = [regex]::Replace($page, 'href="[^"]*"(?=\s+data-i18n="dl\.windows_btn")', "href=`"$url`"")
$page = [regex]::Replace($page, '(SHA-256: )[0-9a-f]{64}(?=</p>\s*\r?\n\s*</article>)', "`${1}$sha")
[IO.File]::WriteAllText("$PWD\website\downloads.html", $page, $utf8)

# Update feed: this platform's link, and the version.
$feed = [IO.File]::ReadAllText("$PWD\website\updates\latest.json", $utf8)
$feed = [regex]::Replace($feed, '"version":\s*"[^"]*"', "`"version`": `"$version`"")
$feed = [regex]::Replace($feed, '"download_url_windows":\s*"[^"]*"', "`"download_url_windows`": `"$url`"")
[IO.File]::WriteAllText("$PWD\website\updates\latest.json", $feed, $utf8)

"Installer : website\files\$name"
"SHA-256   : $sha"
"Next      : review the diff, commit, then: firebase deploy --only hosting --project cave-pos"

# A hosting deploy replaces the whole site, so keep the other platforms'
# installers: fetch any the feed lists that are not on this machine yet.
foreach ($m in [regex]::Matches($feed, 'https://pos\.cave\.technology/files/[^"]+')) {
  $file = "website\files\" + ($m.Value -split '/')[-1]
  if (-not (Test-Path $file)) { "Fetching $file from the live site..."; Invoke-WebRequest $m.Value -OutFile $file }
}
