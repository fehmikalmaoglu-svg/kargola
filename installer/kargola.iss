; Kargola — Erken Erişim kurulum betiği (Inno Setup 6)
; Derleme: tools/build_release.ps1 (önce oyunu build/windows/Kargola.exe olarak dışa aktarır)
; Elle: ISCC.exe /DAppVersion=0.1.0 installer\kargola.iss

#ifndef AppVersion
  #define AppVersion "0.7.0"
#endif
#define AppName "Kargola"

[Setup]
AppId={{7C3D5A2E-8B41-4F6A-9E2D-4B7A1C9F0E31}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion} (Erken Erişim)
AppPublisher=Kargola
DefaultDirName={localappdata}\Programs\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\build\installer
OutputBaseFilename=Kargola-{#AppVersion}-ErkenErisim-Kurulum
SetupIconFile=kargola.ico
UninstallDisplayIcon={app}\kargola.ico
UninstallDisplayName={#AppName} (Erken Erişim)
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
InfoBeforeFile=erken_erisim.txt

[Languages]
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"

[Tasks]
Name: "desktopicon"; Description: "Masaüstüne kısayol oluştur"; GroupDescription: "Kısayollar:"

[Files]
Source: "..\build\windows\Kargola.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "kargola.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "erken_erisim.txt"; DestDir: "{app}"; DestName: "Erken Erisim.txt"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\Kargola.exe"; IconFilename: "{app}\kargola.ico"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\Kargola.exe"; IconFilename: "{app}\kargola.ico"; Tasks: desktopicon

[Run]
Filename: "{app}\Kargola.exe"; Description: "Kargola'yı başlat"; Flags: nowait postinstall skipifsilent
