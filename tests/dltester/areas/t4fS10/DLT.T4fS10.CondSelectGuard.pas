unit DLT.T4fS10.CondSelectGuard;

/// <summary>Twin of run_cond_select_guard.ps1: the positive control of the cond-select script's manifest guard (CondSelectGuardFindings in DLT.T4fS10.CondSelect, the port of lib\ManifestGuard.ps1 Get-ForeignManifestFindings). A planted engine folder carries a real-looking drag-lint.json whose paths lie outside the run folder: the guard must name them (G1), the script (RunCondSelectScript, the body of the retired run_cond_select.ps1) must REFUSE with code 2 before anything ran (G2, G3); four controls show the guard does not refuse always (C1-C4).</summary>
/// <remarks>Twin of run_cond_select_guard.ps1, check for check (I1, G1-G3, C1-C4). The check ids keep the runner's text; `run_cond_select.ps1` in them now names its Delphi body RunCondSelectScript (2.2 PSF22C2: both runners and lib\ManifestGuard.ps1 retired; no pwsh child any more). G2 and C4 call RunCondSelectScript on the planted engine exactly as the runner spawned run_cond_select.ps1 -Exe <planted> -WorkDir <run>; C4 runs the whole 32-check script there (its verdicts are thrown away, only the summary line is asserted). DRAGLINT_MANIFEST is saved and restored. The planted engine folder holds hard links (else copies) of the private engine's exe / dll / castlib and its rules, never its drag-lint.json.</remarks>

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
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4fS10.CondSelect;

const
  PlantedName = 'drag-lint.json.planted';
  ScriptRefused = 2;
  ManifestName = 'drag-lint.json';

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

    var Why: TArray<string>:= CondSelectGuardFindings(PExe, Run);
    var Txt: string:= JoinLines(Why);
    FRec.Add('G1 the guard names the planted outDir, the section db and the include',
      (Length(Why) >= 3) and Txt.Contains('indexes.outDir = ' + FOut) and Txt.Contains('db = ' + FDb) and Txt.Contains('include = ' + FProj), Txt);  // dl:ok magic-literal@9fe1 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity

    var Rec2: TC4Rec:= TC4Rec.Create;
    var O: TCondSelectOutcome;
    try
      O:= RunCondSelectScript(PExe, Run, Rec2);
    finally
      Rec2.Free;
    end;
    FRec.Add('G2 run_cond_select.ps1 REFUSES the planted engine: exit 2, says REFUSED and names the planted db',
      (O.Code = ScriptRefused) and O.Text.Contains('REFUSED') and O.Text.Contains(FDb), 'exit=' + IntToStr(O.Code) + #10 + O.Text);
    FRec.Add('G3 it refused before anything ran: no run folder, no planted DB, no outDir',
      not TDirectory.Exists(Run) and not TFile.Exists(FDb) and not TDirectory.Exists(FOut),
      'run=' + BoolToStr(TDirectory.Exists(Run), True) + ' db=' + BoolToStr(TFile.Exists(FDb), True) + ' outDir=' + BoolToStr(TDirectory.Exists(FOut), True));

    // controls
    TFile.Move(Manifest, Planted);
    var Why0: TArray<string>:= CondSelectGuardFindings(PExe, Run);
    FRec.Add('C1 no manifest beside the engine (none resolved): nothing to refuse', Length(Why0) = 0, JoinLines(Why0));

    PutAscii(Manifest, '{ "indexes": { "outDir": "' + J(TPath.Combine(Run, 'all')) + '", "sections": ['#13#10 +
      '    { "name": "ProjA", "include": ["' + J(TPath.Combine(Run, 'fx\ProjA.dproj')) + '"] },'#13#10 +
      '    { "name": "Lib", "db": "' + J(TPath.Combine(Run, 'lib.sqlite')) + '", "include": ["' + J(TPath.Combine(Run, 'fx\lib')) + '"] } ] } }'#13#10);
    var Why1: TArray<string>:= CondSelectGuardFindings(PExe, Run);
    FRec.Add('C2 a manifest whose every path lies inside the run folder: nothing to refuse', Length(Why1) = 0, JoinLines(Why1));
    TFile.Delete(Manifest);

    SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(Planted));
    var Why2: TArray<string>:= CondSelectGuardFindings(PExe, Run);
    SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
    FRec.Add('C3 DRAGLINT_MANIFEST naming the planted manifest (none beside the exe): the guard follows the engine and refuses',
      (Length(Why2) >= 3) and JoinLines(Why2).Contains('db = ' + FDb), JoinLines(Why2));  // dl:ok magic-literal@8fdc -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity

    var Rec4: TC4Rec:= TC4Rec.Create;
    var O4: TCondSelectOutcome;
    try
      O4:= RunCondSelectScript(PExe, Run, Rec4);
    finally
      Rec4.Free;
    end;
    var Sum: string:= TRegEx.Match(O4.Text, 'run_cond_select: \d+ passed, \d+ failed').Value;
    FRec.Add('C4 the same engine folder with no manifest: run_cond_select.ps1 is NOT refused and runs to its summary line',
      not O4.Text.Contains('REFUSED') and (Sum <> ''), 'summary=''' + Sum + '''' + #10 + O4.Text);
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
