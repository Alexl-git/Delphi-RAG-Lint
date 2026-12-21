unit DLT.T5as3.UnhandledTags;

/// <summary>Unmodeled doc tags (value, exception, deprecated, example, seealso, since) survive document --stubs --apply on the repair path and the result is a fixed point (run_doc_p3_unhandledtags.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_unhandledtags.ps1 (19 tests, one per Check). Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as3.Common;

type
  /// <summary>document --unit --stubs --apply on unhandledtags.pas (run_doc_p3_unhandledtags.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3UnhandledTagsTest = class
  strict private
    FWork: string;
    FRec: TT53Rec;
  public
    /// <summary>Stages unhandledtags.pas and drives the engine once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('document --unit --stubs --apply exits 0', 'c02')]
    [TestCase('1. apply reports edits=4 for the whole unit (TWO decls repaired x delete+insert)', 'c03')]
    [TestCase('2. HasException doc-comment span is byte-identical to before the apply', 'c04')]
    [TestCase('3. FIXTURE: exactly one <value> line before the apply', 'c05')]
    [TestCase('3. HasValueTag: the hand-written <value> line is BYTE-IDENTICAL after the repair', 'c06')]
    [TestCase('3. HasValueTag: exactly ONE <value> tag (preserved, not duplicated)', 'c07')]
    [TestCase('3. HasValueTag FIXED (T7): the decl now carries a harvested <summary>', 'c08')]
    [TestCase('4. HasSinceSeeAlsoExampleDeprecated decl + doc-comment found', 'c09')]
    [TestCase('4. <deprecated/> survives verbatim', 'c10')]
    [TestCase('4. <example> survives verbatim', 'c11')]
    [TestCase('4. <seealso> survives verbatim', 'c12')]
    [TestCase('4. <since> survives verbatim', 'c13')]
    [TestCase('4. fixed emission order: deprecated -> example -> seealso -> since', 'c14')]
    [TestCase('4. the now-empty, now-redundant <remarks></remarks> is correctly gone (omit-when-empty)', 'c15')]
    [TestCase('5. hand-written <exception> survives verbatim', 'c16')]
    [TestCase('5. hand-written <value> survives verbatim (unmodeled tag type)', 'c17')]
    [TestCase('5. the paired marked-empty <returns> is correctly GONE (T3 omit-when-empty)', 'c18')]
    [TestCase('6. idempotent: file byte-identical on a 2nd --stubs --apply cycle', 'c19')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

/// <summary>The /// block above the first line matching a declaration pattern with para tags removed; pFound is False when the declaration is absent.</summary>
function BlockOf(const pLines: TArray<string>; const pDecl: string; out pFound: Boolean): string;
begin
  Result:= '';
  pFound:= False;
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TD1.M(pLines[I], pDecl) then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then Exit;
  pFound:= True;
  var J: Integer:= Idx - 1;
  while (J >= 0) and TRegEx.IsMatch(pLines[J], '^\s*///') do
  begin
    Result:= pLines[J] + (if Result = '' then '' else #10 + Result);
    Dec(J);
  end;
  Result:= TRegEx.Replace(Result, '</?para>', '');
end;

/// <summary>The lines of a block that open a value tag.</summary>
function ValueLines(const pBlock: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pBlock.Split([#10]) do
    if TD1.M(L, '<value[ >]') then Result:= Result + [L];
end;

procedure TDLT5as3UnhandledTagsTest.SetupFixture;
begin
  FRec:= TT53Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5unhandled', ['tests\autodoc\fixtures\docp3\unhandledtags.pas'], Src);
  var Target: string:= Src + '\unhandledtags.pas';
  var Db: string:= FWork + '\docp3unhandledtags.sqlite';
  var F1, F2, F3, F4: Boolean;
  var Before: TArray<string>:= TD1.Lines(TD1.Get(Target));
  var ExcBefore: string:= BlockOf(Before, '^procedure HasException;', F1);
  var ValBefore: string:= BlockOf(Before, '^function HasValueTag: Integer;', F2);
  FRec.Note('c01', TD1.Idx(Src, Db, FWork) = 0);
  var R: TDLProcResult:= TD1.Spawn(['document', '--unit', Target, '--db', Db, '--stubs', '--apply', '--json'], FWork);
  FRec.Note('c02', R.ExitCode = 0);
  FRec.Note('c03', TD1.M(R.StdOut, '"edits":4[,}]'), R.StdOut);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Target));
  var F5: Boolean;
  var ExcAfter: string:= BlockOf(Lines, '^procedure HasException;', F3);
  FRec.Note('c04', F1 and F3 and (ExcAfter = ExcBefore), ExcBefore + ' <> ' + ExcAfter);
  var ValAfter: string:= BlockOf(Lines, '^function HasValueTag: Integer;', F4);
  var VB: TArray<string>:= ValueLines(ValBefore);
  var VA: TArray<string>:= ValueLines(ValAfter);
  FRec.Note('c05', Length(VB) = 1);
  FRec.Note('c06', (Length(VB) = 1) and (Length(VA) = 1) and (VA[0] = VB[0]), 'after=' + ValAfter);
  FRec.Note('c07', F4 and (TT53.Count(ValAfter, '<value[ >]') = 1), ValAfter);
  FRec.Note('c08', F4 and ValAfter.Contains('<summary><!-- drag-lint:auto sum -->'), ValAfter);
  var Since: string:= BlockOf(Lines, '^procedure HasSinceSeeAlsoExampleDeprecated;', F5);
  FRec.Note('c09', F5 and (Since <> ''), Since);
  FRec.Note('c10', TD1.M(Since, TRegEx.Escape('<deprecated/>')), Since);
  FRec.Note('c11', TD1.M(Since, TRegEx.Escape('<example>Example text.</example>')), Since);
  FRec.Note('c12', TD1.M(Since, TRegEx.Escape('<seealso cref="Other.Thing"/>')), Since);
  FRec.Note('c13', TD1.M(Since, TRegEx.Escape('<since>2020-01-01</since>')), Since);
  FRec.Note('c14', TD1.M(Since, '(?s)<deprecated/>.*?<example>.*?<seealso.*?<since>'), Since);
  FRec.Note('c15', not TD1.M(Since, '<remarks>'), Since);
  var Text: string:= TD1.Get(Target);
  FRec.Note('c16', Text.Contains('/// <exception cref="EFoo">Boom.</exception>'));
  FRec.Note('c17', Text.Contains('/// <value>Hand-written; must survive.</value>'));
  FRec.Note('c18', not Text.Contains('/// <returns><!-- drag-lint:auto --></returns>'));
  var After1: TBytes:= TFile.ReadAllBytes(Target);
  TD1.Idx(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--stubs', '--apply', '--json'], FWork);
  FRec.Note('c19', TT53.BytesEqual(After1, Target));
end;

procedure TDLT5as3UnhandledTagsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as3UnhandledTagsTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as3UnhandledTagsTest);

end.
