unit DLT.V240marksup24.MarkerSupersede;

/// <summary>2.4 MARKSUP24: (a) a SUPERSEDED rule (public-writable-field, superseded by public-field) no longer
/// reports a twin row on a site its superseding rule also reports, so one `dl:ok public-field` marker reviews the
/// site; the superseded rule still fires alone where the superseding rule is silent or not running. (b) pin: a
/// routine-metric marker is honoured under --enable of every rule id and under --rule; it stops answering only when
/// the metric moves, and then a review-marker-stale hint names the same line.</summary>
/// <remarks>Category v240marksup24. Every case writes its fixture into its own folder and removes it. Design:
/// E:\lanes-scratch\v240\MARKSUP24\DESIGN.md.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Review-marker suppression against superseded rules and routine-metric markers.</summary>
  [TestFixture]
  [Category('v240marksup24')]
  TDLV240MarkSup24Test = class
  public
    /// <summary>RED on 2.3.0: with public-writable-field enabled, a class field that public-field also reports yields
    /// ONE row (public-field), so the `dl:ok public-field` marker on line 9 leaves nothing on line 9 and line 10 shows
    /// public-field only. Positive controls: line 10 public-field fires; a TForm descendant's field (public-field
    /// silent there) still reports public-writable-field.</summary>
    [Test] procedure SupersededTwinDropped;
    /// <summary>The superseded rule stays runnable on its own: `--rule public-writable-field` (public-field not
    /// running) reports both fields. GREEN on 2.3.0; pins that the twin drop needs the superseding finding.</summary>
    [Test] procedure SupersededRuleAloneStillFires;
    /// <summary>RED on 2.3.0: `rules --json` names the superseding rule of public-writable-field in a
    /// "superseded_by" field, and public-field carries none.</summary>
    [Test] procedure RulesJsonNamesSuperseder;
    /// <summary>GREEN on 2.3.0 (pin of the step-0 verdict): a fresh too-many-exit-points marker suppresses under
    /// default rules, under --enable of every id from rules --json, and under --rule; after a seventh Exit the
    /// finding returns and review-marker-stale names the same line.</summary>
    [Test] procedure MetricMarkerHonouredUnderEnableAll;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.WorkDir,
  DLT.Engine;

const
  { fixture line numbers the assertions name }
  PF_MARKED = 9;  { TMs24Node.Held -- carries dl:ok public-field after `allow --apply` }
  PF_OPEN   = 10; { TMs24Node.Kept -- no marker }
  PF_FORM   = 16; { TMs24Form.Saved -- public-field silent on a TForm descendant }
  EX_HEAD   = 9;  { function Pick -- the too-many-exit-points anchor }

function FixturePf: TArray<string>;
begin
  Result:= [
    'unit Ms24Pf;',
    '',
    'interface',
    '',
    'uses Vcl.Forms;',
    'type',
    '  TMs24Node = class',
    '  public',
    '    Held: Integer;',
    '    Kept: Integer; procedure Touch;',
    '  end;',
    '',
    '  TMs24Form = class(TForm)',
    '  public',
    '    { Public declarations }',
    '    Saved: Integer;',
    '  end;',
    '',
    'implementation',
    '',
    'end.'];
end;

/// <summary>Routine Pick with pExits `if A = n then Exit(n);` lines from line 12 on.</summary>
function FixtureEx(pExits: Integer): TArray<string>;
begin
  Result:= ['unit Ms24Ex;', '', 'interface', '', 'function Pick(A: Integer): Integer;', '', 'implementation', '',
    'function Pick(A: Integer): Integer;', 'begin', '  Result:= 0;'];
  for var LI: Integer:= 1 to pExits do
    Result:= Result + [Format('  if A = %d then Exit(%d);', [LI, LI])];
  Result:= Result + ['end;', '', 'end.'];
end;

