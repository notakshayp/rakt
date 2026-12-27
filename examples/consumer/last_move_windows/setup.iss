; Per-user x64 install. Build from the staged game folder on Windows.
[Setup]
AppId={{174FC925-ECB4-4522-89ED-9D7AC09DDFFB}
AppName=Last Move
AppVersion=0.1.0
AppVerName=Last Move 0.1.0 (review build)
VersionInfoVersion=0.1.0.0
VersionInfoDescription=Last Move installer
AppPublisherURL=https://github.com/notakshayp/rakt
DefaultDirName={localappdata}\Programs\Last Move
DisableProgramGroupPage=yes
DisableDirPage=no
PrivilegesRequired=lowest
MinVersion=10.0
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=release
OutputBaseFilename=Last-Move-Windows-x64
SetupIconFile=game\LastMove.ico
UninstallDisplayIcon={app}\LastMove.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupLogging=yes

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"; Flags: unchecked

[Files]
Source: "game\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{userprograms}\Last Move"; Filename: "{app}\Last Move.exe"; WorkingDir: "{app}"; IconFilename: "{app}\LastMove.ico"
Name: "{userdesktop}\Last Move"; Filename: "{app}\Last Move.exe"; WorkingDir: "{app}"; IconFilename: "{app}\LastMove.ico"; Tasks: desktopicon

[Run]
Filename: "{app}\Last Move.exe"; WorkingDir: "{app}"; Description: "Play Last Move"; Flags: nowait postinstall skipifsilent
