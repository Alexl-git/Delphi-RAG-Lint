unit DLT.Fix.Project;

/// <summary>`lint-all --db &lt;index&gt; --fix [--apply]` fixes EVERY fixable finding across ALL indexed units: the
/// preview names both files and writes nothing, the JSON has one object per file, the apply fixes both units and
/// writes a .bak beside each.</summary>
/// <remarks>Twin of tests\autofix\run_fix_project.ps1 (9 + 8 + 11 checks -> 28 tests, same expectations).
/// Category fix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Fix.Common;

type
  /// <summary>run_fix_project.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@45ce, high-response@45ce -- REVIEWED 2026-12-04 INT-166: DUnitX fixture -- one test per runner check over shared arrange helpers (INPROC added the per-reset cases); splitting it would split one twin across classes; REVIEWED 2026-12-04 INT-166: DUnitX fixture -- the response set is the sum of short arrange/run/assert scenarios over the same helpers
  [Category('fix')]
  TDLFixProjectTest = class
  strict private
    FWork: string;
    FDb: string;
    FReport: string;
    FA: string;
    FB: string;
    FPvText: string;
    FPvSameA: Boolean;
    FPvSameB: Boolean;
    FPvBakA: Boolean;
    FPvBakB: Boolean;
    FJson: TFixRows;
    FJsonKeepsA: Boolean;
    FJsonKeepsB: Boolean;
    FApText: string;
    FLinesA: TArray<string>;
    FLinesB: TArray<string>;
    FTextA: string;
    FBakA: string;
    FBakB: string;
    FHasBakA: Boolean;
    FHasBakB: Boolean;
    procedure ResetFixture;
    function RowFor(const pUnit: string; out pRow: TFixRow): Boolean;
  public
    /// <summary>Runs preview, json and apply once, each from a fresh copy of the two units.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>preview: summary reports 2 fixable finding(s).</summary>
    [Test] procedure PreviewSummary;
    /// <summary>preview: dry-run names unita.pas.</summary>
    [Test] procedure PreviewNamesA;
    /// <summary>preview: dry-run names unitb.pas.</summary>
    [Test] procedure PreviewNamesB;
    /// <summary>preview: dry-run mentions replace on L7 (parens).</summary>
    [Test] procedure PreviewReplace;
    /// <summary>preview: dry-run mentions delete lines 7..7 (self-assign).</summary>
    [Test] procedure PreviewDelete;
    /// <summary>preview: unita.pas NOT modified on disk.</summary>
    [Test] procedure PreviewAUntouched;
    /// <summary>preview: unitb.pas NOT modified on disk.</summary>
    [Test] procedure PreviewBUntouched;
    /// <summary>preview: NO .bak for unita.</summary>
    [Test] procedure PreviewNoBakA;
    /// <summary>preview: NO .bak for unitb.</summary>
    [Test] procedure PreviewNoBakB;
    /// <summary>json: parses as a 2-element array.</summary>
    [Test] procedure JsonTwoElements;
    /// <summary>json: unita object present (rule=redundant-parentheses).</summary>
    [Test] procedure JsonARule;
    /// <summary>json: unitb object present (rule=self-assignment).</summary>
    [Test] procedure JsonBRule;
    /// <summary>json: unita fixable=true / applied=false / preview=true.</summary>
    [Test] procedure JsonAFlags;
    /// <summary>json: unitb fixable=true / applied=false / preview=true.</summary>
    [Test] procedure JsonBFlags;
    /// <summary>json: unita.pas NOT modified on disk.</summary>
    [Test] procedure JsonAUntouched;
    /// <summary>json: unitb.pas NOT modified on disk.</summary>
    [Test] procedure JsonBUntouched;
    /// <summary>apply: summary reports applied 2 edit(s) across 2 file(s).</summary>
    [Test] procedure ApplySummary;
    /// <summary>apply: unita line 7 parens stripped.</summary>
    [Test] procedure ApplyAParens;
    /// <summary>apply: unita no "((A + B))" survives.</summary>
    [Test] procedure ApplyANoDoubleParens;
    /// <summary>apply: unitb self-assignment line removed.</summary>
    [Test] procedure ApplyBSelfAssignmentGone;
    /// <summary>apply: unitb line count shrank by 1 (10 -> 9).</summary>
    [Test] procedure ApplyBLineCount;
    /// <summary>apply: .bak written beside unita.</summary>
    [Test] procedure ApplyBakA;
    /// <summary>apply: .bak written beside unitb.</summary>
    [Test] procedure ApplyBakB;
    /// <summary>apply: unita.bak holds the ORIGINAL "((A + B))".</summary>
    [Test] procedure ApplyBakAOriginal;
    /// <summary>apply: unitb.bak holds the ORIGINAL "Y := Y;".</summary>
    [Test] procedure ApplyBakBOriginal;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

