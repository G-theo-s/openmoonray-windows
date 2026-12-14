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

[InstallDelete]
; an upgrade starts from empty folders, so no file of the earlier version stays behind. The folders people add
; their own files to (shaders, scripts, sessions) are not among them
Type: filesandordirs; Name: "{app}\bin"; Check: IsUpgrade
Type: filesandordirs; Name: "{app}\include"; Check: IsUpgrade
Type: filesandordirs; Name: "{app}\lib"; Check: IsUpgrade
Type: filesandordirs; Name: "{app}\licenses"; Check: IsUpgrade
Type: filesandordirs; Name: "{app}\plugin"; Check: IsUpgrade
Type: filesandordirs; Name: "{app}\python"; Check: IsUpgrade
Type: filesandordirs; Name: "{app}\shader_json"; Check: IsUpgrade
Type: filesandordirs; Name: "{app}\standalone"; Check: IsUpgrade
; left by an installation that did not finish
Type: files; Name: "{app}\is-*.tmp"; Check: IsUpgrade

[Files]
Source: "{#Stage}\app\*"; Excludes: "\houdini\*"; DestDir: "{app}"; Components: core; Flags: ignoreversion recursesubdirs createallsubdirs

[InstallDelete]
; Linux and macOS scripts that releases 1 to 3 installed
Type: files; Name: "{app}\scripts\setup.sh"; Check: IsUpgrade
Type: files; Name: "{app}\scripts\Rocky9\setupHoudini.sh"; Check: IsUpgrade
Type: files; Name: "{app}\scripts\macOS\setupHoudini.sh"; Check: IsUpgrade
Type: dirifempty; Name: "{app}\scripts\Rocky9"; Check: IsUpgrade
Type: dirifempty; Name: "{app}\scripts\macOS"; Check: IsUpgrade

[UninstallDelete]
; files written after installation: Python's __pycache__, the shader descriptions of setup.bat, the Houdini packages
Type: filesandordirs; Name: "{app}\houdini"
Type: filesandordirs; Name: "{app}\lib"
Type: filesandordirs; Name: "{app}\plugin"
Type: filesandordirs; Name: "{app}\python"
Type: filesandordirs; Name: "{app}\shader_json"
Type: filesandordirs; Name: "{app}\standalone"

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
  OtherAccount = 7;
  { folders that an upgrade or the uninstaller deletes }
  ProgramFolders = 'bin;include;lib;licenses;plugin;python;shader_json;standalone;houdini;';

var
  Upgrade: Boolean;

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

{ decided before any file changes: the folder holds an earlier version of this program, not just any files }
function IsUpgrade: Boolean;
begin
  Result := Upgrade;
end;

function HoldsThisProgram(Folder: String): Boolean;
begin
  Result := FileExists(AddBackslash(Folder) + 'unins000.exe') and FileExists(AddBackslash(Folder) + 'THIRD-PARTY-WINDOWS.md');
end;

function IsEmpty(Folder: String): Boolean;
var
  Found: TFindRec;
begin
  Result := True;
  if not FindFirst(AddBackslash(Folder) + '*', Found) then Exit;
  try
    repeat
      if (Found.Name <> '.') and (Found.Name <> '..') then Result := False;
    until not Result or not FindNext(Found);
  finally
    FindClose(Found);
  end;
end;

{ why MoonRay cannot go in this folder, or '' }
function FolderError(Folder: String): String;
var
  List, Name: String;
  P: Integer;
begin
  Result := '';
  if HoldsThisProgram(Folder) then Exit;
  List := ProgramFolders;
  while (List <> '') and (Result = '') do begin
    P := Pos(';', List);
    Name := AddBackslash(Folder) + Copy(List, 1, P - 1);
    Delete(List, 1, P);
    if not IsEmpty(Name) then
      Result := Name + ' already holds other files, which an upgrade or the uninstaller would delete. ' +
        'Choose another folder for MoonRay.';
  end;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  Error: String;
