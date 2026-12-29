unit DLT.T4ds3.LintNoteNotInterleaved;

/// <summary>Twin of run_lint_note_not_interleaved.ps1: the closing stderr note of `lint` reaches ONE shared stdout+stderr handle whole (Gitea drag-lint#6): the no-index note and the project-rules note are single lines, every finding line still starts with file:line:col, stdout alone has no note and --quiet prints none.</summary>
/// <remarks>All 5 checks (1:1). The runner's cmd redirection (`> log 2>&1` on one OS handle) is reproduced by TT43.ViaCmd, because a spawn with two pipes would re-merge line by line and hide the defect. Fixtures note_not_interleaved\LintNote.dpr.txt and UNote.pas.txt. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_note_not_interleaved.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3LintNoteNotInterleavedTest = class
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
    procedure T1LintNoteNotInterleavedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds3.Common;

/// <summary>Non-empty lines of a text.</summary>
function NonEmptyLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pText.Replace(#13, '').Split([#10]) do
    if S <> '' then
      Result:= Result + [S];
end;

/// <summary>The lines matching a regex (case-insensitive).</summary>
function Where(const pLines: TArray<string>; const pPattern: string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pLines do
    if TT43.Rx(S, pPattern) then
      Result:= Result + [S];
end;

procedure TDLT4ds3LintNoteNotInterleavedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3noteint');
  try
    Fx.Put('p\LintNote.dpr', TT43.Fix('note_not_interleaved\LintNote.dpr.txt'));
    Fx.Put('p\UNote.pas', TT43.Fix('note_not_interleaved\UNote.pas.txt'));
    var Unit1: string:= Fx.P('p\UNote.pas');
    var Rules: string:= 'multiple-statements-per-line,magic-literal';
    var FindingRx: string:= '^[A-Za-z]:\\\S+\.pas:\d+:\d+\s+\[';
    var M: string:= TT43.ViaCmd(Fx, ['lint', Unit1, '--enable', Rules], True);
    var Ls: TArray<string>:= NonEmptyLines(M);
    var Note: TArray<string>:= Where(Ls, '^drag-lint: note: checked without an index');
    FRec.Add('1. the no-index note is one whole line', (Length(Note) = 1) and TT43.Rx(Note[0], 'did not run; --db <index\.sqlite> adds them\.\s*$'), 'note=' + string.Join(' | ', Note));
    var Finds: TArray<string>:= Where(Ls, '\[(info|warning|error|hint)\]');
    var Bad: TArray<string>:= nil;
    for var S: string in Finds do
      if not TT43.Rx(S, FindingRx) then
        Bad:= Bad + [S];
    FRec.Add('2. every finding line starts with <file>:<line>:<col>', (Length(Finds) >= 2) and (Length(Bad) = 0),
      Format('findings=%d bad=%s', [Length(Finds), string.Join(' | ', Bad)]));
    var Db: string:= Fx.P('x.sqlite');
    TT43.ViaCmd(Fx, ['index', '--project', Fx.P('p\LintNote.dpr'), '--db', Db], True);
    var Ls2: TArray<string>:= NonEmptyLines(TT43.ViaCmd(Fx, ['lint', Unit1, '--enable', Rules, '--db', Db], True));
    var Note2: TArray<string>:= Where(Ls2, '^drag-lint: note: project rules ran for this file');
    FRec.Add('3. the project-rules note is one whole line', (Length(Note2) = 1) and TT43.Rx(Note2[0], 'unit-not-in-dpr without --project\.\s*$'), 'note=' + string.Join(' | ', Note2));
    var So: string:= TT43.ViaCmd(Fx, ['lint', Unit1, '--enable', Rules], False);
    FRec.Add('4. CONTROL: stdout alone has the findings and no note', TT43.Rx(So, '\[(info|warning|error|hint)\]') and not TT43.Rx(So, 'drag-lint: note:'));
    var Q: string:= TT43.ViaCmd(Fx, ['lint', Unit1, '--enable', Rules, '--quiet'], True);
    FRec.Add('5. CONTROL: --quiet prints no note', not TT43.Rx(Q, 'drag-lint: note:'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3LintNoteNotInterleavedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3LintNoteNotInterleavedTest.T1LintNoteNotInterleavedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintNoteNotInterleavedCheck', ['1. the no-index note is one whole line', '2. every finding line starts with <file>:<line>:<col>',
    '3. the project-rules note is one whole line', '4. CONTROL: stdout alone has the findings and no note', '5. CONTROL: --quiet prints no note']);
  TDUnitX.RegisterTestFixture(TDLT4ds3LintNoteNotInterleavedTest);

end.
