#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

#define InstallerId "Bitanon.Authenticator.V2"
#define InstallerName "Bitanon Authenticator"
#ifndef AppArchitecture
  #define AppArchitecture "x64"
#endif

#if AppArchitecture == "arm64"
  #define AllowedArchitectures "arm64"
#else
  #define AllowedArchitectures "x64compatible"
#endif

[Setup]
AppId={#InstallerId}
AppName={#InstallerName}
AppVersion={#AppVersion}
AppPublisher=Bitanon
DefaultDirName={autopf}\{#InstallerName}
DefaultGroupName={#InstallerName}
UninstallDisplayIcon={app}\authenticator.exe
SetupIconFile={#SourcePath}\runner\resources\app_icon.ico
OutputDir={#SourcePath}\..\build\windows\installer
OutputBaseFilename=Authenticator-Windows-Setup-{#AppArchitecture}-{#AppVersion}
ArchitecturesAllowed={#AllowedArchitectures}
#if AppArchitecture == "x64"
ArchitecturesInstallIn64BitMode=x64compatible
#endif
PrivilegesRequired=admin
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional shortcuts:"

[Files]
Source: "{#SourcePath}\..\build\windows\{#AppArchitecture}\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#InstallerName}"; Filename: "{app}\authenticator.exe"
Name: "{autodesktop}\{#InstallerName}"; Filename: "{app}\authenticator.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\authenticator.exe"; Description: "Launch Authenticator"; Flags: nowait postinstall skipifsilent
