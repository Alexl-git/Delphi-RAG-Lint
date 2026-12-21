unit DLT.T5as1.AdjacentDecls;

/// <summary>document --unit --apply on back-to-back declarations: no cross-attribution, no eaten declaration, idempotent (run_doc_adjacent_decls.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_adjacent_decls.ps1 (14 tests, one per Check). Category t5as1.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as1.Common;

type
  /// <summary>FindDocRegionAbove intervening-declaration lock (run_doc_adjacent_decls.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1AdjacentDeclsTest = class
  strict private
    FWork: string;
    FRec: TT5Rec;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('document --apply #1 exits 0', 'c02')]
    [TestCase('ProcA interface decl still present (not eaten by the collision)', 'c03')]
    [TestCase('ProcB interface decl still present', 'c04')]
    [TestCase('ProcC interface decl still present', 'c05')]
    [TestCase('A: doc block present directly above ProcA', 'c06')]
    [TestCase('A: doc carries "Doc for A." summary', 'c07')]
    [TestCase('B: doc block (if any) does NOT carry "Doc for A." (no cross-contamination)', 'c08')]
    [TestCase('C: doc block present directly above ProcC (legit 1-blank-line gap)', 'c09')]
    [TestCase('C: doc carries "Doc for C." summary', 'c10')]
    [TestCase('exactly ONE occurrence of "Doc for A." in the whole file (no duplication)', 'c11')]
    [TestCase('exactly ONE occurrence of "Doc for C." in the whole file', 'c12')]
    [TestCase('procedure ProcA; appears exactly twice (interface + impl, not eaten)', 'c13')]
    [TestCase('idempotent: file byte-identical after reindex + 2nd apply', 'c14')]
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

/// <summary>Index of the implementation line (Count when absent).</summary>
function ImplIndex(const pLines: TArray<string>): Integer;
begin
  for Result:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[Result], '^\s*implementation\s*$') then Exit;
  Result:= Length(pLines);
end;

/// <summary>First line index before pImpl matching a declaration pattern, or -1.</summary>
function DeclIndex(const pLines: TArray<string>; pImpl: Integer; const pPattern: string): Integer;
begin
  for Result:= 0 to pImpl - 1 do
    if TD1.M(pLines[Result], pPattern) then Exit;
  Result:= -1;
end;

/// <summary>The /// run above a declaration, tolerating at most one blank line directly above it (the product's AllowGap=1); found is False when there is no run.</summary>
function BlockAbove(const pLines: TArray<string>; pDecl: Integer; out pFound: Boolean): string;
begin
  Result:= '';
  pFound:= False;
  if pDecl < 0 then Exit;
  var J: Integer:= pDecl - 1;  // dl:ok index-possibly-out-of-range@9202 -- REVIEWED 2026-12-07 DTEST5A: pDecl is a line index from the caller own scan of the same array
  if (J >= 0) and (pLines[J].Trim = '') then Dec(J);
  while (J >= 0) and pLines[J].TrimLeft.StartsWith('///') do
  begin
    Result:= pLines[J] + (if Result = '' then '' else #10 + Result);
    pFound:= True;
    Dec(J);
  end;
  Result:= TRegEx.Replace(Result, '</?para>', '');
end;

procedure TDLT5as1AdjacentDeclsTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5adj', ['tests\autodoc\fixtures\docbug\adjacent_decls.pas'], Src);
  var Target: string:= Src + '\adjacent_decls.pas';
  var Db: string:= FWork + '\docadjacent.sqlite';
  FRec.Note('c01', TD1.Idx(Src, Db, FWork) = 0);
  FRec.Note('c02', TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork).ExitCode = 0);
  var Text: string:= TD1.Get(Target);
  var Lines: TArray<string>:= TD1.Lines(Text);
  var Impl: Integer:= ImplIndex(Lines);
  var A: Integer:= DeclIndex(Lines, Impl, '^\s*procedure ProcA;\s*$');
  var B: Integer:= DeclIndex(Lines, Impl, '^\s*procedure ProcB;\s*$');
  var C: Integer:= DeclIndex(Lines, Impl, '^\s*procedure ProcC;\s*$');
  FRec.Note('c03', A >= 0);
  FRec.Note('c04', B >= 0);
  FRec.Note('c05', C >= 0);
  var FoundA, FoundB, FoundC: Boolean;
  var BlockA: string:= BlockAbove(Lines, A, FoundA);
  var BlockB: string:= BlockAbove(Lines, B, FoundB);
  var BlockC: string:= BlockAbove(Lines, C, FoundC);
  FRec.Note('c06', FoundA);
  FRec.Note('c07', FoundA and BlockA.Contains('Doc for A.'), BlockA);
  FRec.Note('c08', (not FoundB) or (not BlockB.Contains('Doc for A.')), BlockB);
  FRec.Note('c09', FoundC);
  FRec.Note('c10', FoundC and BlockC.Contains('Doc for C.'), BlockC);
  FRec.Note('c11', TT5.Count(Text, TRegEx.Escape('Doc for A.')) = 1, 'count=' + IntToStr(TT5.Count(Text, TRegEx.Escape('Doc for A.'))));
  FRec.Note('c12', TT5.Count(Text, TRegEx.Escape('Doc for C.')) = 1, 'count=' + IntToStr(TT5.Count(Text, TRegEx.Escape('Doc for C.'))));
  FRec.Note('c13', TT5.Count(Text, '(?m)^\s*procedure ProcA;\s*$') = 2, 'count=' + IntToStr(TT5.Count(Text, '(?m)^\s*procedure ProcA;\s*$')));
  var Before: TBytes:= TFile.ReadAllBytes(Target);
  TD1.Idx(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  FRec.Note('c14', TT5.BytesEqual(Before, Target), 'bytes differ after reindex + 2nd apply');
end;

procedure TDLT5as1AdjacentDeclsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1AdjacentDeclsTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1AdjacentDeclsTest);

end.
