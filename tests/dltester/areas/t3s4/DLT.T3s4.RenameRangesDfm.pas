unit DLT.T3s4.RenameRangesDfm;

/// <summary>Twin of run_rename_ranges_dfm.ps1. Two rename defects from the LSP review (2026-10-23): (1) `rename --kind symbol --json` reports every edit AT the identifier it replaces (global function, method, property, field, type); (2) renaming an event handler rewrites `OnClick = Name` in the form's text .dfm, a non-handler rename leaves the .dfm byte-identical, a handler bound in a BINARY .dfm is refused (exit 2, names the .dfm, says binary), and a ref whose line shifted after indexing is refused ("out of date").</summary>
/// <remarks>The runner's per-edit "range ... replaces" Check lines (one per edit the engine prints) are one test per case here ("every edit range replaces its old name"; the case with its edit count is in the failure text), so the twin has 56 tests for the runner's 39 fixed checks plus its per-edit ones. DRAGLINT_RENAME_TEST_UNGATED=1 is set for the fixture (the runner does the same: these fixtures do not compile) and restored after. Spawned hermetic engine. Category t3s4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_ranges_dfm.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s4')]
  TDLT3s4RenameRangesDfmTest = class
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
    procedure T1RenameRangesDfmCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s4.Common;

type
  /// <summary>The Fixture record of the runner: its folder, source folder and index DB.</summary>
  TRFix = record
    Dir: string;
    Src: string;
    Db: string;
  end;

  /// <summary>Edits of a rename --json answer and whether every one sits at its old text.</summary>
  TRanges = record
    Count: Integer;
    Bad: string;
    Parsed: Boolean;
    DfmEdits: Integer;
  end;

const
  CASE_Q = 0;
  CASE_TO = 1;
  CASE_MIN = 2;
  CASES: array[0..4] of array[0..2] of string = (('Unit1.Compute', 'Compute2', '3'), ('Unit1.TForm1.Helper', 'Helper2', '3'),
    ('Unit1.TForm1.Count', 'Count2', '2'), ('Unit1.TForm1.FCount', 'FCount2', '2'), ('Unit1.TShape1', 'TShape2', '2'));
  FORMS: array[0..2] of array[0..1] of string = (('--kind symbol --json', '--kind|symbol|--name|Unit2.TForm2.Button2Click|--to|GoClick|--json'),
    ('--kind symbol --apply', '--kind|symbol|--name|Unit2.TForm2.Button2Click|--to|GoClick|--apply'),
    ('legacy --qname', '--qname|Unit2.TForm2.Button2Click|--to|GoClick'));

function Unit1Text: string;
begin
  Result:= TT3s4.Lines(['unit Unit1;', '', 'interface', '', 'uses', '  Classes;', '', 'type', '  TShape1 = class', '  end;', '',
    '  TForm1 = class(TComponent)', '  private', '    FCount: Integer;', '  published', '    procedure Button1Click(Sender: TObject);',
    '    procedure Helper;', '    property Count: Integer read FCount;', '  end;', '', 'function Compute(A: Integer): Integer;', '', 'implementation', '',
    'function Compute(A: Integer): Integer;', 'begin', '  Result:= A;', 'end;', '', 'procedure TForm1.Button1Click(Sender: TObject);', 'var',
    '  S: TShape1;', 'begin', '  S:= nil;', '  Helper;', '  FCount:= Compute(FCount) + Count;', 'end;', '', 'procedure TForm1.Helper;', 'begin', 'end;', '', 'end.']);
end;

function Dfm1Text: string;
begin
  Result:= TT3s4.Lines(['object Form1: TForm1', '  Left = 0', '  Top = 0', '  object Button1: TButton', '    Left = 8', '    OnClick = Button1Click', '  end', 'end']);
end;

function Unit2Text: string;
begin
  Result:= TT3s4.Lines(['unit Unit2;', '', 'interface', '', 'uses', '  Classes;', '', 'type', '  TForm2 = class(TComponent)', '  published',
    '    procedure Button2Click(Sender: TObject);', '  end;', '', 'implementation', '', 'procedure TForm2.Button2Click(Sender: TObject);', 'begin', 'end;', '', 'end.']);
