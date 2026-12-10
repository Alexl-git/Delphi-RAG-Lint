unit DLT.T4fS10.CondSelectGuard;

/// <summary>Twin of run_cond_select_guard.ps1: the positive control of run_cond_select.ps1's manifest guard (lib\ManifestGuard.ps1, Get-ForeignManifestFindings). A planted engine folder carries a real-looking drag-lint.json whose paths lie outside the run folder: the guard must name them (G1), run_cond_select.ps1 must REFUSE with exit 2 before anything ran (G2, G3); four controls show the guard does not refuse always (C1-C4).</summary>
/// <remarks>Twin of run_cond_select_guard.ps1, check for check (I1, G1-G3, C1-C4). Get-ForeignManifestFindings is ported to Delphi (GuardFindings: `manifest where --json`, the DRAGLINT_MANIFEST / APPDATA rungs when the verb is absent, the file beside the exe; every path a checked manifest names outside the run folder is one finding). G2 and C4 spawn pwsh.exe on tests\autotest\run_cond_select.ps1 (the subject of the guard, as the runner does; needs PWSH-ALLOW). DRAGLINT_MANIFEST is saved and restored. The planted engine folder holds hard links (else copies) of the private engine's exe / dll / castlib and its rules, never its drag-lint.json.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cond_select_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10CondSelectGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CondSelectGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common;

const
  PlantedName = 'drag-lint.json.planted';
  ManifestName = 'drag-lint.json';

