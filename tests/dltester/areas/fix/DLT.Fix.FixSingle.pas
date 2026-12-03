unit DLT.Fix.FixSingle;

/// <summary>Single-finding fix mode (`lint --fix --fix-line L --fix-rule R [--apply|--json]`): the preview emits
/// exactly the targeted finding and writes nothing; the apply strips the parentheses and writes a .bak. Both the
/// positional and the --file form of the target.</summary>
/// <remarks>Twin of tests\autofix\run_fix_single.ps1 (14 checks x 2 target forms -> 28 test cases, same
/// expectations). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Fix.Common;

type
  /// <summary>Everything one target form produced.</summary>
  TFixSingleRun = record
    /// <summary>Rows of the preview.</summary>
    Preview: TFixRows;
    /// <summary>Preview left the bytes alone.</summary>
    PreviewSame: Boolean;
    /// <summary>A .bak existed after the preview.</summary>
    PreviewBak: Boolean;
    /// <summary>Rows of the apply.</summary>
    Apply: TFixRows;
    /// <summary>Line 7 after the apply.</summary>
    Line7: string;
    /// <summary>A .bak existed after the apply.</summary>
    ApplyBak: Boolean;
    /// <summary>Text of the .bak.</summary>
    BakText: string;
  end;

  /// <summary>run_fix_single.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixSingleTest = class
  strict private
    FWork: string;
    FRuns: array[0..1] of TFixSingleRun;
    function Run(const pForm: string): TFixSingleRun;
    procedure Capture(const pForm: string; pIndex: Integer);
  public
    /// <summary>Runs preview and apply for both target forms.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>preview: JSON parses as a non-empty array.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure PreviewNonEmptyArray(const pForm: string);
    /// <summary>preview: targeted finding present.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure PreviewFindingPresent(const pForm: string);
    /// <summary>preview: line = 7.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure PreviewLine(const pForm: string);
    /// <summary>preview: fixable = true.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure PreviewFixable(const pForm: string);
    /// <summary>preview: applied = false.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure PreviewNotApplied(const pForm: string);
    /// <summary>preview: preview = true.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure PreviewFlag(const pForm: string);
    /// <summary>preview: the array has exactly the targeted finding (count=1).</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure PreviewExactlyOne(const pForm: string);
    /// <summary>preview: file NOT modified on disk.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure PreviewFileUntouched(const pForm: string);
    /// <summary>preview: NO .bak written.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure PreviewNoBak(const pForm: string);
    /// <summary>apply: targeted finding present.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure ApplyFindingPresent(const pForm: string);
    /// <summary>apply: applied = true and preview = false.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure ApplyFlags(const pForm: string);
    /// <summary>apply: line 7 parens stripped.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure ApplyLine7(const pForm: string);
    /// <summary>apply: .bak written.</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure ApplyBakWritten(const pForm: string);
    /// <summary>apply: .bak holds the ORIGINAL ((A + B)).</summary>
    /// <param name="pForm">positional or file.</param>
    [Test] [TestCase('positional', 'positional')] [TestCase('file', 'file')]
    procedure ApplyBakOriginal(const pForm: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

const
  RULE = 'redundant-parentheses';

function FormIndex(const pForm: string): Integer;
begin
  Result:= (if pForm = 'file' then 1 else 0);
end;

procedure TDLFixSingleTest.Capture(const pForm: string; pIndex: Integer);
begin
  FRuns[pIndex]:= Run(pForm);
end;

function TDLFixSingleTest.Run(const pForm: string): TFixSingleRun;
begin
  var Src: string:= TFX.Fixture('tests\autofix\fixtures\redundant_parens.pas');
  var Target: string:= TDLWorkDir.CopyInto(Src, FWork);
  var Bak: string:= Target + '.bak';
  var Head: TArray<string>;
  if pForm = 'file' then  // dl:ok ifthen-to-if-expression@5f0e -- REVIEWED 2026-12-03 DTEST1b: the ternary does not infer a dynamic-array literal type
    Head:= ['lint', '--file', Target]
  else
    Head:= ['lint', Target];
  if TFile.Exists(Bak) then
    TFile.Delete(Bak);  // dl:ok stat-gated-destructive@eebe -- REVIEWED 2026-12-03 DTEST1b: reset of a scratch file in a private work folder; a failed stat only skips a reset the next write replaces
  var Before: TArray<Byte>:= TFix.Bytes(Target);
  Result.Preview:= TFix.Rows(TDLEngine.Run(Head + ['--fix', '--fix-line', '7', '--fix-rule', RULE, '--json'], FWork).StdOut);
  var After: TArray<Byte>:= TFix.Bytes(Target);
  Result.PreviewSame:= (Length(Before) = Length(After)) and CompareMem(@Before[0], @After[0], Length(Before));
  Result.PreviewBak:= TFile.Exists(Bak);
  TDLWorkDir.CopyInto(Src, FWork);
  if TFile.Exists(Bak) then
    TFile.Delete(Bak);  // dl:ok stat-gated-destructive@eebe -- REVIEWED 2026-12-03 DTEST1b: reset of a scratch file in a private work folder; a failed stat only skips a reset the next write replaces
  Result.Apply:= TFix.Rows(TDLEngine.Run(Head + ['--fix', '--fix-line', '7', '--fix-rule', RULE, '--json', '--apply'],
    FWork).StdOut);
  var Lines: TArray<string>:= TFile.ReadAllLines(Target);
  Result.Line7:= (if Length(Lines) >= 7 then Lines[6] else '');  // dl:ok magic-literal@a04a -- REVIEWED 2026-12-03 DTEST1b: fixture line number / expected count of the old runner check
  Result.ApplyBak:= TFile.Exists(Bak);
  Result.BakText:= (if Result.ApplyBak then TFile.ReadAllText(Bak) else '');
end;

procedure TDLFixSingleTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fixsingle');
  Capture('positional', 0);
  Capture('file', 1);
end;

procedure TDLFixSingleTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixSingleTest.PreviewNonEmptyArray(const pForm: string);
begin
  Assert.IsTrue(Length(FRuns[FormIndex(pForm)].Preview.Items) >= 1, 'rows: ' + FRuns[FormIndex(pForm)].Preview.Summary);
end;

procedure TDLFixSingleTest.PreviewFindingPresent(const pForm: string);
begin
  Assert.IsTrue(FRuns[FormIndex(pForm)].Preview.CountOf(RULE) > 0, 'rows: ' + FRuns[FormIndex(pForm)].Preview.Summary);
end;

procedure TDLFixSingleTest.PreviewLine(const pForm: string);
var
  Row: TFixRow;
begin
  Assert.IsTrue(FRuns[FormIndex(pForm)].Preview.First(RULE, Row) and (Row.Line = 7), 'line = 7');  // dl:ok magic-literal@960a -- REVIEWED 2026-12-03 DTEST1b: fixture line number / expected count of the old runner check
end;

procedure TDLFixSingleTest.PreviewFixable(const pForm: string);
var
  Row: TFixRow;
begin
  Assert.IsTrue(FRuns[FormIndex(pForm)].Preview.First(RULE, Row) and (Row.Fixable = ftTrue), 'fixable = true');
end;

procedure TDLFixSingleTest.PreviewNotApplied(const pForm: string);
var
  Row: TFixRow;
begin
  Assert.IsTrue(FRuns[FormIndex(pForm)].Preview.First(RULE, Row) and (Row.Applied = ftFalse), 'applied = false');
end;

procedure TDLFixSingleTest.PreviewFlag(const pForm: string);
var
  Row: TFixRow;
begin
  Assert.IsTrue(FRuns[FormIndex(pForm)].Preview.First(RULE, Row) and (Row.Preview = ftTrue), 'preview = true');
end;

procedure TDLFixSingleTest.PreviewExactlyOne(const pForm: string);
begin
  Assert.AreEqual<Integer>(1, Length(FRuns[FormIndex(pForm)].Preview.Items), 'row count');
end;

procedure TDLFixSingleTest.PreviewFileUntouched(const pForm: string);
begin
  Assert.IsTrue(FRuns[FormIndex(pForm)].PreviewSame, 'file modified by the preview');
end;

procedure TDLFixSingleTest.PreviewNoBak(const pForm: string);
begin
  Assert.IsFalse(FRuns[FormIndex(pForm)].PreviewBak, '.bak written by the preview');
end;

procedure TDLFixSingleTest.ApplyFindingPresent(const pForm: string);
begin
  Assert.IsTrue(FRuns[FormIndex(pForm)].Apply.CountOf(RULE) > 0, 'rows: ' + FRuns[FormIndex(pForm)].Apply.Summary);
end;

procedure TDLFixSingleTest.ApplyFlags(const pForm: string);
var
  Row: TFixRow;
begin
  Assert.IsTrue(FRuns[FormIndex(pForm)].Apply.First(RULE, Row), 'row present');
  Assert.IsTrue(Row.Applied = ftTrue, 'applied = true');
  Assert.IsTrue(Row.Preview = ftFalse, 'preview = false');
end;

procedure TDLFixSingleTest.ApplyLine7(const pForm: string);
begin
  Assert.AreEqual('X := (A + B);', FRuns[FormIndex(pForm)].Line7.Trim, 'line 7');
end;

procedure TDLFixSingleTest.ApplyBakWritten(const pForm: string);
begin
  Assert.IsTrue(FRuns[FormIndex(pForm)].ApplyBak, '.bak exists');
end;

procedure TDLFixSingleTest.ApplyBakOriginal(const pForm: string);
begin
  Assert.IsTrue(FRuns[FormIndex(pForm)].ApplyBak and FRuns[FormIndex(pForm)].BakText.Contains('((A + B))'),
    '.bak keeps ((A + B))');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixSingleTest);

end.
