unit DLT.T5cs2.TextEdit;

/// <summary>Twin of tests\refactor\run_textedit_tests.ps1 : the runner compiles the console test program and runs it; this twin links the same engine units into DLTester1 and ports every Check of the program as one DUnitX test (37 tests, 1:1 with the runner's PASS/FAIL lines).</summary>
/// <remarks> The whole script runs ONCE in [SetupFixture]; each Check is recorded (TC4Rec) and one test case per check id asserts it. A duplicate check name gets the suffix ' #n' (n = occurrence). An exception that escapes a script step is counted and fails the extra test 'no exception escaped the script' (the runner prints EXCEPTION and exits 1). Scratch folders come from DLT.Temp. Category t5cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>tests\refactor\run_textedit_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs2')]
  TDLT5cs2TextEditTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner's program.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TextEditCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Temp,
  System.IOUtils,
  DRagLint.Refactor.TextEdit;

var
  GRec: TC4Rec;
  GSeen: TArray<string>;
  GExc: Integer;
  GTmp: string;

/// <summary>The runner's Check: records the outcome under its name (duplicates get ' #n').</summary>
procedure Check(const AName: string; ACond: Boolean);
var
  Id: string;
  N, K: Integer;
begin
  N:= 1;
  for K:= 0 to High(GSeen) do
    if GSeen[K] = AName then Inc(N);
  SetLength(GSeen, Length(GSeen) + 1);
  GSeen[High(GSeen)]:= AName;
  Id:= AName;
  if N > 1 then Id:= AName + ' #' + IntToStr(N);
  GRec.Add(Id, ACond, 'FAIL  ' + AName);
end;


function Mk(const AFile: string; AKind: TTextEditKind; ALine, ACol, AEnd: Integer; const AText: string): TTextEdit;
begin
  Result:= Default(TTextEdit);   { explicit: ExpectLine must start unguarded }
  Result.FilePath:= AFile;
  Result.Kind:= AKind;
  Result.Line:= ALine;
  Result.Col:= ACol;
  Result.EndLine:= AEnd;
  Result.Text:= AText;
end;
{ v(PHASE A2) line-kind builder carrying the stale-ANCHOR guard: the edit may be
  written only while line AExpLine still holds AExpText and is not a comment. }
function MkAnchored(const AFile: string; AKind: TTextEditKind; ALine, AEnd: Integer;
  const AText: string; AExpLine: Integer; const AExpText: string): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= AFile;
  Result.Kind:= AKind;
  Result.Line:= ALine;
  Result.EndLine:= AEnd;
  Result.Text:= AText;
  Result.ExpectLine:= AExpLine;
  Result.ExpectText:= AExpText;
end;
{ tekReplaceInLine builder: replace 1-based [ACol, AEndCol) on ALine with AText,
  guarded by AExpect ('' = unguarded / legacy behaviour). }
function MkRep(const AFile: string; ALine, ACol, AEndCol: Integer; const AText, AExpect: string): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= AFile;
  Result.Kind:= tekReplaceInLine;
  Result.Line:= ALine;
  Result.Col:= ACol;
  Result.EndCol:= AEndCol;
  Result.Text:= AText;
  Result.ExpectText:= AExpect;
end;
{ tekReplaceLines builder: lines [ALine, AEndLine] become AText (line breaks
  allowed), guarded by AExpect = the full current text of line ALine. }
function MkLines(const AFile: string; ALine, AEndLine: Integer; const AText, AExpect: string): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= AFile;
  Result.Kind:= tekReplaceLines;
  Result.Line:= ALine;
  Result.EndLine:= AEndLine;
  Result.Text:= AText;
  Result.ExpectText:= AExpect;
end;
var
  P: string; Edits: TArray<TTextEdit>; After: string; Skipped: Integer; Touched: Integer;

