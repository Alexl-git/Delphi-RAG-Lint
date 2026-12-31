unit DLT.T4fs19.VscodeExtInstalledGuard;

/// <summary>Twin of run_vscode_extension_installed_guard.ps1: the drag-lint VS Code extension must actually be INSTALLED, at the current version, in every VS Code profile, and every private engine copy of the extension must run the deployed engine's version.</summary>
/// <remarks>Twin of run_vscode_extension_installed_guard.ps1. Same 10 self-test checks on a fake VS Code tree (RED entry at a deleted 1.6.0 folder, GREEN, old-version folder, missing vsix, no-vsix SKIP, skip-not-vacuous, O15 engine copies with fake .cmd engines run through cmd.exe), then the same "Real machine" arm against the real VS Code user dir (read only, never edited) with the same SKIP conditions (no user dir; no built vsix in dist). The runner's -EngineExe is DLTESTER_ENGINE_EXE (the private engine); -UserDir / -ExtRoot / -DistDir are the optional env vars DLTESTER_VSCODE_USERDIR / DLTESTER_VSCODE_EXTROOT / DLTESTER_VSCODE_DISTDIR (same defaults as the runner), so a planted tree can be judged by runner and twin alike. The vsix / extensions.json / storage.json / package.json logic is ported natively (System.JSON, System.IOUtils); node is never run. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_vscode_extension_installed_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19VscodeInstalledTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the self-test and the real-machine arm once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19VscodeInstalledCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process;

const
  IdRed = 'RED: profile entry pointing at a deleted 1.6.0 folder is reported';
  IdGreen = 'GREEN: every profile at the current version passes';
  IdOld = 'existing folder of an OLD version still FAILs';
  IdVsixMissing = 'positive control: current-version vsix missing (an old one present) FAILs';
  IdSkip = 'SKIP: dist\ holding no vsix at all is not a failure';
  IdSkipNotVacuous = 'positive control: a vsix exists but the profile is not on it still FAILs';
  IdO15Red = 'O15 RED: a 1.49 private engine copy against a 1.50 deployed engine FAILs';
  IdO15Green = 'O15 GREEN: the NEWEST copy at the deployed version passes (older dir ignored)';
  IdO15Prof = 'O15 profile copies are checked too: stale DL-profile copy FAILs';
  IdO15Ctl = 'O15 positive control: an unrunnable deployed engine FAILs (never vacuous)';
  IdRealNoUser = 'Real machine: SKIP VS Code user dir not found -- VS Code is not installed here';
  IdRealNoVsix = 'Real machine: SKIP no built vsix in dist -- nothing to be installed';
  IdRealTree = 'dist vsix for the package.json version exists and every profile holds drag-lint of that version in an existing folder';
  IdRealEngine = 'every private engine copy runs the deployed engine''s version';
  PluginId = 'drag-lint.drag-lint';
  MinutesPerDay = 1440;

type
  /// <summary>Fails / Notes of one check pass (the runner's @{ Fails; Notes; Skipped }).</summary>
  TGuardRes = record
    Fails: TArray<string>;
    Notes: TArray<string>;
    Skipped: Boolean;
  end;

