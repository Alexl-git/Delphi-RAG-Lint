unit DLT.V230lintscope23.CycleMarkers;

/// <summary>2.3 lane LINTSCOPE23: `lint &lt;file&gt;` and lint-all disagreed on whether a `dl:ok circular-uses`
/// marker on a NON-anchor unit of a cycle is used. `lint &lt;file&gt;` reports the cycle on every unit at its
/// intra-cycle uses entry, so the marker there suppresses a finding (used); lint-all reports the cycle once, at the
/// anchor unit, so the same marker matched nothing and was called unused (self-LoopZero 2.2, TypedRules2.pas:121) --
/// advice to delete a review that does real work in the file scope.</summary>
/// <remarks>One fixture project, four cycles of two units and one unit outside every cycle, all with the uses entry
/// that a cycle finding anchors on at line 10. Cycle A/B: B (non-anchor) reviewed with a verifying marker written by
/// `allow`. Cycle C/D: D carries a marker whose hash does not verify. Cycle F/G: both units reviewed (the anchor's
/// review already silences G in the file scope, so G's marker is redundant). E: a circular-uses marker on a unit in
/// no cycle. Each unit's line 10 is asked in BOTH scopes for the rules circular-uses, review-marker-unused and
/// review-marker-stale. RED on the base 276ce21a2: B and D read review-marker-unused in lint-all only. Positive
/// controls: E is unused in both scopes; the anchor A still reports the cycle in both (a member's review does not
/// hide the cycle); G is unused in both. Category v230lintscope23.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.Engine;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be built.</summary>
  ELintScope23Setup = class(Exception);

  /// <summary>circular-uses review markers on cycle members, judged in both lint scopes.</summary>
  [TestFixture]
  [Category('v230lintscope23')]
  TDLV230Lintscope23CycleMarkers = class
  strict private
    FWork, FSrc, FDb, FSetupError, FAllOut: string;
    FFileOut: array[0..6] of string;
    function Engine(const pArgs: array of string): TDLRunResult;
    function UnitPath(const pUnit: string): string;
  public
    /// <summary>Writes and indexes the fixture, records the reviews, then runs lint-all once and lint per unit.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The rules reported on one unit's line 10 in one scope, sorted and comma-joined.</summary>
    /// <param name="pScope">all = lint-all; file = lint &lt;unit&gt;.</param>
    /// <param name="pUnit">UA..UG.</param>
    /// <param name="pExpected">The exact rule list; '' = nothing reported on the line.</param>
    [Test]
    [TestCase('B verified review on a non-anchor unit, lint-all', 'all,UB,')]
    [TestCase('B verified review on a non-anchor unit, file', 'file,UB,')]
    [TestCase('D stale review on a non-anchor unit, lint-all', 'all,UD,circular-uses;review-marker-stale')]
    [TestCase('D stale review on a non-anchor unit, file', 'file,UD,circular-uses;review-marker-stale')]
    [TestCase('E marker on a unit in no cycle, lint-all', 'all,UE,review-marker-unused')]
    [TestCase('E marker on a unit in no cycle, file', 'file,UE,review-marker-unused')]
    [TestCase('A anchor of a cycle reviewed only on B, lint-all', 'all,UA,circular-uses')]
    [TestCase('A anchor of a cycle reviewed only on B, file', 'file,UA,circular-uses')]
    [TestCase('F reviewed anchor, lint-all', 'all,UF,')]
    [TestCase('F reviewed anchor, file', 'file,UF,')]
    [TestCase('G redundant review beside a reviewed anchor, lint-all', 'all,UG,review-marker-unused')]
    [TestCase('G redundant review beside a reviewed anchor, file', 'file,UG,review-marker-unused')]
    procedure LineVerdict(const pScope, pUnit, pExpected: string);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.WorkDir;

