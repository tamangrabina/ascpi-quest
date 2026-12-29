; ASCPi Quest — Inno Setup Per-User Windows x64 Installer
; Installs cleanly to {localappdata}\Programs\ASCPiQuest without UAC prompts,
; upgrades cleanly in place via a permanent AppId GUID, closes running instances
; automatically, and preserves all saved study progress in %APPDATA%.

#ifndef MyAppVersion
  #define MyAppVersion "1.4.0"
#endif

#define MyAppName "ASCPi Quest"
#define MyAppPublisher "Raveena ASCPi Quest"
#define MyAppURL "https://tamangrabina.github.io/ascpi-quest/"
#define MyAppExeName "ascpi_quest.exe"

[Setup]
; Permanent fixed GUID — NEVER change so updates always upgrade in place
AppId={{7B4E2D90-A3C4-4F82-9B18-4D2E6F1A8C33}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} v{#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL=https://github.com/tamangrabina/ascpi-quest/releases
DefaultDirName={localappdata}\Programs\ASCPiQuest
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
; Per-user install -> silent in-app updates without UAC admin prompts
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=commandline
CloseApplications=yes
CloseApplicationsFilter=*.exe,*.dll
RestartApplications=yes
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
OutputDir=..\build\windows\installer
OutputBaseFilename=ascpi-quest-v{#MyAppVersion}-windows-setup
SetupIconFile=runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
; Relaunch automatically after a silent in-app update (/SILENT /NORESTART)
Filename: "{app}\{#MyAppExeName}"; Flags: nowait skipifnotsilent