{ Test-Inside of ManifestGuard.ps1. }
function InsideRoot(const pPath, pBase, pRoot: string): Boolean;
begin
  var Buf: array[0..4095] of Char;
  var N: DWORD:= ExpandEnvironmentStrings(PChar(pPath), @Buf[0], Length(Buf));
  var X: string:= (if (N > 0) and (N <= DWORD(Length(Buf))) then string(PChar(@Buf[0])) else pPath);
  if X.Contains('$(') then Exit(False);
  try
    var Full: string:= (if TPath.IsPathRooted(X) then TPath.GetFullPath(X) else TPath.GetFullPath(TPath.Combine(pBase, X)));
    Full:= Full.TrimRight(['\']);
    Result:= SameText(Full, pRoot) or Full.StartsWith(pRoot + '\', True);
  except  // dl:ok bare-except@79dc -- REVIEWED 2026-12-09 DTEST4F: the runner reads the manifest inside a try/catch that turns any failure into a finding line; this port does the same
    Result:= False;
  end;
end;

function JStr(pObj: TJSONObject; const pKey: string): string;
begin
  var V: TJSONValue:= pObj.GetValue(pKey);
  Result:= (if (V <> nil) and (V is not TJSONNull) then V.Value else '');
end;

{ Get-ForeignManifestFindings -Exe pExe -WorkDir pWorkDir: one line per path a checked manifest names outside pWorkDir. }
function GuardFindings(const pExe, pWorkDir: string): TArray<string>;  // dl:ok cyclomatic-complexity@7443 -- REVIEWED 2026-12-09 DTEST4F: one transcribed runner script (one sequential setup, one recorded check per runner label); splitting it would separate the checks from the state they read
begin
  Result:= nil;
  var Root: string:= TPath.GetFullPath(pWorkDir).TrimRight(['\']);
  var Files: TList<string>:= TList<string>.Create;
  try
    var Resolved: Boolean:= False;
    var WhereJ: TJSONValue:= nil;
    try
      var W: TDLProcResult:= TDLProcess.Run(pExe, ['manifest', 'where', '--json'], '');
      WhereJ:= TJSONObject.ParseJSONValue(W.StdOut);
      if WhereJ is TJSONObject then
      begin
        var M: TJSONValue:= TJSONObject(WhereJ).GetValue('manifest');
        if (M is TJSONObject) then
        begin
          Resolved:= True;
          var Ex: TJSONValue:= TJSONObject(M).GetValue('exists');
          if (Ex is TJSONTrue) then Files.Add(JStr(TJSONObject(M), 'path'));
        end;
      end;
    finally
      WhereJ.Free;
    end;
    if not Resolved then
      begin
        var Cands: TArray<string>:= [GetEnvironmentVariable('DRAGLINT_MANIFEST'), TPath.Combine(TPath.Combine(GetEnvironmentVariable('APPDATA'), 'drag-lint'), ManifestName)];
        for var Cand: string in Cands do
          if (Cand <> '') and TFile.Exists(Cand) then Files.Add(Cand);
      end;
    var Beside: string:= TPath.Combine(ExtractFileDir(pExe), ManifestName);
    if TFile.Exists(Beside) and (Files.IndexOf(Beside) < 0) then
    begin
      var Dup: Boolean:= False;
      for var F0: string in Files do
        if SameText(F0, Beside) then Dup:= True;
      if not Dup then Files.Add(Beside);
    end;
    for var F: string in Files do
    begin
      var Mj: TJSONValue:= nil;
      try
        try
          Mj:= TJSONObject.ParseJSONValue(TFile.ReadAllText(F));
          if Mj = nil then raise EJSONException.Create('invalid JSON');
        except
          on E: Exception do
          begin
            Result:= Result + [F + ' :: cannot be read (' + E.Message + ') -- its sections cannot be checked'];
            Continue;
          end;
        end;
        if (Mj is not TJSONObject) then Continue;
        var Ix: TJSONValue:= TJSONObject(Mj).GetValue('indexes');
        if (Ix is not TJSONObject) then Continue;
        var Base: string:= ExtractFileDir(F);
        var Top: string:= JStr(TJSONObject(Ix), 'outDir');
        if (Top <> '') and not InsideRoot(Top, Base, Root) then Result:= Result + [F + ' :: indexes.outDir = ' + Top];
        var Secs: TJSONValue:= TJSONObject(Ix).GetValue('sections');
        if Secs is TJSONArray then
          for var S: TJSONValue in TJSONArray(Secs) do
          begin
            if (S is not TJSONObject) then Continue;
            var SO: TJSONObject:= TJSONObject(S);
            var N: string:= JStr(SO, 'name');
            var Db: string:= JStr(SO, 'db');
            var Od: string:= JStr(SO, 'outDir');
            if (Db <> '') and not InsideRoot(Db, Base, Root) then Result:= Result + [F + ' :: section ''' + N + ''' db = ' + Db];
            if (Od <> '') and not InsideRoot(Od, Base, Root) then Result:= Result + [F + ' :: section ''' + N + ''' outDir = ' + Od];
            if (Db = '') and (Od = '') and (Top = '') then
              Result:= Result + [F + ' :: section ''' + N + ''' names no db and no outDir (its DB lands in the engine''s default folder)'];
            var Inc: TJSONValue:= SO.GetValue('include');
            if Inc is TJSONArray then
            begin
              for var I: TJSONValue in TJSONArray(Inc) do
                if (I.Value <> '') and not InsideRoot(I.Value, Base, Root) then Result:= Result + [F + ' :: section ''' + N + ''' include = ' + I.Value];
            end
            else if (Inc <> nil) and (Inc is not TJSONNull) and (Inc.Value <> '') and not InsideRoot(Inc.Value, Base, Root) then
              Result:= Result + [F + ' :: section ''' + N + ''' include = ' + Inc.Value];
          end;
      finally
        Mj.Free;
      end;
    end;
  finally
    Files.Free;
  end;
end;

function JoinLines(const pL: TArray<string>): string;
begin
  Result:= string.Join(#10, pL);
end;

{ The runner's J: backslash doubled for a JSON string. }
function J(const pS: string): string;
begin
  Result:= pS.Replace('\', '\\');
end;

procedure PutAscii(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(pPath));
  TFile.WriteAllText(pPath, pText, TEncoding.ASCII);
end;

procedure TDLT4fS10CondSelectGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= GetEnvironmentVariable('DRAGLINT_MANIFEST');
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-csguard');
  try
    SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
    var Work: string:= Fx.Work;
    var Eng: string:= TPath.Combine(Work, 'engine');
    TDirectory.CreateDirectory(Eng);
    var SrcDir: string:= ExtractFileDir(TT3.Exe);
    for var F: string in TDirectory.GetFiles(SrcDir) do
    begin
      var Nm: string:= ExtractFileName(F);
      var Ext: string:= LowerCase(ExtractFileExt(Nm));
      if ((Ext = '.exe') or (Ext = '.dll') or (Ext = '.castlib')) and not Nm.ToLower.Contains('.bak') then
      begin
        var Dest: string:= TPath.Combine(Eng, Nm);
        if not CreateHardLink(PChar(Dest), PChar(F), nil) then TFile.Copy(F, Dest);
      end;
    end;
    var RulesSrc: string:= TPath.Combine(SrcDir, 'rules');
    if TDirectory.Exists(RulesSrc) then
      for var F: string in TDirectory.GetFiles(RulesSrc, '*', TSearchOption.soAllDirectories) do
      begin
        var Dst: string:= TPath.Combine(TPath.Combine(Eng, 'rules'), F.Substring(RulesSrc.Length + 1));
        TDirectory.CreateDirectory(ExtractFileDir(Dst));
        TFile.Copy(F, Dst, True);
      end;
    var PExe: string:= TPath.Combine(Eng, 'drag-lint.exe');
    var Manifest: string:= TPath.Combine(Eng, ManifestName);
    var Planted: string:= TPath.Combine(Eng, PlantedName);
    FRec.Add('I1 planted engine folder built without the source manifest', TFile.Exists(PExe) and not TFile.Exists(Manifest));

    var Fake: string:= TPath.Combine(Work, 'fake-real');
    var Run: string:= TPath.Combine(Work, 'cs');
    var FDb: string:= TPath.Combine(Fake, '_D-RAG\FakeOrm.sqlite');
    var FOut: string:= TPath.Combine(Fake, '.drag-lint');
    var FProj: string:= TPath.Combine(Fake, 'CLIENT\FakeOrm.dproj');
    PutAscii(Manifest, '{ "settings": { "conditionalCopies": "auto" },'#13#10 +
      '  "indexes": { "outDir": "' + J(FOut) + '", "sections": ['#13#10 +
      '    { "name": "Library", "source": "registry-libraries", "platforms": ["Win32"] },'#13#10 +
      '    { "name": "ORM3-FakeOrm", "include": ["' + J(FProj) + '"], "useIgnoreFiles": true, "libraryResolve": true },'#13#10 +
      '    { "name": "FakeTester", "db": "' + J(FDb) + '", "include": ["' + J(FProj) + '"] } ] } }'#13#10);
    var CondSelect: string:= TDLPaths.Repo('tests\autotest\run_cond_select.ps1');

    var Why: TArray<string>:= GuardFindings(PExe, Run);
    var Txt: string:= JoinLines(Why);
    FRec.Add('G1 the guard names the planted outDir, the section db and the include',
      (Length(Why) >= 3) and Txt.Contains('indexes.outDir = ' + FOut) and Txt.Contains('db = ' + FDb) and Txt.Contains('include = ' + FProj), Txt);  // dl:ok magic-literal@9fe1 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity

    var O: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', CondSelect, '-Exe', PExe, '-WorkDir', Run], Work);
    FRec.Add('G2 run_cond_select.ps1 REFUSES the planted engine: exit 2, says REFUSED and names the planted db',
      (O.ExitCode = 2) and O.Both.Contains('REFUSED') and O.Both.Contains(FDb), 'exit=' + IntToStr(O.ExitCode) + #10 + O.Both);
    FRec.Add('G3 it refused before anything ran: no run folder, no planted DB, no outDir',
      not TDirectory.Exists(Run) and not TFile.Exists(FDb) and not TDirectory.Exists(FOut),
      'run=' + BoolToStr(TDirectory.Exists(Run), True) + ' db=' + BoolToStr(TFile.Exists(FDb), True) + ' outDir=' + BoolToStr(TDirectory.Exists(FOut), True));

    // controls
    TFile.Move(Manifest, Planted);
    var Why0: TArray<string>:= GuardFindings(PExe, Run);
    FRec.Add('C1 no manifest beside the engine (none resolved): nothing to refuse', Length(Why0) = 0, JoinLines(Why0));

    PutAscii(Manifest, '{ "indexes": { "outDir": "' + J(TPath.Combine(Run, 'all')) + '", "sections": ['#13#10 +
      '    { "name": "ProjA", "include": ["' + J(TPath.Combine(Run, 'fx\ProjA.dproj')) + '"] },'#13#10 +
      '    { "name": "Lib", "db": "' + J(TPath.Combine(Run, 'lib.sqlite')) + '", "include": ["' + J(TPath.Combine(Run, 'fx\lib')) + '"] } ] } }'#13#10);
    var Why1: TArray<string>:= GuardFindings(PExe, Run);
    FRec.Add('C2 a manifest whose every path lies inside the run folder: nothing to refuse', Length(Why1) = 0, JoinLines(Why1));
    TFile.Delete(Manifest);

    SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(Planted));
    var Why2: TArray<string>:= GuardFindings(PExe, Run);
    SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
    FRec.Add('C3 DRAGLINT_MANIFEST naming the planted manifest (none beside the exe): the guard follows the engine and refuses',
      (Length(Why2) >= 3) and JoinLines(Why2).Contains('db = ' + FDb), JoinLines(Why2));  // dl:ok magic-literal@8fdc -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity

    var O4: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', CondSelect, '-Exe', PExe, '-WorkDir', Run], Work);
    var Sum: string:= TRegEx.Match(O4.Both, 'run_cond_select: \d+ passed, \d+ failed').Value;
    FRec.Add('C4 the same engine folder with no manifest: run_cond_select.ps1 is NOT refused and runs to its summary line',
      not O4.Both.Contains('REFUSED') and (Sum <> ''), 'summary=''' + Sum + '''' + #10 + O4.Both);
  finally
    SetEnvironmentVariable('DRAGLINT_MANIFEST', (if Saved = '' then nil else PChar(Saved)));
    Fx.Free;
  end;
end;

procedure TDLT4fS10CondSelectGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10CondSelectGuardTest.T1CondSelectGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CondSelectGuardCheck', ['I1 planted engine folder built without the source manifest', 'G1 the guard names the planted outDir, the section db and the include',
    'G2 run_cond_select.ps1 REFUSES the planted engine: exit 2, says REFUSED and names the planted db', 'G3 it refused before anything ran: no run folder, no planted DB, no outDir',
    'C1 no manifest beside the engine (none resolved): nothing to refuse', 'C2 a manifest whose every path lies inside the run folder: nothing to refuse',
    'C3 DRAGLINT_MANIFEST naming the planted manifest (none beside the exe): the guard follows the engine and refuses',
    'C4 the same engine folder with no manifest: run_cond_select.ps1 is NOT refused and runs to its summary line']);
  TDUnitX.RegisterTestFixture(TDLT4fS10CondSelectGuardTest);

end.