const
  DISABLED = 'missing-doc,doc-drift,unused-global,var-param-could-be-out';

procedure TDLFixProjectTest.ResetFixture;
begin
  TDLWorkDir.CopyInto(TFX.Fixture('tests\autofix\fixtures\proj\unita.pas'), FWork);
  TDLWorkDir.CopyInto(TFX.Fixture('tests\autofix\fixtures\proj\unitb.pas'), FWork);
  for var F: string in [FA + '.bak', FB + '.bak'] do
    if TFile.Exists(F) then
      TFile.Delete(F);  // dl:ok stat-gated-destructive@46de -- REVIEWED 2026-12-03 DTEST1b: reset of a scratch file in a private work folder; a failed stat only skips a reset the next write replaces
  TFX.Index(FWork, FDb, FWork);  // the same index file every reset: 1.66 INPROC closes it after each in-process run
end;

function TDLFixProjectTest.RowFor(const pUnit: string; out pRow: TFixRow): Boolean;
begin
  pRow:= Default(TFixRow);
  Result:= False;
  for var R: TFixRow in FJson.Items do
    if R.FileName.ToLower.Contains(pUnit) then
    begin
      pRow:= R;
      Exit(True);
    end;
end;

procedure TDLFixProjectTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fixproj');
  FA:= TPath.Combine(FWork, 'unita.pas');
  FB:= TPath.Combine(FWork, 'unitb.pas');
  FDb:= TPath.Combine(FWork, 'proj.sqlite');
  FReport:= TPath.Combine(FWork, 'lint-report.txt');
  ResetFixture;
  var BeforeA: TArray<Byte>:= TFix.Bytes(FA);
  var BeforeB: TArray<Byte>:= TFix.Bytes(FB);
  FPvText:= TDLEngine.Run(['lint-all', '--db', FDb, '--fix', '--disable', DISABLED, '--output', FReport], FWork).StdOut;
  var AfterA: TArray<Byte>:= TFix.Bytes(FA);
  var AfterB: TArray<Byte>:= TFix.Bytes(FB);
  FPvSameA:= (Length(BeforeA) = Length(AfterA)) and CompareMem(@BeforeA[0], @AfterA[0], Length(BeforeA));
  FPvSameB:= (Length(BeforeB) = Length(AfterB)) and CompareMem(@BeforeB[0], @AfterB[0], Length(BeforeB));
  FPvBakA:= TFile.Exists(FA + '.bak');
  FPvBakB:= TFile.Exists(FB + '.bak');

  ResetFixture;
  TDLEngine.Run(['lint-all', '--db', FDb, '--fix', '--json', '--disable', DISABLED, '--output', FReport], FWork);
  FJson:= TFix.Rows(TFile.ReadAllText(FReport));
  FJsonKeepsA:= TFile.ReadAllText(FA).Contains('((A + B))');
  FJsonKeepsB:= TRegEx.IsMatch(TFile.ReadAllText(FB), '(?m)^\s*Y := Y;\s*$');

  ResetFixture;
  FApText:= TDLEngine.Run(['lint-all', '--db', FDb, '--fix', '--apply', '--no-compile-gate', '--disable', DISABLED,
    '--output', FReport], FWork).StdOut;
  FLinesA:= TFile.ReadAllLines(FA);
  FLinesB:= TFile.ReadAllLines(FB);
  FTextA:= TFile.ReadAllText(FA);
  FHasBakA:= TFile.Exists(FA + '.bak');
  FHasBakB:= TFile.Exists(FB + '.bak');
  FBakA:= (if FHasBakA then TFile.ReadAllText(FA + '.bak') else '');
  FBakB:= (if FHasBakB then TFile.ReadAllText(FB + '.bak') else '');
end;

procedure TDLFixProjectTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixProjectTest.PreviewSummary;
begin
  Assert.IsTrue(TRegEx.IsMatch(FPvText, 'autofix: 2 fixable finding\(s\) -- pass --apply to write'), FPvText);
end;

procedure TDLFixProjectTest.PreviewNamesA;
begin
  Assert.IsTrue(TRegEx.IsMatch(FPvText, 'unita\.pas'), FPvText);
end;

procedure TDLFixProjectTest.PreviewNamesB;
begin
  Assert.IsTrue(TRegEx.IsMatch(FPvText, 'unitb\.pas'), FPvText);
end;

procedure TDLFixProjectTest.PreviewReplace;
begin
  Assert.IsTrue(TRegEx.IsMatch(FPvText, 'replace L7:'), FPvText);
end;