end;
function BinaryDfm: TBytes;
begin
  Result:= [$FF, $0A, $00] + TEncoding.ASCII.GetBytes('TFORM2') + [0] + [$30, $10] + [0, 0, 0, 0] + TEncoding.ASCII.GetBytes('TPF0') + [6] +  // dl:ok magic-literal@eb7c -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    TEncoding.ASCII.GetBytes('TForm2') + [5] + TEncoding.ASCII.GetBytes('Form2') + [7] + TEncoding.ASCII.GetBytes('OnClick') + [7, 12] +  // dl:ok magic-literal@2ed2 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    TEncoding.ASCII.GetBytes('Button2Click') + [0, 0];
end;

/// <summary>The runner's New-Fixture: sources, a binary .dfm, an index of the source folder.</summary>
function NewFixture(pFx: TC4Fx; pRec: TC4Rec; const pName: string): TRFix;
begin
  Result.Dir:= pFx.P(pName);
  Result.Src:= Result.Dir + '\src';
  TDirectory.CreateDirectory(Result.Src);
  TT3s4.PutAscii(Result.Src + '\Unit1.pas', Unit1Text);
  TT3s4.PutAscii(Result.Src + '\Unit1.dfm', Dfm1Text);
  TT3s4.PutAscii(Result.Src + '\Unit2.pas', Unit2Text);
  TFile.WriteAllBytes(Result.Src + '\Unit2.dfm', BinaryDfm);
  Result.Db:= Result.Dir + '\idx.sqlite';
  var R: TDLProcResult:= TT3s4.EngIn(pFx, Result.Dir, ['index', Result.Src, '--db', Result.Db]);
  pRec.Add(pName + ' index exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
end;

/// <summary>The runner's Run-Rename: the verb with --db appended, stdout apart from stderr.</summary>
function RunRename(pFx: TC4Fx; const pFixture: TRFix; const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['rename'];
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--db', pFixture.Db];
  Result:= TT3s4.EngIn(pFx, pFixture.Dir, A);
end;

/// <summary>The runner's Check-Ranges: every edit's (line, col, len(old)) slice of its file must BE old.</summary>
function CheckRanges(const pStdOut: string): TRanges;
begin
  Result:= Default(TRanges);
  var B: Integer:= pStdOut.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pStdOut.Substring(B));
  try
    if J is not TJSONArray then
      Exit;
    Result.Parsed:= TJSONArray(J).Count > 0;
    for var E: TJSONValue in TJSONArray(J) do
    begin
      Inc(Result.Count);
      var F: string:= C4Str(E, 'file');
      var Old: string:= C4Str(E, 'old');
      var Ln: Integer:= C4Int(E, 'line');
      var Col: Integer:= C4Int(E, 'col');
      if F.EndsWith('Unit1.dfm', True) then
        Inc(Result.DfmEdits);
      var Txt: string:= '';
      var Lines: TArray<string>:= TFile.ReadAllLines(F, TEncoding.ASCII);
      if InRange(Ln, 1, Length(Lines)) and (Col >= 1) and (Col - 1 + Old.Length <= Lines[Ln - 1].Length) then
        Txt:= Lines[Ln - 1].Substring(Col - 1, Old.Length);
      if Txt <> Old then
        Result.Bad:= Result.Bad + Format(' %s:%d:%d wants ''%s'' found ''%s''', [TPath.GetFileName(F), Ln, Col, Old, Txt]);
    end;
  finally
    J.Free;
  end;
end;

procedure TDLT3s4RenameRangesDfmTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s4rangesdfm');
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    var R1: TRFix:= NewFixture(Fx, FRec, 'R');
    for var C: Integer:= 0 to High(CASES) do
    begin
      var R: TDLProcResult:= RunRename(Fx, R1, ['--kind', 'symbol', '--name', CASES[C][CASE_Q], '--to', CASES[C][CASE_TO], '--json']);
      FRec.Add(CASES[C][CASE_Q] + ' --json exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
      var Rg: TRanges:= CheckRanges(R.StdOut);
      FRec.Add(CASES[C][CASE_Q] + ' --json parses to edits', Rg.Parsed, 'count=' + IntToStr(Rg.Count));
      FRec.Add(CASES[C][CASE_Q] + ' every edit range replaces its old name', Rg.Parsed and (Rg.Bad = ''), Rg.Bad);
      FRec.Add(CASES[C][CASE_Q] + ' has >= ' + CASES[C][CASE_MIN] + ' edits', Rg.Count >= StrToInt(CASES[C][CASE_MIN]), 'count=' + IntToStr(Rg.Count));
    end;

    var H: TRFix:= NewFixture(Fx, FRec, 'H');
    var R: TDLProcResult:= RunRename(Fx, H, ['--kind', 'symbol', '--name', 'Unit1.TForm1.Button1Click', '--to', 'OkClick', '--json']);
    FRec.Add('handler --json exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    var Rg: TRanges:= CheckRanges(R.StdOut);
    FRec.Add('handler --json parses to edits', Rg.Parsed, 'count=' + IntToStr(Rg.Count));
    FRec.Add('handler every edit range replaces its old name', Rg.Parsed and (Rg.Bad = ''), Rg.Bad);
    FRec.Add('handler --json carries a Unit1.dfm edit', Rg.DfmEdits = 1, 'dfm edits=' + IntToStr(Rg.DfmEdits));
    R:= RunRename(Fx, H, ['--kind', 'symbol', '--name', 'Unit1.TForm1.Button1Click', '--to', 'OkClick', '--apply', '--no-backup']);
    FRec.Add('handler --apply exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
    var Dfm: string:= TFile.ReadAllText(H.Src + '\Unit1.dfm');
    var Pas: string:= TFile.ReadAllText(H.Src + '\Unit1.pas');
    FRec.Add('dfm binding is OnClick = OkClick', C4Cnt(Dfm, 'OnClick = OkClick\r\n') > 0, Dfm);
    FRec.Add('no stale Button1Click in dfm', C4Cnt(Dfm, 'Button1Click') = 0, Dfm);
    FRec.Add('pas decl renamed', C4Cnt(Pas, 'procedure OkClick\(Sender: TObject\);') > 0, Pas);
    FRec.Add('pas impl header renamed', C4Cnt(Pas, 'procedure TForm1\.OkClick\(Sender: TObject\);') > 0, Pas);
    FRec.Add('dfm still CRLF, no lone LF', not C4Rx(Dfm, '[^'#13']'#10), Dfm);

    var N: TRFix:= NewFixture(Fx, FRec, 'N');
    var DfmBefore: TBytes:= TFile.ReadAllBytes(N.Src + '\Unit1.dfm');
    R:= RunRename(Fx, N, ['--kind', 'symbol', '--name', 'Unit1.TForm1.Helper', '--to', 'Helper2', '--apply', '--no-backup']);
    FRec.Add('non-handler --apply exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('dfm byte-identical', C4SameBytes(DfmBefore, TFile.ReadAllBytes(N.Src + '\Unit1.dfm')));
    FRec.Add('pas Helper renamed', C4Cnt(TFile.ReadAllText(N.Src + '\Unit1.pas'), 'procedure TForm1\.Helper2;') > 0);

    var B: TRFix:= NewFixture(Fx, FRec, 'B');
    var Before: string:= TT3s4.AllHash(B.Src);
    for var F: Integer:= 0 to High(FORMS) do
    begin
      R:= RunRename(Fx, B, FORMS[F][1].Split(['|']));
      FRec.Add('B ' + FORMS[F][0] + ' exits 2', R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
      FRec.Add('B ' + FORMS[F][0] + ' names Unit2.dfm', C4Rx(R.Both, 'Unit2\.dfm'), R.Both);
      FRec.Add('B ' + FORMS[F][0] + ' says binary', C4Rx(R.Both, 'binary'), R.Both);
    end;
    FRec.Add('B sources unchanged', TT3s4.AllHash(B.Src) = Before);
    R:= RunRename(Fx, B, ['--kind', 'symbol', '--name', 'Unit1.TForm1.Helper', '--to', 'Helper2', '--json']);
    FRec.Add('B unrelated rename not refused', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));

    var S: TRFix:= NewFixture(Fx, FRec, 'S');
    var Sp: string:= S.Src + '\Unit1.pas';
    TT3s4.PutAscii(Sp, TT3s4.Txt(Sp).Replace('implementation'#13#10, 'implementation'#13#10'// shifted'#13#10));
    Before:= TT3s4.AllHash(S.Src);
    R:= RunRename(Fx, S, ['--kind', 'symbol', '--name', 'Unit1.Compute', '--to', 'Compute2', '--json']);
    FRec.Add('S --json exits 2', R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('S --json says out of date', C4Rx(R.Both, 'out of date'), R.Both);
    R:= RunRename(Fx, S, ['--kind', 'symbol', '--name', 'Unit1.Compute', '--to', 'Compute2', '--apply', '--no-backup']);
    FRec.Add('S --apply exits 2', R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('S --apply says out of date', C4Rx(R.Both, 'out of date'), R.Both);
    FRec.Add('S sources unchanged', TT3s4.AllHash(S.Src) = Before);
    R:= RunRename(Fx, R1, ['--kind', 'symbol', '--name', 'Unit1.Compute', '--to', 'Compute2', '--apply', '--no-backup']);
    FRec.Add('R unshifted Compute --apply exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('R unshifted Compute fully renamed', C4Cnt(TFile.ReadAllText(R1.Src + '\Unit1.pas'), '\bCompute\b') = 0);
  finally
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
    Fx.Free;
  end;
end;

procedure TDLT3s4RenameRangesDfmTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s4RenameRangesDfmTest.T1RenameRangesDfmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameRangesDfmCheck', ['R index exits 0',
    'Unit1.Compute --json exits 0', 'Unit1.Compute --json parses to edits', 'Unit1.Compute every edit range replaces its old name', 'Unit1.Compute has >= 3 edits',
    'Unit1.TForm1.Helper --json exits 0', 'Unit1.TForm1.Helper --json parses to edits', 'Unit1.TForm1.Helper every edit range replaces its old name', 'Unit1.TForm1.Helper has >= 3 edits',
    'Unit1.TForm1.Count --json exits 0', 'Unit1.TForm1.Count --json parses to edits', 'Unit1.TForm1.Count every edit range replaces its old name', 'Unit1.TForm1.Count has >= 2 edits',
    'Unit1.TForm1.FCount --json exits 0', 'Unit1.TForm1.FCount --json parses to edits', 'Unit1.TForm1.FCount every edit range replaces its old name', 'Unit1.TForm1.FCount has >= 2 edits',
    'Unit1.TShape1 --json exits 0', 'Unit1.TShape1 --json parses to edits', 'Unit1.TShape1 every edit range replaces its old name', 'Unit1.TShape1 has >= 2 edits',
    'H index exits 0', 'handler --json exits 0', 'handler --json parses to edits', 'handler every edit range replaces its old name', 'handler --json carries a Unit1.dfm edit',
    'handler --apply exits 0', 'dfm binding is OnClick = OkClick', 'no stale Button1Click in dfm', 'pas decl renamed', 'pas impl header renamed', 'dfm still CRLF, no lone LF',
    'N index exits 0', 'non-handler --apply exits 0', 'dfm byte-identical', 'pas Helper renamed',
    'B index exits 0', 'B --kind symbol --json exits 2', 'B --kind symbol --json names Unit2.dfm', 'B --kind symbol --json says binary',
    'B --kind symbol --apply exits 2', 'B --kind symbol --apply names Unit2.dfm', 'B --kind symbol --apply says binary',
    'B legacy --qname exits 2', 'B legacy --qname names Unit2.dfm', 'B legacy --qname says binary', 'B sources unchanged', 'B unrelated rename not refused',
    'S index exits 0', 'S --json exits 2', 'S --json says out of date', 'S --apply exits 2', 'S --apply says out of date', 'S sources unchanged',
    'R unshifted Compute --apply exits 0', 'R unshifted Compute fully renamed']);
  TDUnitX.RegisterTestFixture(TDLT3s4RenameRangesDfmTest);

end.