procedure RunScript;  // dl:ok cyclomatic-complexity@827a, method-too-long@e6bd -- REVIEWED 2026-12-07 DTEST5C-LINT: ported driver mirrors the legacy script's single linear flow; splitting would break the line-for-line diff
begin
  try
    P:= TPath.Combine(GTmp, 'te_fixture.pas');

    { delete-lines: remove lines 2..3 of a 4-line file }
    TFile.WriteAllText(P, 'aaa'#13#10'bbb'#13#10'ccc'#13#10'ddd'#13#10, TEncoding.ANSI);
    Edits:= [Mk(P, tekDeleteLines, 2, 0, 3, '')];
    TTextEditApplier.Apply(Edits, False);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('delete-lines removed bbb+ccc', (Pos('bbb', After) = 0) and (Pos('ccc', After) = 0)  // dl:ok pos-for-contains@da81 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
      and (Pos('aaa', After) > 0) and (Pos('ddd', After) > 0));  // dl:ok pos-for-contains@9872 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { insert-lines: add a line after line 1 }
    TFile.WriteAllText(P, 'aaa'#13#10'ddd'#13#10, TEncoding.ANSI);
    Edits:= [Mk(P, tekInsertLines, 1, 0, 0, 'NEW')];
    TTextEditApplier.Apply(Edits, False);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('insert-lines added NEW after aaa',
      (Pos('aaa'#13#10'NEW'#13#10'ddd', After) > 0));  // dl:ok pos-for-contains@7d62 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { insert-in-line: insert ', X' at col 7 of "uses A;" -> "uses A, X;" }
    TFile.WriteAllText(P, 'uses A;'#13#10, TEncoding.ANSI);
    { 'uses A;' -> columns: u=1 s=2 e=3 s=4 (space)=5 A=6 ;=7. Insert before ';' (col 7). }
    Edits:= [Mk(P, tekInsertInLine, 1, 7, 0, ', X')];
    TTextEditApplier.Apply(Edits, False);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('insert-in-line made "uses A, X;"', (Pos('uses A, X;', After) > 0));  // dl:ok pos-for-contains@7bb7 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { CRLF preserved + back-to-front multi-edit on one file }
    TFile.WriteAllText(P, 'l1'#13#10'l2'#13#10'l3'#13#10'l4'#13#10, TEncoding.ANSI);
    Edits:= [Mk(P, tekDeleteLines, 3, 0, 3, ''), Mk(P, tekDeleteLines, 1, 0, 1, '')];
    TTextEditApplier.Apply(Edits, False);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('multi-delete back-to-front kept l2+l4',
      (Pos('l2', After) > 0) and (Pos('l4', After) > 0) and (Pos('l1', After) = 0) and (Pos('l3', After) = 0));  // dl:ok pos-for-contains@232f -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
    Check('CRLF preserved', Pos(#13#10, After) > 0);  // dl:ok pos-for-contains@8e49 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { --- tekReplaceInLine: the ExpectText stale-position guard --- }

    { unguarded (ExpectText='') replace still works exactly as before }
    TFile.WriteAllText(P, '  glyActive:= 1;'#13#10, TEncoding.ANSI);
    { '  glyActive:= 1;' -> g starts at col 3, span [3, 12) is 'glyActive' }
    Edits:= [MkRep(P, 1, 3, 12, 'GlyActive', '')];
    Skipped:= -1;
    TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('replace-in-line unguarded still applies (legacy caller unaffected)',
      (Pos('  GlyActive:= 1;', After) > 0) and (Skipped = 0));  // dl:ok pos-for-contains@3b04 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { guard MATCHES (case-insensitively) -> applied }
    TFile.WriteAllText(P, '  glyActive:= 1;'#13#10, TEncoding.ANSI);
    Edits:= [MkRep(P, 1, 3, 12, 'GlyActive', 'GLYACTIVE')];
    Skipped:= -1;
    TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('replace-in-line applies when ExpectText matches',
      (Pos('  GlyActive:= 1;', After) > 0) and (Skipped = 0));  // dl:ok pos-for-contains@3b04 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { guard MISMATCHES -> skipped, line byte-identical.
      This is the stale-index case: the store said line 1 col 3 held glyActive,
      but the file now has something else there. }
    TFile.WriteAllText(P, '  if not Err then'#13#10, TEncoding.ANSI);
    Edits:= [MkRep(P, 1, 3, 12, 'GlyActive', 'glyActive')];
    Skipped:= -1;
    TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('replace-in-line SKIPPED when ExpectText does not match',
      (Pos('  if not Err then', After) > 0) and (Pos('GlyActive', After) = 0) and (Skipped = 1));  // dl:ok pos-for-contains@3f1f -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { Col past end-of-line -> REJECTED, never a silent append.
      'else' is 4 chars, so col 20 is far past EOL; the old code clamped only
      EndCol and produced 'elseGlyActive'. }
    TFile.WriteAllText(P, 'else'#13#10, TEncoding.ANSI);
    Edits:= [MkRep(P, 1, 20, 29, 'GlyActive', '')];  // dl:ok large-magic-number@2c18 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    Skipped:= -1;
    TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('replace-in-line REJECTED when Col is past end-of-line (no append)',
      (Pos('elseGlyActive', After) = 0) and (Pos('else', After) > 0) and (Skipped = 1));  // dl:ok pos-for-contains@80bc -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { mixed set: the bad edit is dropped, the good one on another line applies }
    TFile.WriteAllText(P, '  glyActive:= 1;'#13#10'else'#13#10, TEncoding.ANSI);
    Edits:= [MkRep(P, 1, 3, 12, 'GlyActive', 'glyActive'), MkRep(P, 2, 20, 29, 'Nope', '')];  // dl:ok duplicate-code@c486, large-magic-number@c486 -- REVIEWED 2026-12-07 DTEST5C-LINT: ported fixture or assertion text mirrors the legacy run_*.ps1 line for line; sharing it would break the diff against the original; REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    Skipped:= -1;
    TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('one bad edit skipped does not block a good one',
      (Pos('  GlyActive:= 1;', After) > 0) and (Pos('elseNope', After) = 0) and (Skipped = 1));  // dl:ok pos-for-contains@3864 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { --- a file whose EVERY edit was rejected must be left completely alone ---
      The applier used to write the .bak and re-serialize the file BEFORE any
      edit had been evaluated, so a fully-skipped file was still backed up,
      still rewritten, and still counted in "applied N fix(es) across M file(s)". }

    TFile.WriteAllText(P, '  if not Err then'#13#10, TEncoding.ANSI);
    System.SysUtils.DeleteFile(P + '.bak');
    Edits:= [MkRep(P, 1, 3, 12, 'GlyActive', 'glyActive')];
    Skipped:= -1;
    Touched:= TTextEditApplier.Apply(Edits, True { backups on }, Skipped);
    Check('all-skipped file is NOT counted as touched', (Touched = 0) and (Skipped = 1));
    Check('all-skipped file gets NO .bak', not TFile.Exists(P + '.bak'));

    { The write path re-serializes through a TStringList and forces CRLF, so an
      LF-only file is the sharpest probe for "rewritten with nothing applied". }
    TFile.WriteAllBytes(P, TEncoding.ANSI.GetBytes('aaa'#10'bbb'#10));
    Edits:= [MkRep(P, 1, 3, 12, 'GlyActive', 'glyActive')];
    Skipped:= -1;
    Touched:= TTextEditApplier.Apply(Edits, False, Skipped);
    Check('all-skipped file is byte-identical (LF endings survive)',
      (TFile.ReadAllText(P, TEncoding.ANSI) = 'aaa'#10'bbb'#10) and (Touched = 0));

    { ...while a file that really did change still gets its backup. }
    TFile.WriteAllText(P, '  glyActive:= 1;'#13#10, TEncoding.ANSI);
    System.SysUtils.DeleteFile(P + '.bak');
    Edits:= [MkRep(P, 1, 3, 12, 'GlyActive', 'glyActive')];
    Skipped:= -1;
    Touched:= TTextEditApplier.Apply(Edits, True, Skipped);
    Check('applied file still gets a .bak holding the original',
      (Touched = 1) and (Skipped = 0) and TFile.Exists(P + '.bak')
      and (Pos('glyActive:= 1;', TFile.ReadAllText(P + '.bak', TEncoding.ANSI)) > 0));  // dl:ok pos-for-contains@306e -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { --- v(PHASE A2): the stale-ANCHOR guard on the LINE kinds --------------
      The line kinds had no guard at all, which is how `document --qname
      --apply` run twice on one class nested the second block inside the first.
      The anchor is the declaration line; the guard requires that line to still
      hold the name AND to not be a comment. }

    { anchor holds -> insert applies }
    TFile.WriteAllText(P, 'unit u;'#13#10'procedure Ping;'#13#10, TEncoding.ANSI);
    Edits:= [MkAnchored(P, tekInsertLines, 1, 0, '/// <summary>x</summary>', 2, 'Ping')];
    Skipped:= -1;
    TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('anchored insert applies when the declaration is still at ExpectLine',
      (Pos('<summary>x</summary>'#13#10'procedure Ping;', After) > 0) and (Skipped = 0));  // dl:ok pos-for-contains@69b9 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { anchor moved (the name is on a DIFFERENT line now) -> dropped }
    TFile.WriteAllText(P, 'unit u;'#13#10'procedure Other;'#13#10'procedure Ping;'#13#10, TEncoding.ANSI);
    Edits:= [MkAnchored(P, tekInsertLines, 1, 0, '/// <summary>x</summary>', 2, 'Ping')];
    Skipped:= -1;
    TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('anchored insert SKIPPED when the declaration has moved off ExpectLine',
      (Pos('<summary>', After) = 0) and (Skipped = 1));  // dl:ok pos-for-contains@27ce -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { THE FILED DEFECT: the stale line now points INSIDE a doc block the last
      apply wrote, on a line that DOES contain the name. A substring test alone
      passes here; the comment test is what rejects it. }
    TFile.WriteAllText(P, 'unit u;'#13#10'/// Calls: Ping'#13#10'procedure Ping;'#13#10, TEncoding.ANSI);
    Edits:= [MkAnchored(P, tekInsertLines, 1, 0, '/// <summary>x</summary>', 2, 'Ping')];
    Skipped:= -1;
    TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('anchored insert SKIPPED when ExpectLine landed in a COMMENT that names the symbol',
      (Pos('<summary>', After) = 0) and (Skipped = 1));  // dl:ok pos-for-contains@27ce -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { whole-word, not substring: 'Ping' must not be satisfied by 'Pinger' }
    TFile.WriteAllText(P, 'unit u;'#13#10'procedure Pinger;'#13#10, TEncoding.ANSI);
    Edits:= [MkAnchored(P, tekInsertLines, 1, 0, '/// <summary>x</summary>', 2, 'Ping')];
    Skipped:= -1;
    TTextEditApplier.Apply(Edits, False, Skipped);
    Check('anchored guard matches WHOLE WORDS -- Pinger does not satisfy Ping', (Skipped = 1));

    { a DELETE+INSERT pair sharing one stale anchor must fail TOGETHER --
      otherwise the repair path deletes an existing comment and drops its
      replacement, which is worse than either half alone. }
    TFile.WriteAllText(P, 'unit u;'#13#10'/// old doc'#13#10'procedure Other;'#13#10'procedure Ping;'#13#10, TEncoding.ANSI);
    Edits:= [MkAnchored(P, tekDeleteLines, 2, 2, '', 3, 'Ping'),
             MkAnchored(P, tekInsertLines, 1, 0, '/// new doc', 3, 'Ping')];
    Skipped:= -1;
    Touched:= TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('a stale delete+insert PAIR is dropped together -- no half-applied repair',
      (Pos('/// old doc', After) > 0) and (Pos('/// new doc', After) = 0)  // dl:ok pos-for-contains@e6fd -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
      and (Skipped = 2) and (Touched = 0));

    { ... and the same pair applies in full when the anchor does hold. }
    TFile.WriteAllText(P, 'unit u;'#13#10'/// old doc'#13#10'procedure Ping;'#13#10, TEncoding.ANSI);
    Edits:= [MkAnchored(P, tekDeleteLines, 2, 2, '', 3, 'Ping'),
             MkAnchored(P, tekInsertLines, 1, 0, '/// new doc', 3, 'Ping')];
    Skipped:= -1;
    Touched:= TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('the same pair applies in FULL when the anchor holds (de-vacuator)',
      (Pos('/// new doc', After) > 0) and (Pos('/// old doc', After) = 0)  // dl:ok pos-for-contains@dbf9 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
      and (Skipped = 0) and (Touched = 1));

    { 2026-09-29: the doc-drift fixer emitted the SAME delete+insert pair twice
      for an overload pair (both rows resolved to overload 1 by name). Applied
      back-to-front, the second delete ran past the doc block and removed the
      DECLARATION below it. Overlapping deletes in one file are never a valid
      plan: the file's edits are refused whole and it is left as found. }
    TFile.WriteAllText(P, 'unit u;'#13#10'/// old doc'#13#10'procedure Ping;'#13#10'procedure Pong;'#13#10, TEncoding.ANSI);
    Edits:= [Mk(P, tekDeleteLines, 2, 0, 2, ''), Mk(P, tekInsertLines, 1, 0, 0, '/// new doc'),
             Mk(P, tekDeleteLines, 2, 0, 2, ''), Mk(P, tekInsertLines, 1, 0, 0, '/// new doc')];
    Skipped:= -1;
    Touched:= TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('a DUPLICATED delete+insert pair is refused whole -- the declaration survives',
      (Pos('procedure Ping;', After) > 0) and (Pos('/// old doc', After) > 0)  // dl:ok pos-for-contains@dc10 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
      and (Pos('/// new doc', After) = 0) and (Skipped = 4) and (Touched = 0));  // dl:ok magic-literal@4ed9, pos-for-contains@4ed9 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test; REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

    { Overlapping but not identical delete ranges: refused the same way. }
    TFile.WriteAllText(P, 'a'#13#10'b'#13#10'c'#13#10'd'#13#10, TEncoding.ANSI);
    Edits:= [Mk(P, tekDeleteLines, 1, 0, 2, ''), Mk(P, tekDeleteLines, 2, 0, 3, '')];
    Skipped:= -1;
    Touched:= TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('overlapping delete ranges are refused -- file left as found',
      (After = 'a'#13#10'b'#13#10'c'#13#10'd'#13#10) and (Skipped = 2) and (Touched = 0));

    { Positive control: ADJACENT, non-overlapping deletes still apply. }
    TFile.WriteAllText(P, 'a'#13#10'b'#13#10'c'#13#10'd'#13#10, TEncoding.ANSI);
    Edits:= [Mk(P, tekDeleteLines, 1, 0, 1, ''), Mk(P, tekDeleteLines, 2, 0, 3, '')];
    Skipped:= -1;
    Touched:= TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('adjacent non-overlapping deletes still apply (de-vacuator)',
      (After = 'd'#13#10) and (Skipped = 0) and (Touched = 1));

    { --- tekReplaceLines (autofix wave A0): Line..EndLine replaced by Text,
      guarded by ExpectText = the first line's full current content --- }

    { guarded multi-line replace: lines 2..3 become two new lines }
    TFile.WriteAllText(P, 'a'#13#10'bbb'#13#10'ccc'#13#10'd'#13#10, TEncoding.ANSI);
    Edits:= [MkLines(P, 2, 3, 'X'#13#10'Y'#13#10'Z', 'bbb')];
    Skipped:= -1;
    Touched:= TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('replace-lines swaps lines 2..3 for X,Y,Z when ExpectText holds',
      (After = 'a'#13#10'X'#13#10'Y'#13#10'Z'#13#10'd'#13#10) and (Skipped = 0) and (Touched = 1));

    { stale: the first line no longer holds ExpectText -> skipped, file as found }
    TFile.WriteAllText(P, 'a'#13#10'moved'#13#10'ccc'#13#10'd'#13#10, TEncoding.ANSI);
    Edits:= [MkLines(P, 2, 3, 'X', 'bbb')];
    Skipped:= -1;
    Touched:= TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('replace-lines SKIPPED when the first line does not hold ExpectText',
      (After = 'a'#13#10'moved'#13#10'ccc'#13#10'd'#13#10) and (Skipped = 1) and (Touched = 0));

    { one line -> several: Line = EndLine }
    TFile.WriteAllText(P, 'a'#13#10'b'#13#10, TEncoding.ANSI);
    Edits:= [MkLines(P, 1, 1, 'a1'#13#10'a2', 'a')];
    Skipped:= -1;
    TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('replace-lines with Line = EndLine expands one line into two',
      (After = 'a1'#13#10'a2'#13#10'b'#13#10) and (Skipped = 0));

    { applied back-to-front with an in-line replace BELOW it on another line }
    TFile.WriteAllText(P, 'l1'#13#10'l2'#13#10'l3'#13#10'x := 1;'#13#10, TEncoding.ANSI);
    Edits:= [MkLines(P, 1, 2, 'L', 'l1'), MkRep(P, 4, 1, 2, 'y', 'x')];
    Skipped:= -1;
    TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('replace-lines + a replace-in-line below both land (back-to-front)',
      (After = 'L'#13#10'l3'#13#10'y := 1;'#13#10) and (Skipped = 0));

    { the overlap check treats a replace-lines range like a delete range }
    TFile.WriteAllText(P, 'a'#13#10'b'#13#10'c'#13#10'd'#13#10, TEncoding.ANSI);
    Edits:= [MkLines(P, 1, 2, 'X', 'a'), Mk(P, tekDeleteLines, 2, 0, 3, '')];
    Skipped:= -1;
    Touched:= TTextEditApplier.Apply(Edits, False, Skipped);
    After:= TFile.ReadAllText(P, TEncoding.ANSI);
    Check('replace-lines overlapping a delete is refused whole -- file left as found',
      (After = 'a'#13#10'b'#13#10'c'#13#10'd'#13#10) and (Skipped = 2) and (Touched = 0));

    System.SysUtils.DeleteFile(P);
    System.SysUtils.DeleteFile(P + '.bak');

    { lane 142-cyc (CYC-C residue): EscapeUnfitForPascal -- literals only, comments verbatim }
    var Cp:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@fcca, magic-literal@fcca -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    try
      Check('pascal-escape: a cp1252-unfit char inside a literal becomes a #code',
        EscapeUnfitForPascal('const S = ''a'#$4E2D'b'';', Cp) = 'const S = ''a''#20013''b'';');
      Check('pascal-escape: a cp1252 char (e-acute) stays; only the unfit one is coded',
        EscapeUnfitForPascal('X := '''#$00E9#$4E2D''';', Cp) = 'X := '''#$00E9'''#20013;');
      Check('pascal-escape: a brace comment is verbatim and its quote opens no literal',
        EscapeUnfitForPascal('{ it''s '#$4E2D' } S = '''#$4E2D''';', Cp) = '{ it''s '#$4E2D' } S = #20013;');
      Check('pascal-escape: a // comment is verbatim to the line end, the next line is code',
        EscapeUnfitForPascal('// don''t '#$4E2D#13#10'S = '''#$4E2D''';', Cp) = '// don''t '#$4E2D#13#10'S = #20013;');
      Check('pascal-escape: a (* *) comment is verbatim',
        EscapeUnfitForPascal('(* ''x'' '#$4E2D' *)', Cp) = '(* ''x'' '#$4E2D' *)');
      Check('pascal-escape: an identifier char outside a literal is left for the caller to refuse',
        EscapeUnfitForPascal('G'#$4E2D': Integer;', Cp) = 'G'#$4E2D': Integer;');
      Check('pascal-escape: an escaped quote inside the literal is kept',
        EscapeUnfitForPascal('S = ''it''''s '#$4E2D''';', Cp) = 'S = ''it''''s ''#20013;');
      var ML:= 'S = ' + StringOfChar('''', 3) + #13#10#$4E2D#13#10 + StringOfChar('''', 3) + ';';
      Check('pascal-escape: a multi-line string is returned unchanged', EscapeUnfitForPascal(ML, Cp) = ML);
      Check('pascal-escape: pure ASCII text is unchanged',
        EscapeUnfitForPascal('S = ''abc''; { x }', Cp) = 'S = ''abc''; { x }');
    finally
      Cp.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('EXCEPTION ', E.ClassName, ': ', E.Message);
      Inc(GExc);
    end;
  end;
end;

procedure TDLT5cs2TextEditTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GRec:= FRec;
  GSeen:= nil;
  GExc:= 0;
  GTmp:= TDLTemp.NewTestDir('TDLT5cs2TextEditTest', 'script');
  RunScript;
  FRec.Add('no exception escaped the script', GExc = 0, 'exceptions: ' + IntToStr(GExc));
end;

procedure TDLT5cs2TextEditTest.TearDownFixture;
begin
  GRec:= nil;
  FRec.Free;
end;

procedure TDLT5cs2TextEditTest.TextEditCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TextEditCheck', [
    'delete-lines removed bbb+ccc',
    'insert-lines added NEW after aaa',
    'insert-in-line made "uses A, X;"',
    'multi-delete back-to-front kept l2+l4',
    'CRLF preserved',
    'replace-in-line unguarded still applies (legacy caller unaffected)',
    'replace-in-line applies when ExpectText matches',
    'replace-in-line SKIPPED when ExpectText does not match',
    'replace-in-line REJECTED when Col is past end-of-line (no append)',
    'one bad edit skipped does not block a good one',
    'all-skipped file is NOT counted as touched',
    'all-skipped file gets NO .bak',
    'all-skipped file is byte-identical (LF endings survive)',
    'applied file still gets a .bak holding the original',
    'anchored insert applies when the declaration is still at ExpectLine',
    'anchored insert SKIPPED when the declaration has moved off ExpectLine',
    'anchored insert SKIPPED when ExpectLine landed in a COMMENT that names the symbol',
    'anchored guard matches WHOLE WORDS -- Pinger does not satisfy Ping',
    'a stale delete+insert PAIR is dropped together -- no half-applied repair',
    'the same pair applies in FULL when the anchor holds (de-vacuator)',
    'a DUPLICATED delete+insert pair is refused whole -- the declaration survives',
    'overlapping delete ranges are refused -- file left as found',
    'adjacent non-overlapping deletes still apply (de-vacuator)',
    'replace-lines swaps lines 2..3 for X,Y,Z when ExpectText holds',
    'replace-lines SKIPPED when the first line does not hold ExpectText',
    'replace-lines with Line = EndLine expands one line into two',
    'replace-lines + a replace-in-line below both land (back-to-front)',
    'replace-lines overlapping a delete is refused whole -- file left as found',
    'pascal-escape: a cp1252-unfit char inside a literal becomes a #code',
    'pascal-escape: a cp1252 char (e-acute) stays; only the unfit one is coded',
    'pascal-escape: a brace comment is verbatim and its quote opens no literal',
    'pascal-escape: a // comment is verbatim to the line end, the next line is code',
    'pascal-escape: a (* *) comment is verbatim',
    'pascal-escape: an identifier char outside a literal is left for the caller to refuse',
    'pascal-escape: an escaped quote inside the literal is kept',
    'pascal-escape: a multi-line string is returned unchanged',
    'pascal-escape: pure ASCII text is unchanged',
    'no exception escaped the script'
  ]);
  TDUnitX.RegisterTestFixture(TDLT5cs2TextEditTest);

end.
