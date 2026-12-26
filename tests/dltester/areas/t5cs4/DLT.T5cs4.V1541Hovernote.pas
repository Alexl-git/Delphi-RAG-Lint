unit DLT.T5cs4.V1541Hovernote;

/// <summary>Twin of tests\plugin\run_v1541_HOVERNOTE.ps1: the hover note -- tokens, notes, columns, the empty-answer memo, the status-strip texts and layout (HoverNoteTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.HoverNote.pas), plus the runner's twelve IDE-wiring source pins W1-W12.</summary>
/// <remarks>85 tests: the 73 checks of HoverNoteTests.dpr (they replace the runner's H1 "every console check passed" and its 30 s harness limit) and W1-W12. Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_v1541_HOVERNOTE.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4V1541HovernoteTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program's checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4V1541HovernoteCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DragLint.Plugin.HoverNote;

const
  CHECKS = 85;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ADetail <> '' then ' (' + ADetail + ')' else ''), ACond);
end;

{ ---- HoverNoteTests.dpr declarations, verbatim ---- }

const
  { rows: 0 unit, 1 blank, 2-3 block comment, 4 code, 5 code, 6 directive, 7-9 multi-line string, 10 tail }
  SRC =
    'unit Demo;'#13#10 +
    '   '#13#10 +
    '{ first DoExport'#13#10 +
    '  second line }'#13#10 +
    'function DoExport(const A: Integer): string; override;'#13#10 +
    '  X := ''it''''s text'' + #13 + $FF + 1.5E+3; // tail note'#13#10 +
    '{$IFDEF WIN64} for I:= 1..9 do Y:= &begin;'#13#10 +
    '  S:= '''''''#13#10 +
    '    body ''quoted'' word'#13#10 +
    '    '''''';'#13#10 +
    'end.';

procedure TokenIs(const AName: string; ARow, ACol: Integer; AKind: TDLTokenKind; const AText: string);
var
  T: TDLToken;
begin
  T:= DLTokenInText(SRC, ARow, ACol);
  Check(AName, (T.Kind = AKind) and (T.Text = AText), Format('got %s "%s" %d..%d', [DLTokenKindName(T.Kind), T.Text, T.Start0, T.End0]));
end;

procedure TestTokens;
var
  T: TDLToken;
begin
  TokenIs('T1 keyword at column 0'                     , 0, 0 , htkKeyword , 'unit');
  TokenIs('T2 identifier'                              , 0, 6 , htkIdent   , 'Demo');
  TokenIs('T3 blank row'                               , 1, 1 , htkBlank   , '');
  TokenIs('T4 word in a block comment'                 , 2, 10, htkInComment, 'DoExport');
  TokenIs('T5 second row of a block comment'           , 3, 3 , htkInComment, 'second');
  TokenIs('T6 the SAME name in code is an identifier'  , 4, 12, htkIdent   , 'DoExport');
  TokenIs('T7 reserved type word'                      , 4, 38, htkKeyword , 'string');  // dl:ok large-magic-number@3a09 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  TokenIs('T8 directive word'                          , 4, 47, htkDirective, 'override');  // dl:ok large-magic-number@9757 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  TokenIs('T9 two-character operator'                  , 5, 5 , htkOperator, ':=');
  TokenIs('T10 word in a string with a doubled quote'  , 5, 14, htkInString, 'text');
  TokenIs('T11 operator after the string'              , 5, 20, htkOperator, '+');
  TokenIs('T12 character constant'                     , 5, 22, htkInString, '#13');  // dl:ok large-magic-number@1e61 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  TokenIs('T13 hex number'                             , 5, 28, htkNumber  , '$FF');  // dl:ok large-magic-number@cbcf -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  TokenIs('T14 real number'                            , 5, 36, htkNumber  , '1.5E+3');  // dl:ok large-magic-number@7c41 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  TokenIs('T15 line comment'                           , 5, 46, htkInComment, 'tail');  // dl:ok large-magic-number@d73c -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  TokenIs('T16 blank inside a comment'                 , 5, 44, htkBlank   , '');  // dl:ok large-magic-number@fe39 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  TokenIs('T17 compiler directive'                     , 6, 3 , htkInCompilerDirective, 'IFDEF');
  TokenIs('T18 range start is one digit'               , 6, 23, htkNumber  , '1');  // dl:ok large-magic-number@d4b8 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  TokenIs('T19 range operator'                         , 6, 24, htkOperator, '..');
  TokenIs('T20 escaped keyword is an identifier'       , 6, 37, htkIdent   , '&begin');  // dl:ok large-magic-number@c64c -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  TokenIs('T21 word in a multi-line string'            , 8, 11, htkInString, 'quoted');
  TokenIs('T22 code after a multi-line string'         , 10, 1, htkKeyword , 'end');
  TokenIs('T23 past the end of the line'               , 0, 40, htkBlank   , '');  // dl:ok large-magic-number@c903 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  TokenIs('T24 past the end of the file'               , 971, 0, htkBlank  , '');  // dl:ok large-magic-number@fa53 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  TokenIs('T25 last character of the file'             , 10, 3, htkOperator, '.');
  T:= DLTokenInText(SRC, 4, 12);  // dl:ok magic-literal@c0c0 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('T26 the span is the identifier', (T.Start0 = 9) and (T.End0 = 17), Format('%d..%d', [T.Start0, T.End0]));  // dl:ok large-magic-number@59ec, magic-literal@59ec -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  T:= DLTokenInText(SRC, 0, 40);  // dl:ok large-magic-number@e22b, magic-literal@e22b -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('T27 the blank past a line starts at its end and has no end', (T.Start0 = 10) and (T.End0 = MaxInt), Format('%d..%d', [T.Start0, T.End0]));  // dl:ok magic-literal@ee40 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  T:= DLCaretTokenInText(SRC, 4, 17);  // dl:ok large-magic-number@2438, magic-literal@2438 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('T28 a caret just after a name is on that name', (T.Kind = htkIdent) and (T.Text = 'DoExport'), T.Text);
  Check('T29 control: the POINTER just after it is on the parenthesis', DLTokenInText(SRC, 4, 17).Text = '(');  // dl:ok large-magic-number@bc44, magic-literal@bc44 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('T30 empty source', DLTokenInText('', 0, 0).Kind = htkBlank);
end;

procedure NoteIs(const AName: string; ARow, ACol: Integer; const AText: string);
var
  N: string;
begin
  N:= DLEmptyAnswerNote(DLTokenInText(SRC, ARow, ACol));
  Check(AName, N = AText, N);
end;

procedure TestNotes;
var
  Long: TDLToken;
begin
  NoteIs('N1 identifier'        , 4, 12 , 'drag-lint: ''DoExport'' is not indexed');
  NoteIs('N2 keyword'           , 4, 0  , 'drag-lint: ''function'' (keyword)');
  NoteIs('N3 comment'           , 2, 10 , 'drag-lint: ''DoExport'' (in a comment)');
  NoteIs('N4 string'            , 5, 14 , 'drag-lint: ''text'' (in a string)');
  NoteIs('N5 number'            , 5, 28 , 'drag-lint: ''$FF'' (number)');  // dl:ok large-magic-number@ed66 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  NoteIs('N6 operator'          , 5, 5  , 'drag-lint: '':='' (operator)');
  NoteIs('N7 blank row'         , 1, 0  , 'drag-lint: <SPACE> is under the cursor');
  NoteIs('N8 past end of line'  , 0, 99 , 'drag-lint: <SPACE> is under the cursor');  // dl:ok large-magic-number@53c4 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  NoteIs('N9 past end of file'  , 825, 20, 'drag-lint: <SPACE> is under the cursor');  // dl:ok large-magic-number@7158 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  NoteIs('N10 directive'        , 4, 47 , 'drag-lint: ''override'' (directive)');  // dl:ok large-magic-number@d0bb -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('N11 announce names the asked token', DLHoverAnnounceNote(DLTokenInText(SRC, 4, 12)) = 'drag-lint: hover DoExport...',  // dl:ok magic-literal@b675 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    DLHoverAnnounceNote(DLTokenInText(SRC, 4, 12)));  // dl:ok magic-literal@5ab9 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('N12 announce of a blank', DLHoverAnnounceNote(DLTokenInText(SRC, 1, 0)) = 'drag-lint: <SPACE> is under the cursor');
  Long     := DLTokenInText(StringOfChar('a', 200), 0, 5);  // dl:ok large-magic-number@b53b, magic-literal@b53b -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('N13 a very long token is cut', Length(DLEmptyAnswerNote(Long)) < 110, IntToStr(Length(DLEmptyAnswerNote(Long))));  // dl:ok large-magic-number@4420, magic-literal@4420 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

procedure TestColumns;
var
  C: Integer;
begin
  Check('C1 gutter: left of the code', (DLColumnAt(39, 40, 8, 1, C) = hcvGutter) and (C = -1), IntToStr(C));  // dl:ok large-magic-number@fe88, magic-literal@fe88 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('C2 first pixel of the code is column 0', (DLColumnAt(40, 40, 8, 1, C) = hcvText) and (C = 0), IntToStr(C));  // dl:ok large-magic-number@ca54, magic-literal@ca54 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('C3 last pixel of a cell', (DLColumnAt(47, 40, 8, 1, C) = hcvText) and (C = 0), IntToStr(C));  // dl:ok large-magic-number@fae1, magic-literal@fae1 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('C4 column 9', (DLColumnAt(40 + 9 * 8 + 3, 40, 8, 1, C) = hcvText) and (C = 9), IntToStr(C));  // dl:ok large-magic-number@e600, magic-literal@e600 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('C5 scrolled 20 columns to the right', (DLColumnAt(40 + 9 * 8, 40, 8, 21, C) = hcvText) and (C = 29), IntToStr(C));  // dl:ok large-magic-number@7985, magic-literal@7985 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('C6 no char width: no cell', (DLColumnAt(100, 40, 0, 1, C) = hcvNoGrid) and (C = -1), IntToStr(C));  // dl:ok large-magic-number@a948, magic-literal@a948 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('C7 no left column: no cell', (DLColumnAt(100, 40, 8, 0, C) = hcvNoGrid) and (C = -1), IntToStr(C));  // dl:ok large-magic-number@4347, magic-literal@4347 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

procedure TestMemo;
var
  M: TDLEmptyMemo;
  T: TDLToken;
begin
  M.Clear;  // dl:ok maybe-used-before-assignment@890d -- REVIEWED 2026-12-07 DTEST5C: false positive on a var / out argument the callee assigns; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  T:= DLTokenInText(SRC, 4, 12);  // dl:ok magic-literal@c0c0 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('M1 nothing remembered', not M.Holds('a.pas', 4, 12, 1));  // dl:ok maybe-used-before-assignment@1217 -- REVIEWED 2026-12-07 DTEST5C: false positive on a var / out argument the callee assigns; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  M.Remember('a.pas', 4, T, 1);
  Check('M2 the same token is not asked again', M.Holds('A.PAS', 4, 16, 1));
  Check('M3 control: the next token IS asked', not M.Holds('a.pas', 4, 17, 1));  // dl:ok large-magic-number@0cf6 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('M4 control: another row IS asked', not M.Holds('a.pas', 5, 12, 1));
  Check('M5 control: another file IS asked', not M.Holds('b.pas', 4, 12, 1));
  Check('M6 an index job finished: asked again', not M.Holds('a.pas', 4, 12, 2));
  M.Clear;
  Check('M7 re-dwell: asked again', not M.Holds('a.pas', 4, 12, 1));
  M.Remember('a.pas', 971, DLTokenInText(SRC, 971, 0), 1);  // dl:ok large-magic-number@0915, magic-literal@0915 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('M8 past the end of the file is one place', M.Holds('a.pas', 971, 300, 1));  // dl:ok large-magic-number@866a -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

procedure TextsAre(const AName: string; const AJob: TDLStripJob; const ANote, ALeft, AProgress: string);
var
  L, P: string;
begin
  DLStripTexts(AJob, ANote, 'drag-lint: idle', L, P);
  Check(AName, (L = ALeft) and (P = AProgress), Format('left="%s" progress="%s"', [L, P]));
end;

procedure TestStripTexts;
const
  NOTE = 'drag-lint: ''DoExport'' is not indexed';
var
  Idle, Idx, Lint: TDLStripJob;
begin
  Idle := Default(TDLStripJob);
  Idx  := Default(TDLStripJob);
  Idx.Running:= True;
  Idx.IsIndex:= True;
  Idx.Title  := 'Reindex drag-lint';
  Idx.Percent:= 42;
  Idx.Phase  := 'parse';
  Lint       := Idx;
  Lint.IsIndex:= False;
  Lint.Title := 'Lint all';
  TextsAre('S1 idle, no note'                    , Idle, ''  , 'drag-lint: idle', '');
  TextsAre('S2 idle, note'                       , Idle, NOTE, NOTE, '');
  TextsAre('S3 index job + note: both'           , Idx , NOTE, NOTE, 'reindexing... 42% parse');
  TextsAre('S4 index job, no note: as before'    , Idx , ''  , '', 'Reindex drag-lint  42%  parse');
  TextsAre('S5 other job + note: both'           , Lint, NOTE, NOTE, 'Lint all  42%  parse');
  Idx.Percent:= -1;
  TextsAre('S6 index job, unknown percent + note', Idx , NOTE, NOTE, 'reindexing...');
  TextsAre('S7 unknown percent, no note'         , Idx , ''  , '', 'Reindex drag-lint  ...');
  Idx.Beat   := 'files 10/20';
  TextsAre('S8 heartbeat + note'                 , Idx , NOTE, NOTE, 'reindexing... [files 10/20]');
  TextsAre('S9 heartbeat, no note'               , Idx , ''  , '', 'Reindex drag-lint  [files 10/20]');
end;

procedure TestLayout;
var
  L: TDLStripLayout;
  W: Integer;
  Ok: Boolean;
begin
  L:= DLStripLayout(1000, 200, 150, True);  // dl:ok large-magic-number@e5dc, magic-literal@e5dc -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('L1 wide: note, progress, depth and bar all at full width',
    (L.NoteWidth = 200) and (L.ProgressWidth = 150) and (L.DepthWidth = 80) and (L.BarWidth = 150),  // dl:ok large-magic-number@c4f7, magic-literal@c4f7 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Format('%d %d %d %d', [L.NoteWidth, L.ProgressWidth, L.DepthWidth, L.BarWidth]));
  Check('L2 the progress is NEXT TO the note', L.ProgressLeft = L.NoteLeft + L.NoteWidth + 10, IntToStr(L.ProgressLeft));  // dl:ok magic-literal@7e05 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  L:= DLStripLayout(500, 400, 150, False);  // dl:ok large-magic-number@1630, magic-literal@1630 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('L3 narrower: the note is cut first, the progress and the bar are whole',
    (L.NoteWidth > 0) and (L.NoteWidth < 400) and (L.ProgressWidth = 150) and (L.BarWidth = 150),  // dl:ok large-magic-number@dfd0, magic-literal@dfd0 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Format('%d %d %d', [L.NoteWidth, L.ProgressWidth, L.BarWidth]));
  L:= DLStripLayout(260, 400, 150, True);  // dl:ok large-magic-number@034c, magic-literal@034c -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('L4 narrow: no note, no bar, the progress text is whole', (L.NoteWidth = 0) and (L.ProgressWidth = 150),  // dl:ok large-magic-number@9bca, magic-literal@9bca -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Format('%d %d %d', [L.NoteWidth, L.ProgressWidth, L.BarWidth]));
  Ok:= True;
  for W:= 100 to 1200 do  // dl:ok large-magic-number@601b, magic-literal@601b -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  begin
    L:= DLStripLayout(W, 300, 120, True);  // dl:ok large-magic-number@a777, magic-literal@a777 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    { whatever is shown, nothing overlaps and the progress is there }
    if (L.ProgressWidth <= 0) or (L.ProgressLeft + L.ProgressWidth > L.CancelLeft) then Ok:= False;
    if (L.NoteWidth < 300) and (L.NoteWidth > 0) and (L.ProgressWidth < 120) then Ok:= False;  // dl:ok large-magic-number@3a38, magic-literal@3a38 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    if (L.DepthWidth > 0) and (L.ProgressLeft + L.ProgressWidth > L.DepthLeft) then Ok:= False;
    if (L.BarWidth > 0) and (L.DepthWidth > 0) and (L.DepthLeft + L.DepthWidth > L.BarLeft) then Ok:= False;
    if not Ok then Break;
  end;
  Check('L5 100..1200 px: progress always shown, never covered, whole while a cut note is shown', Ok, 'W=' + IntToStr(W));
  L:= DLStripLayout(600, 300, 0, False);  // dl:ok large-magic-number@8be8, magic-literal@8be8 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('L6 idle: no progress, no bar, the note whole', (L.ProgressWidth = 0) and (L.BarWidth = 0) and (L.NoteWidth = 300),  // dl:ok large-magic-number@8862, magic-literal@8862 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Format('%d %d %d', [L.ProgressWidth, L.BarWidth, L.NoteWidth]));
end;

/// <summary>HoverNoteTests.dpr main block, verbatim apart from the console output.</summary>
procedure RunProgram;

begin
  try
    TestTokens;
    TestNotes;
    TestColumns;
    TestMemo;
    TestStripTexts;
    TestLayout;
  except
    on E: Exception do
      S3Check('unhandled ' + E.ClassName + ': ' + E.Message, False);
  end;
end;

/// <summary>The runner's W section: IDE wiring source pins (the IDE itself is not driven).</summary>
procedure RunWiring;
const
  PLUG = 'src\delphi-plugin\';
begin
  var Ht: string:= TFile.ReadAllText(TDLPaths.Repo(PLUG + 'DragLint.Plugin.HoverTracker.pas'));
  var Ed: string:= TFile.ReadAllText(TDLPaths.Repo(PLUG + 'DragLint.Plugin.Editor.pas'));
  var Sb: string:= TFile.ReadAllText(TDLPaths.Repo(PLUG + 'DragLint.Plugin.StatusBar.pas'));
  var Jq: string:= TFile.ReadAllText(TDLPaths.Repo(PLUG + 'DragLint.Plugin.JobQueue.pas'));
  var Dpk: string:= TFile.ReadAllText(TDLPaths.Repo(PLUG + 'dclDragLintWizard.dpk'));
  var Dproj: string:= TFile.ReadAllText(TDLPaths.Repo(PLUG + 'dclDragLintWizard.dproj'));
  var Tick: string:= TRegEx.Match(Ht, '(?s)procedure TDragLintHoverHelper\.OnTick.*?\r?\nend; // procedure', [roIgnoreCase]).Value;
  Check('W1 the package builds HoverNote (dpk + dproj)', Dpk.Contains('DragLint.Plugin.HoverNote in') and Dproj.Contains('DragLint.Plugin.HoverNote.pas'));
  Check('W2 the old text is gone from both hover paths; both take the empty-answer text from HoverNote',
    not Ht.Contains('nothing indexed at the cursor') and not Ed.Contains('nothing indexed at the cursor') and
    Ht.Contains('DLEmptyAnswerNote(') and Ed.Contains('DLEmptyAnswerNote('));
  Check('W3 the dwell never reads the caret: no EditView.Position in OnTick (control: the caret-panel link still does)',
    (Tick.Length > 0) and not TRegEx.IsMatch(Tick, '\.Position\.', [roIgnoreCase]) and TRegEx.IsMatch(Ht, 'EditView\.Position\.Row', [roIgnoreCase]),
    'tick=' + IntToStr(Tick.Length));
  Check('W4 the cell comes from the editor UNDER THE POINTER (its own state and view), not from the painter globals',
    Ht.Contains('GetEditorState(') and Ht.Contains('.LogicalLineNum') and Ht.Contains('DLColumnAt(') and
    not TRegEx.IsMatch(Ht, 'GGutter(AnchorLine|AnchorTopY|TextLeft|CharWidth|LineHeight)', [roIgnoreCase]));
  Check('W5 no cell = no question: the tick exits on a cell that is not text before any request',
    TRegEx.IsMatch(Tick, '(?s)Cell\.Verdict\s*<>\s*hcvText.*RequestHoverBundleAsync', [roIgnoreCase]));
  Check('W6 an empty answer is remembered, held per tick, and dropped by a re-dwell',
    Ht.Contains('FEmpty.Remember(') and Ht.Contains('FEmpty.Holds(') and
    TRegEx.IsMatch(Ht, '(?s)procedure TDragLintHoverHelper\.ResetState;.*?FEmpty\.Clear', [roIgnoreCase]));
  Check('W7 an empty answer is never cached under FLastLspKey',
    TRegEx.IsMatch(Ht, 'FLastLspKey\s*:= if AMarkdown <> '''' then FInflightKey else ''''', [roIgnoreCase]));
  Check('W8 the queue counts finished index jobs and names the running kind',
    Jq.Contains('CurrentKind') and Jq.Contains('IndexGeneration') and TRegEx.IsMatch(Jq, 'Inc\(FState\.IndexGeneration\)', [roIgnoreCase]));
  Check('W9 the strip composes both texts and lays them out by HoverNote', Sb.Contains('DLStripTexts(') and Sb.Contains('DLStripLayout('));
  Check('W10 the dwell telemetry names source, pointer, grid and token',
    TRegEx.IsMatch(Ht, 'src=%s x=%d y=%d', [roIgnoreCase]) and TRegEx.IsMatch(Ht, 'tok=%s', [roIgnoreCase]));
  Check('W11 the announce names the asked token (no caret announce left in the dwell)',
    Ht.Contains('DLHoverAnnounceNote(') and not Tick.Contains('AnnounceHoverStart'));
  Check('W12 an engine error is not reported as not indexed',
    TRegEx.IsMatch(Ht, '(?s)hvsUnsupported.{0,400}engine could not answer', [roIgnoreCase]));
end;

procedure TDLT5cs4V1541HovernoteTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunProgram;
    RunWiring;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4V1541HovernoteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4V1541HovernoteTest.T5cs4V1541HovernoteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4V1541HovernoteCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4V1541HovernoteTest);

end.
