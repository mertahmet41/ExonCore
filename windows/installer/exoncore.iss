#define MyAppName "ExonCore"
#define MyAppVersion "0.2.17"
#define MyAppPublisher "ExonCore"
#define MyAppURL "https://github.com/mertahmet41/ExonCore"
#define MyAppExeName "exoncore.exe"

[Setup]
AppId={{8E92D6F4-4B7A-4A9E-9F11-62B0C7E91201}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
LicenseFile=..\..\LICENSE
OutputDir=..\..\dist
OutputBaseFilename=exoncore-windows-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent

Filename: "{app}\{#MyAppExeName}"; Flags: nowait skipifnotsilent; Check: RestartAfterUpdate

[Code]
var
  ClosedLegacyApp: Boolean;

function RestartAfterUpdate: Boolean;
begin
  Result := ClosedLegacyApp or (ExpandConstant('{param:EXONUPDATE|0}') = '1');
end;

function MainWindow(ClassName, WindowName: String): HWND;
  external 'FindWindowW@user32.dll stdcall';
function WindowPID(Wnd: HWND; var ProcessID: Cardinal): Cardinal;
  external 'GetWindowThreadProcessId@user32.dll stdcall';
function ProcessHandle(Access: Cardinal; Inherit: Integer; ID: Cardinal): THandle;
  external 'OpenProcess@kernel32.dll stdcall';
function ProcessPath(Handle: THandle; Flags: Cardinal; Buffer: String; var Count: Cardinal): Integer;
  external 'QueryFullProcessImageNameW@kernel32.dll stdcall';
function WaitProcess(Handle: THandle; Milliseconds: Cardinal): Cardinal;
  external 'WaitForSingleObject@kernel32.dll stdcall';
function ReleaseHandle(Handle: THandle): Integer;
  external 'CloseHandle@kernel32.dll stdcall';

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Wnd: HWND;
  Proc: THandle;
  ProcessID, Count: Cardinal;
  Buffer: String;
begin
  Result := '';
  if not WizardSilent then Exit;
  Wnd := MainWindow('FLUTTER_RUNNER_WIN32_WINDOW', 'ExonCore');
  if Wnd = 0 then Exit;
  if WindowPID(Wnd, ProcessID) = 0 then Exit;
  Proc := ProcessHandle($101000, 0, ProcessID);
  if Proc = 0 then Exit;
  try
    Count := 32768;
    SetLength(Buffer, Count);
    if ProcessPath(Proc, 0, Buffer, Count) = 0 then Exit;
    SetLength(Buffer, Count);
    if CompareText(Buffer, ExpandConstant('{app}\{#MyAppExeName}')) <> 0 then Exit;
    // Old updaters start silent setup while Flutter still holds loaded DLLs.
    PostMessage(Wnd, $0010, 0, 0);
    if WaitProcess(Proc, 30000) <> 0 then
      Result := 'ExonCore hala acik. Uygulamayi kapatip yeniden deneyin.'
    else
      ClosedLegacyApp := True;
  finally
    ReleaseHandle(Proc);
  end;
end;
