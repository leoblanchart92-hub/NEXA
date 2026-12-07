#define MyAppName "NEXA"
#define MyAppVersion "0.1.0"
#define MyAppPublisher "NEXA"
#define MyAppExeName "nexa.exe"

[Setup]
AppId={{7B85A41D-4D7B-4A5D-9F29-3B18D80A2A61}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\NEXA
DefaultGroupName=NEXA
DisableProgramGroupPage=yes
OutputDir=..\dist
OutputBaseFilename=NEXA-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
ArchitecturesInstallIn64BitMode=x64
PrivilegesRequired=admin
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
WizardSizePercent=110

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "Créer un raccourci sur le bureau"; GroupDescription: "Raccourcis :"; Flags: unchecked

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\NEXA"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\NEXA"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Lancer NEXA"; Flags: postinstall nowait skipifsilent