procedure WriteUnit(const pFile: string; const pLines: TArray<string>);
begin
  TFile.WriteAllText(pFile, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

/// <summary>True when pOut holds a row of pRule at pUnit.pas line pLine.</summary>
function Has(const pOut, pUnit: string; pLine: Integer; const pRule: string): Boolean;
begin
  Result:= False;
  for var LLine: string in pOut.Split([#10]) do
    if LLine.Contains(pUnit + '.pas:' + IntToStr(pLine) + ':') and LLine.Contains(' ' + pRule + ':') then Exit(True);
end;

/// <summary>Every rule id `rules --json` lists, comma-joined (the owner's all-rules lint).</summary>
function AllRuleIds(const pDir: string): string;
begin
  Result:= '';
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json'], pDir).StdOut);
  try
    Assert.IsNotNull(LRoot, 'rules --json parses');
    for var LRule: TJSONValue in (LRoot as TJSONObject).GetValue<TJSONArray>('rules') do
      Result:= Result + (if Result = '' then '' else ',') + LRule.GetValue<string>('id');  // dl:ok concat-in-loop@560b -- REVIEWED 2026-12-23 INTFP24: test helper, a comma list of rule ids for one assertion
  finally
    LRoot.Free;
  end;
  Assert.IsTrue(Result.Contains('public-writable-field') and Result.Contains('too-many-exit-points'),
    'positive control: the id list is the real catalogue: ' + Result.Substring(0, 200));  // dl:ok large-magic-number@c4d0 -- REVIEWED 2026-12-23 INTFP24: 200 = how much of the id list the failure message shows
end;

procedure TDLV240MarkSup24Test.SupersededTwinDropped;
begin
  var LDir: string:= TDLWorkDir.New('v240marksup24');
  try
    var LFile: string:= TPath.Combine(LDir, 'Ms24Pf.pas');
    WriteUnit(LFile, FixturePf);
    var LAllow: string:= TDLEngine.Run(['allow', LFile, '--fix-line', IntToStr(PF_MARKED), '--fix-rule', 'public-field',
      '--reason', 'REVIEWED 2026-12-22 record-like node', '--apply'], LDir).Both;
    Assert.IsTrue(TFile.ReadAllText(LFile).Contains('dl:ok public-field@'), 'allow wrote the marker: ' + LAllow);
    var LOut: string:= TDLEngine.Run(['lint', LFile, '--enable', 'public-writable-field'], LDir).Both;
    Assert.IsTrue(Has(LOut, 'Ms24Pf', PF_OPEN, 'public-field'), 'positive control, unmarked field: ' + LOut);
    Assert.IsFalse(Has(LOut, 'Ms24Pf', PF_MARKED, 'public-field'), 'control, the marker works: ' + LOut);
    Assert.IsTrue(Has(LOut, 'Ms24Pf', PF_FORM, 'public-writable-field'),
      'public-field is silent on a form descendant, so the superseded rule keeps that site: ' + LOut);
    Assert.IsFalse(Has(LOut, 'Ms24Pf', PF_MARKED, 'public-writable-field'), 'RED: marked site, twin row: ' + LOut);
    Assert.IsFalse(Has(LOut, 'Ms24Pf', PF_OPEN, 'public-writable-field'), 'RED: unmarked site, twin row: ' + LOut);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLV240MarkSup24Test.SupersededRuleAloneStillFires;
begin
  var LDir: string:= TDLWorkDir.New('v240marksup24');
  try
    var LFile: string:= TPath.Combine(LDir, 'Ms24Pf.pas');
    WriteUnit(LFile, FixturePf);
    var LOut: string:= TDLEngine.Run(['lint', LFile, '--rule', 'public-writable-field'], LDir).Both;
    Assert.IsTrue(Has(LOut, 'Ms24Pf', PF_MARKED, 'public-writable-field'), 'alone, line 9: ' + LOut);
    Assert.IsTrue(Has(LOut, 'Ms24Pf', PF_OPEN, 'public-writable-field'), 'alone, line 10: ' + LOut);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLV240MarkSup24Test.RulesJsonNamesSuperseder;
begin
  var LDir: string:= TDLWorkDir.New('v240marksup24');
  try
    var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json'], LDir).StdOut);
    try
      Assert.IsNotNull(LRoot, 'rules --json parses');
      var LSeen: Integer:= 0;
      for var LRule: TJSONValue in (LRoot as TJSONObject).GetValue<TJSONArray>('rules') do
      begin
        var LId: string:= LRule.GetValue<string>('id');
        var LBy: string:= LRule.GetValue<string>('superseded_by', '');
        if LId = 'public-writable-field' then
        begin
          Inc(LSeen);
          Assert.AreEqual('public-field', LBy, 'RED: public-writable-field names its superseder');
        end
        else if LId = 'public-field' then
        begin
          Inc(LSeen);
          Assert.AreEqual('', LBy, 'public-field is superseded by nothing');
        end;
      end;
      Assert.AreEqual(2, LSeen, 'positive control: both rows are in the catalogue');
    finally
      LRoot.Free;
    end;
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLV240MarkSup24Test.MetricMarkerHonouredUnderEnableAll;
begin
  var LDir: string:= TDLWorkDir.New('v240marksup24');
  try
    var LFile: string:= TPath.Combine(LDir, 'Ms24Ex.pas');
    WriteUnit(LFile, FixtureEx(6));
    var LOut: string:= TDLEngine.Run(['lint', LFile], LDir).Both;
    Assert.IsTrue(Has(LOut, 'Ms24Ex', EX_HEAD, 'too-many-exit-points'), 'positive control, unmarked 6 exits: ' + LOut);
    TDLEngine.Run(['allow', LFile, '--fix-line', IntToStr(EX_HEAD), '--fix-rule', 'too-many-exit-points',
      '--reason', 'REVIEWED 2026-12-22 dispatch table', '--apply'], LDir);
    var LMarker: string:= TFile.ReadAllLines(LFile)[EX_HEAD - 1];
    Assert.IsTrue(LMarker.Contains('dl:ok too-many-exit-points@'), 'allow wrote the marker: ' + LMarker);
    var LAll: string:= AllRuleIds(LDir);
    LOut:= TDLEngine.Run(['lint', LFile], LDir).Both;
    Assert.IsFalse(Has(LOut, 'Ms24Ex', EX_HEAD, 'too-many-exit-points'), 'default rules: suppressed: ' + LOut);
    LOut:= TDLEngine.Run(['lint', LFile, '--enable', LAll], LDir).Both;
    Assert.IsFalse(Has(LOut, 'Ms24Ex', EX_HEAD, 'too-many-exit-points'), '--enable all ids: suppressed: ' + LOut);
    LOut:= TDLEngine.Run(['lint', LFile, '--rule', 'too-many-exit-points'], LDir).Both;
    Assert.IsFalse(Has(LOut, 'Ms24Ex', EX_HEAD, 'too-many-exit-points'), '--rule: suppressed: ' + LOut);
    { the metric moves: a seventh Exit, the marker line kept byte for byte }
    var LLines: TArray<string>:= FixtureEx(7);
    LLines[EX_HEAD - 1]:= LMarker;
    WriteUnit(LFile, LLines);
    LOut:= TDLEngine.Run(['lint', LFile, '--enable', LAll], LDir).Both;
    Assert.IsTrue(Has(LOut, 'Ms24Ex', EX_HEAD, 'too-many-exit-points'), 'metric moved: the finding returns: ' + LOut);
    Assert.IsTrue(Has(LOut, 'Ms24Ex', EX_HEAD, 'review-marker-stale'), 'and the stale hint names the line: ' + LOut);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240MarkSup24Test);

end.
