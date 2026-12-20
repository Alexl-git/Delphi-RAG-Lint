unit DLT.T170d.OpaqueToAnalysis;

/// <summary>Twin of run_opaque_to_analysis.ps1 (1.42 lane opaque, project-wide rule `opaque-to-analysis`, OFF by default): the fixture
/// tests\lint-project\opaque-to-analysis (a stand-in platform library plus uOpaque.pas) is indexed twice (library, project) and `lint-all` reports exactly
/// three findings (HitOpaque 6 of 7, HitAtThreshold 3 of 5, HitLocalInWith 3 of 3), none for a Quiet* routine, info severity, silent by default and with
/// no library index, on again with --enable, the same three through `lint &lt;file&gt; --library-db`, and a project indexed WITH --library-db stores
/// external_target rows and reports the two findings.</summary>
/// <remarks>All 18 checks of the runner, one test case each (the ids are the runner's messages). Only a scratch folder is written. Category t170d.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_opaque_to_analysis.ps1 twin.</summary>
  [TestFixture]
  [Category('t170d')]
  TDLT170dOpaqueToAnalysisTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1OpaqueCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170d.Common;

const
  CTimeoutMs = 600000;
  CRule = 'opaque-to-analysis';

function LintAll(const pExe: string; const pArgs: array of string): TArray<TD170Find>;
begin
  var A: TArray<string>:= ['lint-all'];
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--format', 'json'];
  Result:= TD170.Findings(TDLProcess.Run(pExe, A, '', CTimeoutMs).StdOut, CRule, True);
end;

function AllSeverityInfo(const pFinds: TArray<TD170Find>): Boolean;
begin
  Result:= Length(pFinds) > 0;
  for var F: TD170Find in pFinds do
    if F.Severity <> 'info' then
      Exit(False);
end;

