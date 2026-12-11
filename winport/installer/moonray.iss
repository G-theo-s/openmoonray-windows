; Copyright 2026 theo-s | Gramoria
; SPDX-License-Identifier: Apache-2.0
;
; The Windows installer: MoonRay, for each supported Houdini version installed on the machine its Houdini
; package, and optionally MoonRay Tools. stage.ps1 lays the files out, writes version.iss, houdini.iss (from
; supported.json) and tools.iss, and compiles this script:  ISCC /DStage=<stage folder> moonray.iss

#ifndef Stage
  #error Run stage.ps1, which lays out the files and compiles this script
#endif
#define ProjectURL "https://github.com/G-theo-s/openmoonray-windows"
#include AddBackslash(Stage) + "version.iss"

[Setup]
; keep this id: a newer installer recognises the installed version by it and upgrades it in place
AppId={{5E2A59ED-013F-4907-A10A-1DD3EF748484}
AppName=MoonRay for Windows
AppVersion={#AppVersion}
AppVerName=MoonRay for Windows {#AppVersion}
AppPublisher=Gramoria
AppPublisherURL={#ProjectURL}
AppSupportURL={#ProjectURL}/issues
VersionInfoVersion={#AppVersion}
DefaultDirName={autopf}\MoonRay
DefaultGroupName=MoonRay
DisableProgramGroupPage=yes
LicenseFile={#Stage}\app\LICENSE
OutputBaseFilename=MoonRay-{#AppVersion}-windows-x64-setup
Compression=lzma2/ultra64
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.{#MinWindowsBuild}
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=commandline
WizardStyle=modern
UninstallDisplayName=MoonRay for Windows {#AppVersion}

[Messages]
WelcomeLabel2=This will install [name/ver] on your computer.%n%nMoonRay is DreamWorks Animation's open-source production renderer, a project of the Academy Software Foundation. This is an unofficial Windows port by Gramoria; it is not affiliated with or endorsed by DreamWorks Animation or the Academy Software Foundation.%n%nClose Houdini before continuing.

[Types]
Name: "full"; Description: "Full installation"
Name: "custom"; Description: "Custom installation"; Flags: iscustom

[Components]
Name: "core"; Description: "MoonRay: the renderer, its shaders and tools, Arras local sessions"; Types: full custom; Flags: fixed

[Tasks]
Name: "longpaths"; Description: "Enable long paths in Windows (recommended): scenes and textures in deeply nested folders then open"

[Files]
Source: "{#Stage}\app\*"; Excludes: "\houdini\*"; DestDir: "{app}"; Components: core; Flags: ignoreversion recursesubdirs createallsubdirs

[UninstallDelete]
; files Python and setup.bat may write after installation (__pycache__, shader descriptions)
Type: filesandordirs; Name: "{app}\python"
Type: filesandordirs; Name: "{app}\shader_json"

[Registry]
; left on at uninstall: other programs rely on it too
Root: HKLM; Subkey: "SYSTEM\CurrentControlSet\Control\FileSystem"; ValueType: dword; ValueName: "LongPathsEnabled"; ValueData: 1; Tasks: longpaths; Check: IsAdminInstallMode

[Icons]
Name: "{group}\MoonRay Command Prompt"; Filename: "{cmd}"; Parameters: "/k call ""{app}\scripts\setup.bat"""; WorkingDir: "{userdocs}"
Name: "{group}\MoonRay for Windows on GitHub"; Filename: "{#ProjectURL}"
Name: "{group}\Uninstall MoonRay for Windows"; Filename: "{uninstallexe}"

#include AddBackslash(Stage) + "houdini.iss"
#include AddBackslash(Stage) + "tools.iss"

[Code]
const
  PF_AVX2_INSTRUCTIONS_AVAILABLE = 40;
  PackageList = 'houdini\packages.txt';

function IsProcessorFeaturePresent(Feature: Cardinal): Boolean;
  external 'IsProcessorFeaturePresent@kernel32.dll stdcall';

{ 22.0.429 against 22.0.512: negative, zero or positive }
function CompareBuilds(A, B: String): Integer;
var
  NA, NB, PA, PB: Integer;
begin
  Result := 0;
  while (Result = 0) and ((A <> '') or (B <> '')) do begin
    PA := Pos('.', A); if PA = 0 then PA := Length(A) + 1;
    PB := Pos('.', B); if PB = 0 then PB := Length(B) + 1;
    NA := StrToIntDef(Copy(A, 1, PA - 1), 0);
    NB := StrToIntDef(Copy(B, 1, PB - 1), 0);
    Delete(A, 1, PA); Delete(B, 1, PB);
    Result := NA - NB;
  end;
end;

function MinBuild(Version: String): String;
var
  List, Item: String;
  P: Integer;
begin
  Result := '';
  List := HoudiniVersions + ';';
  while List <> '' do begin
    P := Pos(';', List);
    Item := Copy(List, 1, P - 1);
    Delete(List, 1, P);
    if Copy(Item, 1, Length(Version) + 1) = Version + '=' then
      Result := Copy(Item, Length(Version) + 2, MaxInt);
  end;
end;

{ the install folder of the newest installed Houdini build of this version that is supported, or '' }
function HoudiniFolder(Version: String): String;
var
  Keys: TArrayOfString;
  I: Integer;
  Build, Best, Folder: String;
begin
  Result := '';
  Best := '';
  if not RegGetSubkeyNames(HKLM64, 'SOFTWARE\Side Effects Software', Keys) then Exit;
  for I := 0 to GetArrayLength(Keys) - 1 do begin
    if Copy(Keys[I], 1, Length('Houdini ' + Version) + 1) <> 'Houdini ' + Version + '.' then Continue;
    Build := Copy(Keys[I], Length('Houdini ') + 1, MaxInt);
    if CompareBuilds(Build, MinBuild(Version)) < 0 then Continue;
    if (Best <> '') and (CompareBuilds(Build, Best) <= 0) then Continue;
    if RegQueryStringValue(HKLM64, 'SOFTWARE\Side Effects Software\' + Keys[I], 'InstallPath', Folder) and
       FileExists(AddBackslash(Folder) + 'bin\hython.exe') then begin
      Best := Build;
      Result := RemoveBackslash(Folder);
    end;
  end;
end;

function HoudiniFound(Version: String): Boolean;
begin
  Result := HoudiniFolder(Version) <> '';
end;

{ where Houdini reads packages for this version: HOUDINI_USER_PREF_DIR when set, else <HOME>\houdini<ver> }
function PackageFolder(Version: String): String;
var
  Prefs, Home: String;
begin
  Prefs := ExpandConstant('{param:HOUDINIPREFS|}');
  if Prefs = '' then Prefs := GetEnv('HOUDINI_USER_PREF_DIR');
  if Prefs <> '' then
    StringChangeEx(Prefs, '__HVER__', Version, True)
  else begin
    Home := GetEnv('HOME');
    if Home = '' then Home := ExpandConstant('{userdocs}');
    Prefs := AddBackslash(Home) + 'houdini' + Version;
  end;
  Result := AddBackslash(Prefs) + 'packages';
end;

function ReadText(Path: String; var Text: String): Boolean;
var
  Lines: TArrayOfString;
  I: Integer;
begin
  Result := LoadStringsFromFile(Path, Lines);
  Text := '';
  if Result then
    for I := 0 to GetArrayLength(Lines) - 1 do Text := Text + Lines[I] + #13#10;
end;

{ UTF-8 without a byte order mark, which Houdini's package reader does not accept }
function WriteText(Path, Text: String): Boolean;
var
  Lines: TArrayOfString;
begin
  if Copy(Text, Length(Text) - 1, 2) = #13#10 then SetLength(Text, Length(Text) - 2);
  SetArrayLength(Lines, 1);
  Lines[0] := Text;
  Result := SaveStringsToUTF8FileWithoutBOM(Path, Lines, False);
end;

function ForwardSlashes(Path: String): String;
begin
  Result := Path;
  StringChangeEx(Result, '\', '/', True);
end;

function InitializeSetup: Boolean;
begin
  Result := True;
  if not IsProcessorFeaturePresent(PF_AVX2_INSTRUCTIONS_AVAILABLE) then
    Result := SuppressibleMsgBox('This processor does not report AVX2, which MoonRay needs: it will not ' +
      'run on it.' + #13#10#13#10 + 'Install anyway?', mbError, MB_YESNO or MB_DEFBUTTON2, IDNO) = IDYES;
  if Result and not FileExists(ExpandConstant('{sys}\nvcuda.dll')) then
    SuppressibleMsgBox('No NVIDIA driver was found. MoonRay renders on the CPU; XPU mode and the OptiX denoiser ' +
      'need an NVIDIA GPU with driver 527.41 or later.', mbInformation, MB_OK, IDOK);
end;

{ Houdini versions that are not installed cannot be chosen }
procedure CurPageChanged(CurPageID: Integer);
var
  I, P: Integer;
  Version, Caption: String;
  Any: Boolean;
begin
  if CurPageID <> wpSelectComponents then Exit;
  Any := False;
  for I := 0 to WizardForm.ComponentsList.Items.Count - 1 do begin
    Caption := WizardForm.ComponentsList.ItemCaption[I];
    if Copy(Caption, 1, 8) <> 'Houdini ' then Continue;
    if Caption = 'Houdini integration' then Continue;
    P := Pos(' (', Caption);
    Version := Copy(Caption, 9, P - 9);
    if HoudiniFound(Version) then
      Any := True
    else begin
      WizardForm.ComponentsList.Checked[I] := False;
      WizardForm.ComponentsList.ItemEnabled[I] := False;
      WizardForm.ComponentsList.ItemSubItem[I] := 'not installed';
    end;
  end;
  if not Any then
    for I := 0 to WizardForm.ComponentsList.Items.Count - 1 do
      if WizardForm.ComponentsList.ItemCaption[I] = 'Houdini integration' then begin
        WizardForm.ComponentsList.Checked[I] := False;
        WizardForm.ComponentsList.ItemEnabled[I] := False;
      end;
end;

{ fills in the paths of each installed Houdini package and registers it with Houdini }
procedure RegisterHoudini;
var
  List, Item, Version, Layer, Folder, Package, Text, Old: String;
  Written: TArrayOfString;
  P: Integer;
begin
  SetArrayLength(Written, 0);
  List := HoudiniVersions + ';';
  while List <> '' do begin
    P := Pos(';', List);
    Item := Copy(List, 1, P - 1);
    Delete(List, 1, P);
    Version := Copy(Item, 1, Pos('=', Item) - 1);
    Layer := ExpandConstant('{app}\houdini\') + Version;
    Folder := HoudiniFolder(Version);
    if (Folder = '') or not FileExists(Layer + '\moonray.json.in') then Continue;

    if ReadText(Layer + '\bin\usd_mipmap_images.cmd', Text) then begin
      StringChangeEx(Text, '@HYTHON@', Folder + '\bin\hython.exe', True);
      WriteText(Layer + '\bin\usd_mipmap_images.cmd', Text);
    end;

    if not ReadText(Layer + '\moonray.json.in', Text) then Continue;
    StringChangeEx(Text, '@MOONRAY_ROOT@', ForwardSlashes(ExpandConstant('{app}')), True);
    StringChangeEx(Text, '@MOONRAY_HOUDINI@', ForwardSlashes(Layer), True);
    Package := PackageFolder(Version) + '\moonray.json';
    ForceDirectories(ExtractFileDir(Package));
    { another MoonRay's package there is kept aside, and put back at uninstall; this installation's own, from an
      earlier version, is replaced }
    if ReadText(Package, Old) and (Pos(ForwardSlashes(ExpandConstant('{app}')) + '/', Old) > 0) then
      DeleteFile(Package)
    else if FileExists(Package) then begin
      DeleteFile(Package + '.bak');
      RenameFile(Package, Package + '.bak');
    end;
    if WriteText(Package, Text) then begin
      SetArrayLength(Written, GetArrayLength(Written) + 1);
      Written[GetArrayLength(Written) - 1] := Package;
    end else
      SuppressibleMsgBox('Could not write the Houdini ' + Version + ' package to ' + Package + '.', mbError, MB_OK, IDOK);
  end;
  SaveStringsToFile(ExpandConstant('{app}\') + PackageList, Written, False);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then RegisterHoudini;
end;

{ removes the package files this installation wrote, if they still point at it }
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Written: TArrayOfString;
  Text: String;
  I: Integer;
begin
  if CurUninstallStep <> usUninstall then Exit;
  if not LoadStringsFromFile(ExpandConstant('{app}\') + PackageList, Written) then Exit;
  for I := 0 to GetArrayLength(Written) - 1 do begin
    if not ReadText(Written[I], Text) then Continue;
    if Pos(ForwardSlashes(ExpandConstant('{app}')) + '/', Text) = 0 then Continue;
    DeleteFile(Written[I]);
    if FileExists(Written[I] + '.bak') then RenameFile(Written[I] + '.bak', Written[I]);
  end;
  DeleteFile(ExpandConstant('{app}\') + PackageList);
end;
