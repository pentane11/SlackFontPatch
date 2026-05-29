; SlackFontPatch — Inno Setup installer script
; Build with:
;   "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /Q installer/SlackFontPatch.iss
;
; Inputs (defined via /D on the command line, or fall back to defaults):
;   AppVersion   — semantic version, e.g. 0.6.0
;   SourceDir    — directory containing Apply-SlackFonts.exe etc. (default: build/output)

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

#ifndef SourceDir
  #define SourceDir "..\build\output"
#endif

[Setup]
AppId={{9F0A04B6-8B0D-4E22-9B6A-2A1F9C7E8F11}}
AppName=SlackFontPatch
AppVersion={#AppVersion}
AppPublisher=SlackFontPatch contributors
AppPublisherURL=https://github.com/maedayoshiaki/SlackFontPatch
AppSupportURL=https://github.com/maedayoshiaki/SlackFontPatch/issues
AppUpdatesURL=https://github.com/maedayoshiaki/SlackFontPatch/releases
DefaultDirName={localappdata}\Programs\SlackFontPatch
DefaultGroupName=SlackFontPatch
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\Apply-SlackFonts.exe
OutputDir=..\build\output
OutputBaseFilename=SlackFontPatch-{#AppVersion}-Windows-Setup
Compression=lzma2/ultra
SolidCompression=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
LicenseFile=..\LICENSE
WizardStyle=modern

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "ja"; MessagesFile: "compiler:Languages\Japanese.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\Apply-SlackFonts.exe";    DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\Restore-SlackFonts.exe";  DestDir: "{app}"; Flags: ignoreversion
Source: "..\README.md";    DestDir: "{app}"; Flags: ignoreversion
Source: "..\README.ja.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE";      DestDir: "{app}"; Flags: ignoreversion
Source: "..\CHANGELOG.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\docs\*";       DestDir: "{app}\docs"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Apply SlackFontPatch";        Filename: "{app}\Apply-SlackFonts.exe"
Name: "{group}\Restore Slack fonts";         Filename: "{app}\Restore-SlackFonts.exe"
Name: "{group}\Documentation (English)";     Filename: "{app}\README.md"
Name: "{group}\Documentation (Japanese)";    Filename: "{app}\README.ja.md"
Name: "{group}\{cm:UninstallProgram,SlackFontPatch}"; Filename: "{uninstallexe}"
Name: "{userdesktop}\SlackFontPatch";        Filename: "{app}\Apply-SlackFonts.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\Apply-SlackFonts.exe"; Description: "Run SlackFontPatch now"; Flags: nowait postinstall skipifsilent unchecked