function HasLine(const pFinds: TArray<TD170Find>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TD170Find in pFinds do
    if F.StartLine = pLine then
      Inc(Result);
end;

procedure TDLT170dOpaqueToAnalysisTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1OpaqueCheck');
  var Work: string:= TDLWorkDir.New('opaque');
  try
    var Exe: string:= TT3.Exe;
    var Src: string:= TDLPaths.Repo('tests\lint-project\opaque-to-analysis');
    TD170.CopyFiles(TPath.Combine(Src, 'proj'), TPath.Combine(Work, 'proj'));
    TD170.CopyFiles(TPath.Combine(Src, 'lib'), TPath.Combine(Work, 'lib'));
    var Db: string:= TPath.Combine(Work, 'fx.sqlite');
    var Lib: string:= TPath.Combine(Work, 'lib.sqlite');
    FRec.Add('library index exits 0', TDLProcess.Run(Exe, ['index', TPath.Combine(Work, 'lib'), '--db', Lib], '', CTimeoutMs).ExitCode = 0);
    FRec.Add('project index exits 0', TDLProcess.Run(Exe, ['index', TPath.Combine(Work, 'proj'), '--db', Db], '', CTimeoutMs).ExitCode = 0);
    var Pas: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Work, 'proj\uOpaque.pas'));
    var Line: Integer:= 0;
    for var I: Integer:= 0 to High(Pas) do
      if Pas[I].StartsWith('procedure TWorker.HitOpaque', True) then
        Line:= I + 1;

    var F: TArray<TD170Find>:= LintAll(Exe, ['--db', Db, '--db', Lib, '--rule', CRule]);
    FRec.Add('positive: TWorker.HitOpaque fires', TD170.CountMsg(F, 'HitOpaque') = 1);
    FRec.Add('positive: TWorker.HitAtThreshold fires (3 of 5)', TD170.CountMsg(F, 'HitAtThreshold: 3 of 5\b') = 1);
    FRec.Add('finding sits on the implementation line', HasLine(F, Line) = 1);
    FRec.Add('negative: every Quiet* routine silent', TD170.CountMsg(F, 'Quiet') = 0);
    FRec.Add('positive: HitLocalInWith fires (project-typed local in a with, FP-F2)', TD170.CountMsg(F, 'HitLocalInWith: 3 of 3\b') = 1);
    FRec.Add('exactly three findings', Length(F) = 3);  // dl:ok magic-literal@bf8a -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
    FRec.Add('message states the numbers (6 of 7)', TD170.CountMsg(F, 'HitOpaque: 6 of 7\b') = 1);
    FRec.Add('message names the opaque calls', TD170.CountMsg(F, 'ACb, FCb') = 1);
    var Blind: Integer:= 0;
    for var X: TD170Find in F do
      if (TD170.CountMsg([X], 'impact') = 1) and (TD170.CountMsg([X], 'call tree') = 1) and (TD170.CountMsg([X], 'dead-code') = 1) then
        Inc(Blind);
    FRec.Add('message states what is blind', Blind = 3);  // dl:ok magic-literal@6bbf -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
    FRec.Add('severity is info', AllSeverityInfo(F));

    FRec.Add('negative: OFF by default in a plain lint-all', Length(LintAll(Exe, ['--db', Db, '--db', Lib])) = 0);
    FRec.Add('positive: --enable turns it on', Length(LintAll(Exe, ['--db', Db, '--db', Lib, '--enable', CRule])) = 3);  // dl:ok magic-literal@cc95 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
    FRec.Add('negative: no library index -> silent', Length(LintAll(Exe, ['--db', Db, '--library-db', 'none', '--rule', CRule])) = 0);

    var One: TArray<TD170Find>:= TD170.Findings(TDLProcess.Run(Exe, ['lint', TPath.Combine(Work, 'proj\uOpaque.pas'), '--db', Db, '--library-db', Lib,
      '--rule', CRule, '--json'], '', CTimeoutMs).StdOut, CRule, False);
    FRec.Add('lint <file> --library-db: the same three findings', Length(One) = 3);  // dl:ok magic-literal@fec0 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check

    var Dbx: string:= TPath.Combine(Work, 'fxlib.sqlite');
    TDLProcess.Run(Exe, ['index', TPath.Combine(Work, 'proj'), '--db', Dbx, '--library-db', Lib], '', CTimeoutMs);
    var Ext: string:= TD170.ThirdLine(TDLProcess.Run(Exe, ['sql', '--query', 'select count(*) from refs where external_target is not null', '--db', Dbx], '', CTimeoutMs).StdOut);
    FRec.Add('control: the --library-db index stored external_target rows', StrToIntDef(Ext, 0) > 0);
    var St: TArray<TD170Find>:= LintAll(Exe, ['--db', Dbx, '--db', Lib, '--rule', CRule]);
    FRec.Add('stored external_target: HitOpaque + HitAtThreshold (a library-aware index types and resolves HitLocalInWith)',
      (Length(St) = 2) and (TD170.CountMsg(St, 'HitLocalInWith') = 0));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170dOpaqueToAnalysisTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170dOpaqueToAnalysisTest.T1OpaqueCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: opaque-to-analysis

initialization
  TC4Registry.Add('T1OpaqueCheck', ['library index exits 0', 'project index exits 0', 'positive: TWorker.HitOpaque fires',
    'positive: TWorker.HitAtThreshold fires (3 of 5)', 'finding sits on the implementation line', 'negative: every Quiet* routine silent',
    'positive: HitLocalInWith fires (project-typed local in a with, FP-F2)', 'exactly three findings', 'message states the numbers (6 of 7)',
    'message names the opaque calls', 'message states what is blind', 'severity is info', 'negative: OFF by default in a plain lint-all',
    'positive: --enable turns it on', 'negative: no library index -> silent', 'lint <file> --library-db: the same three findings',
    'control: the --library-db index stored external_target rows',
    'stored external_target: HitOpaque + HitAtThreshold (a library-aware index types and resolves HitLocalInWith)']);
  TDUnitX.RegisterTestFixture(TDLT170dOpaqueToAnalysisTest);

end.