/// <summary>Text of a JSON member; empty when it is missing.</summary>
function JStr(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if V <> nil then
    Result:= V.Value;
end;

/// <summary>Items of a JSON document that is an array, or the one object of a single-object document (PowerShell's ForEach-Object flattening).</summary>
function JItems(pJ: TJSONValue): TArray<TJSONValue>;
begin
  Result:= nil;
  if pJ is TJSONArray then
  begin
    for var E: TJSONValue in TJSONArray(pJ) do
      Result:= Result + [E];
  end
  else if pJ <> nil then
    Result:= [pJ];
end;

/// <summary>The runner's Test-InstalledTree.</summary>
function TestInstalledTree(const pUserDir, pExtRoot, pDistDir, pVersion: string): TGuardRes;
begin
  Result.Fails:= nil;
  Result.Notes:= nil;
  Result.Skipped:= False;
  var Built: Integer:= 0;
  if TDirectory.Exists(pDistDir) then
    Built:= Length(TDirectory.GetFiles(pDistDir, 'drag-lint-*.vsix'));
  if Built = 0 then
  begin
    Result.Notes:= ['SKIP: no built vsix in ' + pDistDir];
    Result.Skipped:= True;
    Exit;
  end;
  var Vsix: string:= TPath.Combine(pDistDir, 'drag-lint-' + pVersion + '.vsix');
  if not TFile.Exists(Vsix) then
    Result.Fails:= Result.Fails + ['vsix missing: ' + Vsix];
  var Names: TList<string>:= TList<string>.Create;
  var Jsons: TList<string>:= TList<string>.Create;
  try
    Names.Add('(default)');
    Jsons.Add(TPath.Combine(pExtRoot, 'extensions.json'));
    var St: string:= TPath.Combine(pUserDir, 'globalStorage\storage.json');
    if TFile.Exists(St) then
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(St));
      try
        var Prof: TJSONValue:= nil;
        if J <> nil then
          Prof:= J.FindValue('userDataProfiles');
        for var P: TJSONValue in JItems(Prof) do
        begin
          var Loc: string:= JStr(P, 'location');
          var Id: string:= Loc.Substring(Loc.LastIndexOf('/') + 1);
          if Id <> '' then
          begin
            Names.Add(JStr(P, 'name'));
            Jsons.Add(TPath.Combine(pUserDir, 'profiles\' + Id + '\extensions.json'));
          end;
        end;
      finally
        J.Free;
      end;
    end;
    for var T: Integer:= 0 to Names.Count - 1 do
    begin
      if not TFile.Exists(Jsons[T]) then
      begin
        Result.Notes:= Result.Notes + [Names[T] + ': no extensions.json'];
        Continue;
      end;
      var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Jsons[T]));
      try
        var Entry: TJSONValue:= nil;
        for var E: TJSONValue in JItems(J) do
          if (Entry = nil) and (JStr(E, 'identifier.id') = PluginId) then
            Entry:= E;
        if Entry = nil then
        begin
          Result.Notes:= Result.Notes + [Names[T] + ': drag-lint not installed in this profile'];
          Continue;
        end;
        var Path: string:= JStr(Entry, 'location.path').TrimLeft(['/']);
        if not (TDirectory.Exists(Path) or TFile.Exists(Path)) then
          Result.Fails:= Result.Fails + [Format('%s: points at a missing folder %s (version %s)', [Names[T], Path, JStr(Entry, 'version')])]
        else if JStr(Entry, 'version') <> pVersion then
          Result.Fails:= Result.Fails + [Format('%s: installed %s, need %s', [Names[T], JStr(Entry, 'version'), pVersion])];
      finally
        J.Free;
      end;
    end;
  finally
    Names.Free;
    Jsons.Free;
  end;
end;

