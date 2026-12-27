; Windows o'rnatuvchisi (Inno Setup 6). Yig'ish: .github/workflows/windows.yml
;   ISCC /DVersion=1.0.7 /DRuntime=<VC++ redist papkasi> patzer2gm.iss
#define Release "..\..\build\windows\x64\runner\Release"

[Setup]
; Bu raqam o'zgarmasin: yangi versiya eskisining ustiga shu orqali o'rnatiladi.
AppId={{7C0E5F0B-3B8E-4C55-9A57-2E6D1C9B4A10}
AppName=Patzer2GM
AppVersion={#Version}
AppPublisher=TILAV MCHJ
AppPublisherURL=https://patzer2gm.uz
VersionInfoVersion={#Version}
; Administrator paroli so'ralmaydi: faqat shu foydalanuvchiga o'rnatiladi.
PrivilegesRequired=lowest
DefaultDirName={autopf}\Patzer2GM
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\patzer2gm.exe
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
CloseApplications=yes
OutputDir=..\..\build\installer
OutputBaseFilename=Patzer2GM-Setup

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "uz"; MessagesFile: "compiler:Default.isl,uzbek.isl"
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"

[InstallDelete]
; Eski versiyadan ortib qolgan fayllar aralashmasin.
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#Release}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs
; Toza Windows'da bu fayllar yo'q, ilova ularsiz ochilmaydi.
Source: "{#Runtime}\msvcp140.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Runtime}\vcruntime140.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Runtime}\vcruntime140_1.dll"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Patzer2GM"; Filename: "{app}\patzer2gm.exe"
Name: "{autodesktop}\Patzer2GM"; Filename: "{app}\patzer2gm.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\patzer2gm.exe"; Description: "{cm:LaunchProgram,Patzer2GM}"; Flags: nowait postinstall skipifsilent