const
  MSG_LEN = 900;
  CYCLE_LINE = 10;
  RULES = 'circular-uses,review-marker-unused,review-marker-stale';
  UNITS: array[0..6] of string = ('UA', 'UB', 'UC', 'UD', 'UE', 'UF', 'UG');
  { each unit's partner: the unit its implementation section uses at line 10 }
  USES_OF: array[0..6] of string = ('UB', 'UA', 'UD', 'UC', 'UA', 'UG', 'UF');
  STALE_MARK = '  // dl:ok circular-uses@beef -- LINTSCOPE23 fixture: does not verify';
  LONE_MARK = '  // dl:ok circular-uses@1234 -- LINTSCOPE23 fixture: E is in no cycle';
  { G before F: once the anchor F is reviewed, the file scope drops G's finding and allow has nothing to record }
  ALLOW_ORDER: array[0..2] of string = ('UB', 'UG', 'UF');

function TDLV230Lintscope23CycleMarkers.Engine(const pArgs: array of string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, FWork);
end;

function TDLV230Lintscope23CycleMarkers.UnitPath(const pUnit: string): string;
begin
  Result:= TPath.Combine(FSrc, pUnit + '.pas');
end;

{ unit pName; whose implementation uses pUses at line 10, with pMark after the entry. }
function UnitText(const pName, pUses, pMark: string): string;
begin
  Result:= 'unit ' + pName + ';'#10#10'interface'#10#10'procedure P' + pName + ';'#10#10'implementation'#10#10 +
           'uses'#10'  ' + pUses + ';' + pMark + #10#10'procedure P' + pName + ';'#10'begin'#10'end;'#10#10'end.'#10;
end;

procedure TDLV230Lintscope23CycleMarkers.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230lintscope23');
  try
    FSrc:= TPath.Combine(FWork, 'src');
    TDirectory.CreateDirectory(FSrc);
    var Dpr: string:= 'program PLs23;'#10'{$APPTYPE CONSOLE}'#10'uses'#10;
    for var I: Integer:= 0 to High(UNITS) do
    begin
      var Mark: string:= if UNITS[I] = 'UD' then STALE_MARK else if UNITS[I] = 'UE' then LONE_MARK else '';
      TDLWorkDir.WriteAsciiCrlf(UnitPath(UNITS[I]), UnitText(UNITS[I], USES_OF[I], Mark));
      Dpr:= Dpr + '  ' + UNITS[I] + ' in ''' + UNITS[I] + '.pas''' + (if I < High(UNITS) then ','#10 else ';'#10);
    end;
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FSrc, 'PLs23.dpr'), Dpr + 'begin'#10'end.'#10);
    FDb:= TPath.Combine(FWork, 'ls23.sqlite');
    var Run: TDLRunResult:= Engine(['index', FSrc, '--db', FDb, '--quiet']);
    if not TFile.Exists(FDb) then raise ELintScope23Setup.Create('index made no db: ' + Copy(Run.StdOut + Run.StdErr, 1, MSG_LEN));
    for var U: string in ALLOW_ORDER do
    begin
      Run:= Engine(['allow', UnitPath(U), '--fix-line', IntToStr(CYCLE_LINE), '--fix-rule', 'circular-uses',
                    '--db', FDb, '--apply', '--no-backup']);
      if not TFile.ReadAllText(UnitPath(U)).Contains('dl:ok circular-uses@') then
        raise ELintScope23Setup.Create('allow wrote no marker in ' + U + ': ' + Copy(Run.StdOut + Run.StdErr, 1, MSG_LEN));
    end;
    Run:= Engine(['index', FSrc, '--db', FDb, '--quiet']);
    if Run.ExitCode <> 0 then raise ELintScope23Setup.Create('reindex failed: ' + Copy(Run.StdOut + Run.StdErr, 1, MSG_LEN));
    FAllOut:= Engine(['lint-all', '--db', FDb, '--rule', RULES, '--json']).StdOut;
    for var I: Integer:= 0 to High(UNITS) do
      FFileOut[I]:= Engine(['lint', UnitPath(UNITS[I]), '--db', FDb, '--rule', RULES, '--json']).StdOut;
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v230 LINTSCOPE23: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV230Lintscope23CycleMarkers.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ The rules of pJson (a lint --json array) reported on pUnit's line 10, sorted, ';'-joined, no duplicates. }
function RulesAt(const pJson, pUnit: string): string;
begin
  var Found: TList<string>:= TList<string>.Create;
  try
    var At: Integer:= pJson.IndexOf('[');
    if At < 0 then raise ELintScope23Setup.Create('no JSON array: ' + Copy(pJson, 1, MSG_LEN));
    var Root: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Substring(At));
    try
      if Root is not TJSONArray then raise ELintScope23Setup.Create('not a JSON array: ' + Copy(pJson, 1, MSG_LEN));
      for var V: TJSONValue in TJSONArray(Root) do
        if SameText(ExtractFileName(V.GetValue<string>('file_path')), pUnit + '.pas') and
           (V.GetValue<Integer>('start_line') = CYCLE_LINE) and not Found.Contains(V.GetValue<string>('rule')) then
          Found.Add(V.GetValue<string>('rule'));
    finally
      Root.Free;
    end;
    Found.Sort;
    Result:= string.Join(';', Found.ToArray);
  finally
    Found.Free;
  end;
end;

procedure TDLV230Lintscope23CycleMarkers.LineVerdict(const pScope, pUnit, pExpected: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Json: string:= FAllOut;
  if pScope = 'file' then
    for var I: Integer:= 0 to High(UNITS) do
      if UNITS[I] = pUnit then Json:= FFileOut[I];
  Assert.AreEqual(pExpected, RulesAt(Json, pUnit), pScope + ' ' + pUnit);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230Lintscope23CycleMarkers);

end.