/// <summary>The runner's Get-EngineVersion: first output line of "exe --version", trimmed; empty when it cannot be run (a .cmd runs through cmd.exe as PowerShell's call operator does).</summary>
function EngineVersion(const pExe: string): string;
begin
  Result:= '';
  if not TFile.Exists(pExe) then
    Exit;
  try
    var R: TDLProcResult:= (if SameText(ExtractFileExt(pExe), '.cmd') then TDLProcess.Run('cmd.exe', ['/c', pExe, '--version']) else TDLProcess.Run(pExe, ['--version']));
    var Txt: string:= R.Both.Trim;
    var P: Integer:= Txt.IndexOfAny([#10, #13]);
    Result:= (if P < 0 then Txt else Txt.Substring(0, P)).Trim;
    // the engine may print '(loaded defaults from ...)' on stderr ahead of the version: prefer the 'drag-lint ' line
    for var L: string in Txt.Split([#10]) do
      if L.Trim.StartsWith('drag-lint ') then
      begin
        Result:= L.Trim;
        Break;
      end;
  except
    on Exception do
      Result:= '';
  end;
end;

/// <summary>The runner's Test-EngineCopies: the NEWEST private engine copy of the default user dir and of every profile must report the deployed engine's version.</summary>
function TestEngineCopies(const pUserDir, pDeployedExe: string; const pExeName: string = 'drag-lint.exe'): TGuardRes;
begin
  Result.Fails:= nil;
  Result.Notes:= nil;
  Result.Skipped:= False;
  var Want: string:= EngineVersion(pDeployedExe);
  if Want = '' then
  begin
    Result.Fails:= ['cannot run the deployed engine: ' + pDeployedExe];
    Exit;
  end;
  var Names: TList<string>:= TList<string>.Create;
  var Dirs: TList<string>:= TList<string>.Create;
  try
    Names.Add('(default)');
    Dirs.Add(TPath.Combine(pUserDir, 'globalStorage\drag-lint.drag-lint\engine'));
    var ProfDir: string:= TPath.Combine(pUserDir, 'profiles');
    if TDirectory.Exists(ProfDir) then
      for var D: string in TDirectory.GetDirectories(ProfDir) do
      begin
        Names.Add(ExtractFileName(D));
        Dirs.Add(TPath.Combine(D, 'globalStorage\drag-lint.drag-lint\engine'));
      end;
    for var R: Integer:= 0 to Names.Count - 1 do
    begin
      if not TDirectory.Exists(Dirs[R]) then
        Continue;
      var Newest: string:= '';
      var NewestAt: TDateTime:= 0;
      for var D: string in TDirectory.GetDirectories(Dirs[R]) do
      begin
        var Exe: string:= TPath.Combine(D, pExeName);
        if TFile.Exists(Exe) and ((Newest = '') or (TFile.GetLastWriteTime(Exe) > NewestAt)) then
        begin
          Newest:= Exe;
          NewestAt:= TFile.GetLastWriteTime(Exe);
        end;
      end;
      if Newest = '' then
      begin
        Result.Notes:= Result.Notes + [Names[R] + ': no engine copy yet'];
        Continue;
      end;
      var Have: string:= EngineVersion(Newest);
      if Have <> Want then
        Result.Fails:= Result.Fails + [Format('%s: private engine copy is ''%s'', deployed engine is ''%s'' -- reload the VS Code window or run ''drag-lint: Update Engine Copy Now'' (%s)', [Names[R], Have, Want, Newest])];
    end;
  finally
    Names.Free;
    Dirs.Free;
  end;
end;

/// <summary>Joins strings with a semicolon, the runner's ($r.Fails -join ';').</summary>
function Semi(const pItems: TArray<string>): string;
begin
  Result:= string.Join(';', pItems);
end;

/// <summary>Writes the runner's fake extensions.json entry (id, version, location of the version's folder).</summary>
procedure WriteEntry(pFx: TC4Fx; const pFile, pExtDir, pVer: string);
begin
  var Xp: string:= pExtDir.Replace('\', '/');
  pFx.Put(pFile, '[{"identifier":{"id":"drag-lint.drag-lint"},"version":"' + pVer + '","location":{"path":"/' + Xp + '/drag-lint.drag-lint-' + pVer + '"}}]');
end;

/// <summary>Creates a fake .cmd engine that prints a version line.</summary>
procedure NewFakeEngine(pFx: TC4Fx; const pDir, pVer: string; pAgeMinutes: Integer);
begin
  pFx.Put(pDir + '\drag-lint.cmd', '@echo drag-lint ' + pVer + #13#10);
  TFile.SetLastWriteTime(pFx.P(pDir + '\drag-lint.cmd'), Now - pAgeMinutes / MinutesPerDay);
end;

/// <summary>The engine the extension copies from: third_party\dll-win64 of the MAIN work tree, as the retired runner took it. A version
/// built in a lane work tree is not deployed yet, and no extension can have a copy of it. Without a deployed file: the engine under test.</summary>
/// <remarks>Reads the .git file of a linked work tree (gitdir: main\.git\worktrees\name); the battery's PATH has no git.</remarks>
function DeployedEngine: string;
const
  KEY = 'gitdir:';
  LINKED = '/.git/worktrees/';
begin
  var Main: string:= TDLPaths.Repo('');
  var Link: string:= TDLPaths.Repo('.git');
  if TFile.Exists(Link) then
  begin
    var Dir: string:= TFile.ReadAllText(Link).Replace(KEY, '').Trim.Replace('\', '/');
    var At: Integer:= Dir.IndexOf(LINKED);
    if At > 0 then
      Main:= Dir.Substring(0, At).Replace('/', '\');
  end;
  Result:= TPath.Combine(Main, 'third_party\dll-win64\drag-lint.exe');
  if not TFile.Exists(Result) then
    Result:= TDLPaths.EngineExe;
end;

procedure TDLT4fs19VscodeInstalledTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Pkg: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('editors\vscode\drag-lint\package.json')));
  var Ver: string;
  try
    Ver:= JStr(Pkg, 'version');
  finally
    Pkg.Free;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19-vsixguard');
  try
    // Self-test on a fake VS Code tree (RED / GREEN / missing-vsix controls)
    var U: string:= Fx.P('User');
    var X: string:= Fx.P('ext');
    var D: string:= Fx.P('dist');
    TDirectory.CreateDirectory(U + '\globalStorage');
    TDirectory.CreateDirectory(U + '\profiles\abc123');
    TDirectory.CreateDirectory(X + '\drag-lint.drag-lint-' + Ver);
    TDirectory.CreateDirectory(D);
    Fx.Put('User\globalStorage\storage.json', '{"userDataProfiles":[{"location":"abc123","name":"DL"}]}');
    Fx.Put('dist\drag-lint-' + Ver + '.vsix', 'x');
    WriteEntry(Fx, 'ext\extensions.json', X, Ver);
    WriteEntry(Fx, 'User\profiles\abc123\extensions.json', X, '1.6.0');  // the 2026-11-11 state: folder 1.6.0 was deleted
    var R: TGuardRes:= TestInstalledTree(U, X, D, Ver);
    FRec.Add(IdRed, Semi(R.Fails).Contains('DL: points at a missing folder'), Semi(R.Fails));
    WriteEntry(Fx, 'User\profiles\abc123\extensions.json', X, Ver);
    R:= TestInstalledTree(U, X, D, Ver);
    FRec.Add(IdGreen, Length(R.Fails) = 0, Semi(R.Fails));
    WriteEntry(Fx, 'User\profiles\abc123\extensions.json', X, '1.6.0');
    TDirectory.CreateDirectory(X + '\drag-lint.drag-lint-1.6.0');
    R:= TestInstalledTree(U, X, D, Ver);
    FRec.Add(IdOld, Semi(R.Fails).Contains('installed 1.6.0, need'), Semi(R.Fails));
    WriteEntry(Fx, 'User\profiles\abc123\extensions.json', X, Ver);
    // a vsix of ANOTHER version is still a built vsix: the current one missing is a FAIL
    Fx.Put('dist\drag-lint-1.6.0.vsix', 'x');
    TFile.Delete(D + '\drag-lint-' + Ver + '.vsix');
    R:= TestInstalledTree(U, X, D, Ver);
    FRec.Add(IdVsixMissing, Semi(R.Fails).Contains('vsix missing'), Semi(R.Fails));
    // dist\ with no vsix at all SKIPs, even though the DL profile still holds the stale 1.6.0 entry
    TFile.Delete(D + '\drag-lint-1.6.0.vsix');
    WriteEntry(Fx, 'User\profiles\abc123\extensions.json', X, '1.6.0');
    R:= TestInstalledTree(U, X, D, Ver);
    FRec.Add(IdSkip, R.Skipped and (Length(R.Fails) = 0), Semi(R.Fails));
    // ... and the same stale profile with a built vsix present still FAILs (the skip is not vacuous)
    Fx.Put('dist\drag-lint-' + Ver + '.vsix', 'x');
    TDirectory.Delete(X + '\drag-lint.drag-lint-1.6.0', True);
    R:= TestInstalledTree(U, X, D, Ver);
    FRec.Add(IdSkipNotVacuous, (not R.Skipped) and Semi(R.Fails).Contains('DL: points at a missing folder'), Semi(R.Fails));

    // O15 controls: fake engines are .cmd files that print a version line.
    var Dep: string:= Fx.P('deployed');
    NewFakeEngine(Fx, 'deployed', '1.50.0-alpha', 0);
    var Eng: string:= 'User\globalStorage\drag-lint.drag-lint\engine';
    NewFakeEngine(Fx, Eng + '\b111-1', '1.49.0-alpha', 60);
    var E: TGuardRes:= TestEngineCopies(U, Dep + '\drag-lint.cmd', 'drag-lint.cmd');
    FRec.Add(IdO15Red, TRegEx.IsMatch(Semi(E.Fails), '''drag-lint 1\.49\.0-alpha''.*''drag-lint 1\.50\.0-alpha'''), Semi(E.Fails));
    NewFakeEngine(Fx, Eng + '\b222-2', '1.50.0-alpha', 30);
    E:= TestEngineCopies(U, Dep + '\drag-lint.cmd', 'drag-lint.cmd');
    FRec.Add(IdO15Green, Length(E.Fails) = 0, Semi(E.Fails));
    NewFakeEngine(Fx, 'User\profiles\abc123\globalStorage\drag-lint.drag-lint\engine\b333-3', '1.49.0-alpha', 0);
    E:= TestEngineCopies(U, Dep + '\drag-lint.cmd', 'drag-lint.cmd');
    FRec.Add(IdO15Prof, Semi(E.Fails).Contains('abc123: private engine copy'), Semi(E.Fails));
    E:= TestEngineCopies(U, Fx.P('nope') + '\drag-lint.cmd', 'drag-lint.cmd');
    FRec.Add(IdO15Ctl, Length(E.Fails) = 1, Semi(E.Fails));
  finally
    Fx.Free;
  end;

  // Real machine (read only)
  // The runner's -UserDir / -ExtRoot / -DistDir: DLTESTER_VSCODE_USERDIR / _EXTROOT / _DISTDIR, so the arm can be driven over a planted scratch tree.
  var RealUser: string:= GetEnvironmentVariable('DLTESTER_VSCODE_USERDIR');
  if RealUser = '' then
    RealUser:= TPath.Combine(GetEnvironmentVariable('APPDATA'), 'Code\User');
  var RealExt: string:= GetEnvironmentVariable('DLTESTER_VSCODE_EXTROOT');
  if RealExt = '' then
    RealExt:= TPath.Combine(GetEnvironmentVariable('USERPROFILE'), '.vscode\extensions');
  var RealDist: string:= GetEnvironmentVariable('DLTESTER_VSCODE_DISTDIR');
  if RealDist = '' then
    RealDist:= TDLPaths.Repo('dist');
  if not TDirectory.Exists(RealUser) then  // dl:ok negated-condition-with-else@6f88 -- REVIEWED 2026-12-09 DTEST4F: the no-user-dir SKIP arm first mirrors the runner's if (-not (Test-Path)) order
  begin
    FRec.Add(IdRealNoUser, True, 'SKIP: ' + RealUser);
    FRec.Add(IdRealNoVsix, True, 'arm not taken (no user dir)');
    FRec.Add(IdRealTree, True, 'arm not taken (no user dir)');
    FRec.Add(IdRealEngine, True, 'arm not taken (no user dir)');
  end
  else
  begin
    FRec.Add(IdRealNoUser, True, 'arm not taken (user dir present)');
    var R: TGuardRes:= TestInstalledTree(RealUser, RealExt, RealDist, Ver);
    if R.Skipped then
    begin
      FRec.Add(IdRealNoVsix, True, 'SKIP: no built vsix in ' + RealDist);
      FRec.Add(IdRealTree, True, 'arm not taken (no built vsix)');
    end
    else
    begin
      FRec.Add(IdRealNoVsix, True, 'arm not taken (vsix built)');
      FRec.Add(IdRealTree, Length(R.Fails) = 0, Semi(R.Fails));
    end;
    var E: TGuardRes:= TestEngineCopies(RealUser, DeployedEngine);
    FRec.Add(IdRealEngine, Length(E.Fails) = 0, string.Join('; ', E.Fails));
  end;
end;

procedure TDLT4fs19VscodeInstalledTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19VscodeInstalledTest.T1S19VscodeInstalledCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S19VscodeInstalledCheck', [IdRed, IdGreen, IdOld, IdVsixMissing, IdSkip, IdSkipNotVacuous, IdO15Red, IdO15Green,
    IdO15Prof, IdO15Ctl, IdRealNoUser, IdRealNoVsix, IdRealTree, IdRealEngine]);
  TDUnitX.RegisterTestFixture(TDLT4fs19VscodeInstalledTest);

end.
