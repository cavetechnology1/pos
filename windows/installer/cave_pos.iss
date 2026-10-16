; Inno Setup script for the Cave POS Windows installer.
; Build: flutter build windows --release, then
;   ISCC.exe /DAppVersion=1.2.0 windows\installer\cave_pos.iss
; Output: build\installer\CavePOS-<version>-windows-x64-setup.exe

#ifndef AppVersion
  #define AppVersion "1.2.0"
#endif

[Setup]
; Reverse-DNS identifier, matching the macOS and Linux bundle IDs.
AppId=technology.cave.pos
AppName=Cave POS
AppVersion={#AppVersion}
AppPublisher=Cave
AppPublisherURL=https://pos.cave.technology
AppSupportURL=https://pos.cave.technology/support
AppUpdatesURL=https://pos.cave.technology/downloads
DefaultDirName={autopf}\Cave POS
DefaultGroupName=Cave POS
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\..\build\installer
OutputBaseFilename=CavePOS-{#AppVersion}-windows-x64-setup
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\cave_pos.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"; GroupDescription: "Additional shortcuts:"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\Cave POS"; Filename: "{app}\cave_pos.exe"
Name: "{autodesktop}\Cave POS"; Filename: "{app}\cave_pos.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\cave_pos.exe"; Description: "Launch Cave POS"; Flags: nowait postinstall skipifsilent
