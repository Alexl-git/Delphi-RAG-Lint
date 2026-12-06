unit DLT.T3s11.VirtualNeverOverridden;

/// <summary>Twin of run_virtual_never_overridden.ps1 (gap-rules wave, lane G8): rule virtual-never-overridden (project-wide, hint, OFF by default until 1.66, ON by default since 1.67 DEFAULTS167). Fixture tests\lint-project\virtual-never-overridden\uV.pas: DrawA virtual with no override fires (line 8), DrawB overridden / DrawC abstract / the virtual constructor stay silent, DrawD dynamic with no override fires (line 11). ON by default since 1.67 (DEFAULTS167): with no config and no --rule the rule reports exactly the lines the config run reports (8, 11). The risky fix deletes the `virtual;` / `dynamic;` directive and must equal expected\uV.fixed.pas byte for byte, be stable on a second run, and the reindexed fixed file no longer fires.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner's Check names). The fixture's top-level files are copied into a scratch folder (the expected folder stays in the repo) and indexed by a SPAWNED engine; every lint-all is a spawned engine too (`--format json`, findings of the one rule). The fix runs with --no-compile-gate (loose-folder fixture, BK-GATE B23), as the runner does. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_virtual_never_overridden.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11VirtualNeverOverriddenTest = class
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
    procedure T1VnoCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.TwinKit;

const
  RULE = 'virtual-never-overridden';
  FIXTURE_REL = 'tests\lint-project\virtual-never-overridden';
  ID_INDEX = 'index exits 0';
  ID_DRAWA = 'positive: DrawA flagged (line 8)';
  ID_DRAWD = 'positive: DrawD (dynamic) flagged (line 11)';
  ID_NEG = 'negative: overridden DrawB, abstract DrawC and virtual constructor silent';
  ID_SEV = 'severity is hint';
  ID_FIX = 'fix: result is byte-identical to expected\uV.fixed.pas';
  ID_FIX2 = 'fix: second run leaves the bytes unchanged';
  ID_REINDEX = 'fix: reindexed fixed file no longer fires';
  ID_ON = 'ON by default (1.67 DEFAULTS167): no config, no --rule -> same two findings as the config run (8, 11)';

/// <summary>The runner's Invoke-G8Index on a fresh DB file (the runner deletes the old one first; a new file name is the same thing).</summary>
function IndexDir(pFx: TC4Fx; const pDir, pDb: string): Integer;
begin
  Result:= TT3.Go(pFx, ['index', pDir, '--db', pDb]).ExitCode;
end;

/// <summary>The runner's Get-G8Findings: `lint-all --format json` (one --rule unless pAllRules), the findings of the rule.</summary>
function FindingsOf(pFx: TC4Fx; const pDb, pCfg: string; pAllRules: Boolean): TArray<TTwinFind>;
begin
  var A: TArray<string>:= ['lint-all', '--db', pDb];
  if not pAllRules then
    A:= A + ['--rule', RULE];
  A:= A + ['--format', 'json'];
  if pCfg <> '' then
    A:= A + ['--config', pCfg];
  Result:= nil;
  for var F: TTwinFind in TTwinKit.FindsOf(TT3.Go(pFx, A).StdOut) do
    if F.Rule = RULE then
      Result:= Result + [F];
end;

/// <summary>The runner's `@($f | ForEach-Object { [int]$_.start_line } | Sort-Object) -join ','`.</summary>
function SortedLines(const pF: TArray<TTwinFind>): string;
begin
  var L: TArray<Integer>:= nil;
  for var F: TTwinFind in pF do
    L:= L + [F.Line];
  TArray.Sort<Integer>(L);
  Result:= '';
  for var I: Integer:= 0 to High(L) do
    Result:= Result + (if I > 0 then ',' else '') + IntToStr(L[I]);
end;

function HasLine(const pF: TArray<TTwinFind>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pF do
    if F.Line = pLine then
      Exit(True);
end;

procedure TDLT3s11VirtualNeverOverriddenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11vno');
  try
    var Src: string:= TDLPaths.Repo(FIXTURE_REL);
    var Dir: string:= Fx.P('fx');
    TDirectory.CreateDirectory(Dir);
    for var F: string in TDirectory.GetFiles(Src) do
      TFile.Copy(F, TPath.Combine(Dir, TPath.GetFileName(F)), True);
    var Db: string:= Fx.P('fx.sqlite');
    var Cfg: string:= TPath.Combine(Src, 'expected\config.json');
    FRec.Add(ID_INDEX, IndexDir(Fx, Dir, Db) = 0, '');
    var Off: TArray<TTwinFind>:= FindingsOf(Fx, Db, '', True);
    var Fnd: TArray<TTwinFind>:= FindingsOf(Fx, Db, Cfg, False);
    FRec.Add(ID_DRAWA, HasLine(Fnd, 8), 'lines=' + IntToStr(Length(Fnd)));  // dl:ok magic-literal@5417 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_DRAWD, HasLine(Fnd, 11), 'lines=' + IntToStr(Length(Fnd)));  // dl:ok magic-literal@e292 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_NEG, Length(Fnd) = 2, 'count=' + IntToStr(Length(Fnd)));
    FRec.Add(ID_SEV, (Length(Fnd) > 0) and (Fnd[0].Severity = 'hint'), '');
    var Pas: string:= TPath.Combine(Dir, 'uV.pas');
    var Want: string:= TPath.Combine(Src, 'expected\uV.fixed.pas');
    var FixArgs: TArray<string>:= ['lint-all', '--db', Db, '--rule', RULE, '--config', Cfg, '--fix', '--fix-rule', RULE, '--apply', '--no-backup', '--no-compile-gate'];
    TT3.Go(Fx, FixArgs);
    FRec.Add(ID_FIX, C4SameBytes(TFile.ReadAllBytes(Pas), TFile.ReadAllBytes(Want)), '');
    var Before: TBytes:= TFile.ReadAllBytes(Pas);
    TT3.Go(Fx, FixArgs);
    FRec.Add(ID_FIX2, C4SameBytes(Before, TFile.ReadAllBytes(Pas)), '');
    var Db2: string:= Fx.P('fx2.sqlite');
    FRec.Add(ID_REINDEX, (IndexDir(Fx, Dir, Db2) = 0) and (Length(FindingsOf(Fx, Db2, Cfg, False)) = 0), '');
    FRec.Add(ID_ON, (SortedLines(Off) = SortedLines(Fnd)) and (Length(Fnd) = 2) and (Length(Off) = 2), 'off=' + SortedLines(Off) + ' on=' + SortedLines(Fnd));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s11VirtualNeverOverriddenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11VirtualNeverOverriddenTest.T1VnoCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1VnoCheck', [ID_INDEX, ID_DRAWA, ID_DRAWD, ID_NEG, ID_SEV, ID_FIX, ID_FIX2, ID_REINDEX, ID_ON]);
  TDUnitX.RegisterTestFixture(TDLT3s11VirtualNeverOverriddenTest);

end.
