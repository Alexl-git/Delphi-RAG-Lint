unit DLT.T5as3.StaleAnchor;

/// <summary>Two document --qname applies with no reindex between them do not nest remarks and attribute facts to the right member (run_doc_p3_stale_anchor.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_stale_anchor.ps1 (13 tests, one per Check). Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as3.Common;

type
  /// <summary>Stale-anchor pair of --qname applies against a one-pass --unit control (run_doc_p3_stale_anchor.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3StaleAnchorTest = class
  strict private
    FWorkCtl: string;
    FWork: string;
    FRec: TT53Rec;
  public
    /// <summary>Stages staleanchor.pas twice and drives the engine once per case; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('CONTROL: one --unit pass documents BOTH members', 'c01')]
    [TestCase('CONTROL: ... and neither block is nested', 'c02')]
    [TestCase('the first apply succeeded (de-vacuator: the pair must actually run)', 'c03')]
    [TestCase('NESTING: Create doc block does not contain a nested <remarks>', 'c04')]
    [TestCase('NESTING: the file holds as many </remarks> as <remarks> in each block', 'c05')]
    [TestCase('RECOVERY: Ping ends up documented above its OWN declaration', 'c06')]
    [TestCase('RECOVERY: the second command reported success', 'c07')]
    [TestCase('ATTRIBUTION: Create block carries Create facts, not Ping facts', 'c08')]
    [TestCase('ATTRIBUTION: Ping block carries Ping facts, not Create facts', 'c09')]
    [TestCase('the --qname pair mined the same facts as the single --unit pass (Create)', 'c10')]
    [TestCase('the --qname pair mined the same facts as the single --unit pass (Ping)', 'c11')]
    [TestCase('ENCODING: the applied file is strict 7-bit ASCII', 'c12')]
    [TestCase('ENCODING: the applied file has no bare LF (CRLF throughout)', 'c13')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

/// <summary>The trimmed doc-comment block above a declaration with the para tags removed, lines joined by LF (the runner's Get-DocBlockAbove).</summary>
function DocBlockAbove(const pLines: TArray<string>; const pDeclRx: string): string;
begin
  Result:= '';
  var D: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TD1.M(pLines[I], pDeclRx) then
    begin
      D:= I;
      Break;
    end;
  if D < 0 then Exit;
  for var I: Integer:= D - 1 downto 0 do
  begin
    if not TRegEx.IsMatch(pLines[I], '^\s*///') then Break;
    Result:= pLines[I].Trim + (if Result = '' then '' else #10 + Result);
  end;
  Result:= TRegEx.Replace(Result, '</?para>', '');
end;

/// <summary>Whether a block holds a remarks tag opened inside another.</summary>
function NestedRemarks(const pBlock: string): Boolean;
begin
  Result:= False;
  var Depth: Integer:= 0;
  for var L: string in pBlock.Split([#10]) do
  begin
    if TD1.M(L, '</remarks>') then Dec(Depth)
    else if TD1.M(L, '<remarks>') then
    begin
      if Depth > 0 then Exit(True);
      Inc(Depth);
    end;
  end;
end;

/// <summary>The fact lines of a block joined with " ; ".</summary>
function FactLines(const pBlock: string): string;
begin
  Result:= '';
  for var L: string in pBlock.Split([#10]) do
    if TD1.M(L, 'Called from:|Calls:|Pure|Effect-free') then
      Result:= Result + (if Result = '' then '' else ' ; ') +
        TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s?', ''), '</?para>', '').Trim;
end;

procedure TDLT5as3StaleAnchorTest.SetupFixture;
begin
  FRec:= TT53Rec.Create;
  const Fx: string = 'tests\autodoc\fixtures\docp3\staleanchor.pas';
  var SrcC, Src: string;
  FWorkCtl:= TFX.Stage('t5staleanchorc', [Fx], SrcC);
  var PasC: string:= SrcC + '\staleanchor.pas';
  var DbC: string:= FWorkCtl + '\h.sqlite';
  TFX.Index(SrcC, DbC, FWorkCtl);
  TD1.Spawn(['document', '--unit', PasC, '--db', DbC, '--apply', '--no-backup'], FWorkCtl);
  var CtlLines: TArray<string>:= TD1.Lines(TD1.Get(PasC));
  var CtlCreate: string:= DocBlockAbove(CtlLines, '^\s*constructor Create\(');
  var CtlPing: string:= DocBlockAbove(CtlLines, '^\s*procedure Ping\(');
  FRec.Note('c01', TD1.M(CtlCreate, '///') and TD1.M(CtlPing, '///'), CtlCreate + ' | ' + CtlPing);
  FRec.Note('c02', (not NestedRemarks(CtlCreate)) and (not NestedRemarks(CtlPing)));
  FWork:= TFX.Stage('t5staleanchor', [Fx], Src);
  var Pas: string:= Src + '\staleanchor.pas';
  var Db: string:= FWork + '\h.sqlite';
  TFX.Index(Src, Db, FWork);
  var R1: TDLProcResult:= TD1.Spawn(['document', '--qname', 'staleanchor.TZeiss.Create', '--db', Db, '--apply', '--no-backup'], FWork);
  var R2: TDLProcResult:= TD1.Spawn(['document', '--qname', 'staleanchor.TZeiss.Ping', '--db', Db, '--apply', '--no-backup'], FWork);
  FRec.Note('c03', R1.ExitCode = 0, R1.StdOut + R1.StdErr);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Pas));
  var BlkCreate: string:= DocBlockAbove(Lines, '^\s*constructor Create\(');
  var BlkPing: string:= DocBlockAbove(Lines, '^\s*procedure Ping\(');
  FRec.Note('c04', not NestedRemarks(BlkCreate), BlkCreate);
  FRec.Note('c05', (TT53.Count(BlkCreate, '<remarks>') = TT53.Count(BlkCreate, '</remarks>')) and
    (TT53.Count(BlkPing, '<remarks>') = TT53.Count(BlkPing, '</remarks>')), BlkCreate + ' | ' + BlkPing);
  FRec.Note('c06', TD1.M(BlkPing, '///'), R2.StdOut + R2.StdErr);
  FRec.Note('c07', R2.ExitCode = 0, R2.StdOut + R2.StdErr);
  FRec.Note('c08', TD1.M(BlkCreate, 'Called from:') and not TD1.M(BlkCreate, 'Calls:'), BlkCreate);
  FRec.Note('c09', TD1.M(BlkPing, 'Calls:') and not TD1.M(BlkPing, 'Called from:'), BlkPing);
  FRec.Note('c10', FactLines(BlkCreate) = FactLines(CtlCreate), FactLines(BlkCreate) + ' <> ' + FactLines(CtlCreate));
  FRec.Note('c11', FactLines(BlkPing) = FactLines(CtlPing), FactLines(BlkPing) + ' <> ' + FactLines(CtlPing));
  FRec.Note('c12', TT53.IsAscii(Pas));
  FRec.Note('c13', TT53.IsCrlf(Pas));
end;

procedure TDLT5as3StaleAnchorTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  TDLWorkDir.Drop(FWorkCtl);
  FRec.Free;
end;

procedure TDLT5as3StaleAnchorTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as3StaleAnchorTest);

end.
