; Makes one Setup file. Run build-app.ps1 -Installer, which first fills dist\app.
; test-setup.ps1 makes one of its own with /DTest, which shares nothing with the app that a person has installed.
#ifdef Test
  #define Id "7B0F4C52-61B5-4F0E-8C77-1D4B7A0E93F2"
  #define Name "Open Analysis Studio Test"
  #define Extension ".oasmodeltest"
  #define Kind "OpenAnalysisStudioTest.Models"
#else
  #define Id "2E0D6C0B-3B53-4B4E-9B1C-7C9D8C1B5A44"
  #define Name "Open Analysis Studio"
  #define Extension ".oasmodel"
  #define Kind "OpenAnalysisStudio.Models"
#endif

[Setup]
AppId={{{#Id}}
AppName={#Name}
AppVersion=0.11.1
AppPublisher=Rahul Raoniar
AppCopyright=Copyright (c) 2026 Rahul Raoniar
DefaultDirName={localappdata}\Programs\OpenAnalysisStudio
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19045
OutputDir=dist
OutputBaseFilename=OpenAnalysisStudioSetup
#ifdef Test
Compression=lzma2/fast
#else
Compression=lzma2/max
#endif
SolidCompression=yes
WizardStyle=modern
LicenseFile=..\LICENSE
DisableProgramGroupPage=yes
CloseApplications=yes
ChangesAssociations=yes
SetupIconFile=App\icon.ico
UninstallDisplayIcon={app}\app\OpenAnalysisStudio.exe

[Tasks]
Name: "desktopicon"; Description: "Put a shortcut on the desktop"

[InstallDelete]
; Files of an older version must not mix with the new ones. Data and results are never stored here.
Type: filesandordirs; Name: "{app}\app"

[Files]
Source: "dist\app\*"; DestDir: "{app}\app"; Flags: recursesubdirs ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion

; Saved models open in the app with a double-click.
[Registry]
Root: HKA; Subkey: "Software\Classes\{#Extension}"; ValueType: string; ValueData: "{#Kind}"; Flags: uninsdeletevalue uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Classes\{#Kind}"; ValueType: string; ValueData: "Open Analysis Studio Models"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\{#Kind}\DefaultIcon"; ValueType: string; ValueData: "{app}\app\OpenAnalysisStudio.exe,0"
Root: HKA; Subkey: "Software\Classes\{#Kind}\shell\open\command"; ValueType: string; ValueData: """{app}\app\OpenAnalysisStudio.exe"" ""%1"""
#ifndef Test
; Offers the app under "Open with" for data files. The program that opens them with a double-click stays the same.
Root: HKA; Subkey: "Software\Classes\Applications\OpenAnalysisStudio.exe"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#Name}"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Applications\OpenAnalysisStudio.exe\shell\open\command"; ValueType: string; ValueData: """{app}\app\OpenAnalysisStudio.exe"" ""%1"""
Root: HKA; Subkey: "Software\Classes\Applications\OpenAnalysisStudio.exe\SupportedTypes"; ValueType: string; ValueName: ".xlsx"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\Applications\OpenAnalysisStudio.exe\SupportedTypes"; ValueType: string; ValueName: ".csv"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\Applications\OpenAnalysisStudio.exe\SupportedTypes"; ValueType: string; ValueName: ".tsv"; ValueData: ""
#endif

[Icons]
Name: "{autoprograms}\{#Name}"; Filename: "{app}\app\OpenAnalysisStudio.exe"
Name: "{autodesktop}\{#Name}"; Filename: "{app}\app\OpenAnalysisStudio.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\app\OpenAnalysisStudio.exe"; Description: "Open Open Analysis Studio"; Flags: nowait postinstall skipifsilent
