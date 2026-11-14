<#
  Builds the Windows release and installer, stages it for the website and
  updates the download page and update feed.

  Usage (from the repository root):
    powershell -File tool\build-windows-release.ps1
    Reusing old build output with -SkipBuild is intentionally unsupported.

  Needs: Flutter, and Inno Setup 6 (winget install -e --id JRSoftware.InnoSetup --source winget).
  The version comes from pubspec.yaml. Publishing is a separate step:
    firebase deploy --only hosting --project cave-pos
#>
param([switch]$SkipBuild)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

# Fail before Flutter, signing/installer tools, website edits or downloads.
if ($SkipBuild -or $args.Count -ne 0) {
  throw 'Release reuse/extra arguments are unsupported; a reviewed fresh build is required.'
}
$accountsEnabled = if ($env:CAVE_ACCOUNTS_ENABLED) { $env:CAVE_ACCOUNTS_ENABLED } else { 'false' }
$profileEnabled = if ($env:CAVE_POS_CANONICAL_PROFILE_ENABLED) { $env:CAVE_POS_CANONICAL_PROFILE_ENABLED } else { 'false' }
function Test-ReleaseIdentity {
  $digest = dart tool/check_release_identity.dart "--accounts-enabled=$accountsEnabled" "--canonical-profile-enabled=$profileEnabled" "--platform=windows" "--acceptance-file=$env:CAVE_POS_RELEASE_ACCEPTANCE_FILE"
  if ($LASTEXITCODE -ne 0 -or $digest -cnotmatch '^[0-9a-f]{64}$') { throw 'POS customer identity release preflight failed.' }
  return $digest
}
$acceptanceSha = Test-ReleaseIdentity

$version = ((Select-String -Path pubspec.yaml -Pattern '^version:\s*([\d.]+)').Matches[0].Groups[1].Value)
$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe") |
  Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw 'Inno Setup 6 not found. Install it with: winget install -e --id JRSoftware.InnoSetup --source winget' }

if (-not $SkipBuild) {
  flutter build windows --release "--dart-define=CAVE_ACCOUNTS_ENABLED=$accountsEnabled" "--dart-define=CAVE_POS_CANONICAL_PROFILE_ENABLED=$profileEnabled" "--dart-define=CAVE_POS_BUILD_PURPOSE=customer" "--dart-define=CAVE_POS_RELEASE_ACCEPTANCE_SHA256=$acceptanceSha"
  if ($LASTEXITCODE -ne 0) { throw 'flutter build windows failed' }
  if ((Test-ReleaseIdentity) -cne $acceptanceSha) { throw 'Release evidence/source changed during build.' }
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