procedure TDLFixProjectTest.PreviewDelete;
begin
  Assert.IsTrue(TRegEx.IsMatch(FPvText, 'delete lines 7\.\.7'), FPvText);
end;

procedure TDLFixProjectTest.PreviewAUntouched;
begin
  Assert.IsTrue(FPvSameA, 'unita.pas changed by the preview');
end;

procedure TDLFixProjectTest.PreviewBUntouched;
begin
  Assert.IsTrue(FPvSameB, 'unitb.pas changed by the preview');
end;

procedure TDLFixProjectTest.PreviewNoBakA;
begin
  Assert.IsFalse(FPvBakA, '.bak for unita');
end;

procedure TDLFixProjectTest.PreviewNoBakB;
begin
  Assert.IsFalse(FPvBakB, '.bak for unitb');
end;

procedure TDLFixProjectTest.JsonTwoElements;
begin
  Assert.IsTrue(FJson.Parsed and (Length(FJson.Items) = 2), 'rows: ' + FJson.Summary);
end;

procedure TDLFixProjectTest.JsonARule;
var
  Row: TFixRow;
begin
  Assert.IsTrue(RowFor('unita.pas', Row) and (Row.Rule = 'redundant-parentheses'), 'unita row: ' + Row.Rule);
end;

procedure TDLFixProjectTest.JsonBRule;
var
  Row: TFixRow;
begin
  Assert.IsTrue(RowFor('unitb.pas', Row) and (Row.Rule = 'self-assignment'), 'unitb row: ' + Row.Rule);
end;

procedure TDLFixProjectTest.JsonAFlags;
var
  Row: TFixRow;
begin
  Assert.IsTrue(RowFor('unita.pas', Row), 'unita row present');
  Assert.IsTrue((Row.Fixable = ftTrue) and (Row.Applied = ftFalse) and (Row.Preview = ftTrue),
    'fixable=true / applied=false / preview=true');
end;

procedure TDLFixProjectTest.JsonBFlags;
var
  Row: TFixRow;
begin
  Assert.IsTrue(RowFor('unitb.pas', Row), 'unitb row present');
  Assert.IsTrue((Row.Fixable = ftTrue) and (Row.Applied = ftFalse) and (Row.Preview = ftTrue),
    'fixable=true / applied=false / preview=true');
end;

procedure TDLFixProjectTest.JsonAUntouched;
begin
  Assert.IsTrue(FJsonKeepsA, 'unita.pas modified by the json preview');
end;

procedure TDLFixProjectTest.JsonBUntouched;
begin
  Assert.IsTrue(FJsonKeepsB, 'unitb.pas modified by the json preview');
end;

procedure TDLFixProjectTest.ApplySummary;
begin
  Assert.IsTrue(TRegEx.IsMatch(FApText, 'autofix: applied 2 edit\(s\) across 2 file\(s\) \(\.bak written\)'), FApText);
end;

procedure TDLFixProjectTest.ApplyAParens;
begin
  Assert.IsTrue((Length(FLinesA) >= 7) and (FLinesA[6].Trim = 'X := (A + B);'), 'unita line 7');  // dl:ok magic-literal@30f8 -- REVIEWED 2026-12-03 DTEST1b: fixture line number / expected count of the old runner check
end;

procedure TDLFixProjectTest.ApplyANoDoubleParens;
begin
  Assert.IsFalse(FTextA.Contains('((A + B))'), '((A + B)) survives');
end;

procedure TDLFixProjectTest.ApplyBSelfAssignmentGone;
begin
  var Left: Integer:= 0;
  for var L: string in FLinesB do
    if TRegEx.IsMatch(L, '^\s*Y := Y;\s*$') then
      Inc(Left);
  Assert.AreEqual(0, Left, 'Y := Y; lines left');
end;

procedure TDLFixProjectTest.ApplyBLineCount;
begin
  Assert.AreEqual<Integer>(9, Length(FLinesB), 'unitb line count');
end;

procedure TDLFixProjectTest.ApplyBakA;
begin
  Assert.IsTrue(FHasBakA, '.bak beside unita');
end;

procedure TDLFixProjectTest.ApplyBakB;
begin
  Assert.IsTrue(FHasBakB, '.bak beside unitb');
end;

procedure TDLFixProjectTest.ApplyBakAOriginal;
begin
  Assert.IsTrue(FHasBakA and FBakA.Contains('((A + B))'), 'unita.bak keeps ((A + B))');
end;

procedure TDLFixProjectTest.ApplyBakBOriginal;
begin
  Assert.IsTrue(FHasBakB and FBakB.Contains('Y := Y;'), 'unitb.bak keeps Y := Y;');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixProjectTest);

end.