begin
  Result := True;
  if CurPageID <> wpSelectDir then Exit;
  Error := FolderError(WizardDirValue);
  Result := Error = '';
  if not Result then SuppressibleMsgBox(Error, mbError, MB_OK, IDOK);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := FolderError(ExpandConstant('{app}'));
  Upgrade := HoldsThisProgram(ExpandConstant('{app}'));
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

{ removes a package file this installation wrote, if it still points at it, and puts back the one it replaced }
procedure RemovePackage(Package: String);
var
  Text: String;
begin
  if not ReadText(Package, Text) then Exit;
  if Pos(ForwardSlashes(ExpandConstant('{app}')) + '/', Text) = 0 then Exit;
  DeleteFile(Package);
  if FileExists(Package + '.bak') then RenameFile(Package + '.bak', Package);
end;

function Contains(Items: TArrayOfString; Item: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to GetArrayLength(Items) - 1 do
    if CompareText(Items[I], Item) = 0 then Result := True;
end;

{ whether Setup was given the password of an administrator other than the person who started it }
function RunsAsOtherAccount: Boolean;
var
  Code: Integer;
begin
  Result := IsAdminInstallMode and ExecAsOriginalUser(ExpandConstant('{cmd}'), '/c if /i not "%USERNAME%"=="' +
    GetUserNameString + '" exit ' + IntToStr(OtherAccount), '', SW_HIDE, ewWaitUntilTerminated, Code) and (Code = OtherAccount);
end;

{ fills in the paths of each installed Houdini package and registers it with Houdini }
procedure RegisterHoudini;
var
  List, Item, Version, Layer, Folder, Package, Text, Old: String;
  Written, Before: TArrayOfString;
  I, P: Integer;
begin
  SetArrayLength(Written, 0);
  if not LoadStringsFromFile(ExpandConstant('{app}\') + PackageList, Before) then SetArrayLength(Before, 0);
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
    WriteText(Layer + '\moonray.json', Text); { for the other accounts of this computer to copy }
    Package := PackageFolder(Version) + '\moonray.json';
    ForceDirectories(ExtractFileDir(Package));
    { another MoonRay's package there is kept aside, and put back at uninstall; this installation's own, from an
      earlier version, is replaced }
    if ReadText(Package, Old) and (Pos(ForwardSlashes(ExpandConstant('{app}')) + '/', Old) > 0) then
      DeleteFile(Package)
    else if FileExists(Package + '.bak') then
      DeleteFile(Package) { the one kept aside first is the one to put back }
    else if FileExists(Package) then
      RenameFile(Package, Package + '.bak');
    if WriteText(Package, Text) then begin
      SetArrayLength(Written, GetArrayLength(Written) + 1);
      Written[GetArrayLength(Written) - 1] := Package;
    end else
      SuppressibleMsgBox('Could not write the Houdini ' + Version + ' package to ' + Package + '.', mbError, MB_OK, IDOK);
  end;
  { a Houdini version that is no longer selected }
  for I := 0 to GetArrayLength(Before) - 1 do
    if not Contains(Written, Before[I]) then RemovePackage(Before[I]);
  SaveStringsToUTF8FileWithoutBOM(ExpandConstant('{app}\') + PackageList, Written, False);
  if (GetArrayLength(Written) > 0) and RunsAsOtherAccount then
    SuppressibleMsgBox('MoonRay was registered with Houdini for the account ' + GetUserNameString +
      ', which Setup ran as.' + #13#10#13#10 + 'To use it from another account, copy moonray.json from ' + ExpandConstant('{app}\houdini\<version>') +
      ' to the folder houdini<version>\packages in that account''s Documents.', mbInformation, MB_OK, IDOK);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then RegisterHoudini;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Written: TArrayOfString;
  I: Integer;
begin
  if CurUninstallStep <> usUninstall then Exit;
  if not LoadStringsFromFile(ExpandConstant('{app}\') + PackageList, Written) then Exit;
  for I := 0 to GetArrayLength(Written) - 1 do RemovePackage(Written[I]);
  DeleteFile(ExpandConstant('{app}\') + PackageList);
end;
