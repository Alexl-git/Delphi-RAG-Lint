unit DLT.T5as3.Wrap;

/// <summary>Harvested doc text wraps at 100 columns while a hand-written summary is never reflowed (run_doc_p3_wrap.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_wrap.ps1 (7 tests, one per Check). Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as3.Common;

type
  /// <summary>document --unit --apply wrapping on a generated unit (run_doc_p3_wrap.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3WrapTest = class
  strict private
    FWork: string;
    FRec: TT53Rec;
  public
    /// <summary>Writes wrapme.pas and drives the engine once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('document --apply #1 exits 0', 'c02')]
    [TestCase('no breakable /// line exceeds 100 chars', 'c03')]
    [TestCase('every harvested word survives the wrap', 'c04')]
    [TestCase('the hand-written <summary> is still exactly ONE line', 'c05')]
    [TestCase('the hand-written <summary> still exceeds the wrap width (untouched)', 'c06')]
    [TestCase('idempotent: byte-identical after reindex + 2nd apply', 'c07')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

const
  WRAP_COLS = 100;
  AUTHOR_MARK = 'An author wrote this on one very long line';

/// <summary>Counts the /// lines longer than the wrap width that had a break opportunity (the runner's Get-WideLines).</summary>
function WideCount(const pLines: TArray<string>): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
  begin
    if not TRegEx.IsMatch(L, '^\s*///') then Continue;
    if TRegEx.IsMatch(L, AUTHOR_MARK) then Continue;
    if L.Length <= WRAP_COLS then Continue;
    var Content: string:= TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s?', ''), '</?para>', '').Trim;
    Content:= TRegEx.Replace(Content, '<!--\s*drag-lint:auto\s*-->', '');
    if TRegEx.IsMatch(Content.Trim, '\s') then Inc(Result);
  end;
end;

procedure TDLT5as3WrapTest.SetupFixture;
begin
  FRec:= TT53Rec.Create;
  var Banner: string:= '';
  for var I: Integer:= 1 to 40 do  // dl:ok large-magic-number@8eaf, magic-literal@8eaf -- REVIEWED 2026-12-07 DTEST5A: fixture literal mirrored 1:1 from the runner; fixture literal or runner threshold mirrored 1:1 from the runner
    Banner:= Banner + (if I = 1 then '' else ' ') + 'word' + I.ToString;
  var Src: string;
  FWork:= TD1.NewWork('t5wrap', Src);
  var Target: string:= Src + '\wrapme.pas';
  var Db: string:= FWork + '\wrap.sqlite';
  TD1.Put(Target,
    'unit wrapme;' + #10 + #10 +
    'interface' + #10 + #10 +
    'function Helper(const AInput: string): string;' + #10 + #10 +
    '// ' + Banner + #10 +
    'function LongHarvest(const AInput: string): string;' + #10 + #10 +
    '/// <summary>An author wrote this on one very long line on purpose and it must come back byte for byte because reflowing a human''s words is a destructive edit dressed up as formatting and this line is deliberately more than two hundred characters long.</summary>' + #10 +
    'function HandWritten(const AInput: string): string;' + #10 + #10 +
    'implementation' + #10 + #10 +
    'function Helper(const AInput: string): string;' + #10 +
    'begin' + #10 +
    '  Result := AInput;' + #10 +
    'end;' + #10 + #10 +
    'function LongHarvest(const AInput: string): string;' + #10 +
    'begin' + #10 +
    '  Result := Helper(AInput);' + #10 +
    'end;' + #10 + #10 +
    'function HandWritten(const AInput: string): string;' + #10 +
    'begin' + #10 +
    '  Result := Helper(AInput);' + #10 +
    'end;' + #10 + #10 +
    'end.' + #10);
  FRec.Note('c01', TFX.Index(Src, Db, FWork).ExitCode = 0);
  FRec.Note('c02', TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork).ExitCode = 0);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Target));
  var Wide: Integer:= WideCount(Lines);
  FRec.Note('c03', Wide = 0, 'offenders=' + Wide.ToString);
  var Flat: string:= '';
  for var L: string in Lines do
    if TRegEx.IsMatch(L, '^\s*///') then
      Flat:= Flat + (if Flat = '' then '' else ' ') + TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s?', ''), '</?para>', '');
  Flat:= TRegEx.Replace(TRegEx.Replace(Flat, '<!--[^>]*-->', ' '), '\s+', ' ');
  FRec.Note('c04', TRegEx.IsMatch(Flat, TRegEx.Escape(Banner), [roIgnoreCase]), Flat);
  var Author: TArray<string>:= nil;
  for var L: string in Lines do
    if TRegEx.IsMatch(L, AUTHOR_MARK, [roIgnoreCase]) then Author:= Author + [L];
  FRec.Note('c05', Length(Author) = 1);
  FRec.Note('c06', (Length(Author) = 1) and (Author[0].Length > WRAP_COLS));
  var Before: TBytes:= TFile.ReadAllBytes(Target);
  TFX.Index(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  FRec.Note('c07', TT53.BytesEqual(Before, Target));
end;

procedure TDLT5as3WrapTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as3WrapTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as3WrapTest);

end.
