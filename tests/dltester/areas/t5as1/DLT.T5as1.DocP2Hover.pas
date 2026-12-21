unit DLT.T5as1.DocP2Hover;

/// <summary>Hover and the doc block show the same facts (Complexity, Reads/Writes, Mutates), hover never leaks the ownership marker (run_doc_p2_hover.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p2_hover.ps1 (30 tests, one per Check). Category t5as1.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as1.Common;

type
  /// <summary>hover vs document consistency on the p2hover and mutates fixtures (run_doc_p2_hover.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocP2HoverTest = class
  strict private
    FWork: string;
    FWorkP3: string;
    FRec: TT5Rec;
  public
    /// <summary>Stages both fixtures and drives every hover once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('hover (pre-document) exits 0', 'c02')]
    [TestCase('hover (pre-document) shows a Complexity: line', 'c03')]
    [TestCase('hover Complexity line has the N (cyclomatic, outer body), M lines (full implementation) shape', 'c04')]
    [TestCase('hover Complexity N >= 10 (docs.complexity_min default)', 'c05')]
    [TestCase('hover Complexity M lines > 0', 'c06')]
    [TestCase('hover (pre-document) shows a Reads: ... Writes: ... line', 'c07')]
    [TestCase('document --apply exits 0', 'c08')]
    [TestCase('TBusy.Complex has a managed block (AUTO_BEGIN)', 'c09')]
    [TestCase('doc block has a Complexity: line', 'c10')]
    [TestCase('doc block Reads/Writes is exactly Reads: FCount   Writes: FCount', 'c11')]
    [TestCase('hover (post-document) exits 0', 'c12')]
    [TestCase('CONSISTENCY LOCK: Complexity line identical in doc block and hover md', 'c13')]
    [TestCase('CONSISTENCY LOCK: Reads/Writes line identical in doc block and hover md', 'c14')]
    [TestCase('Echo hover (plain) exits 0', 'c15')]
    [TestCase('Echo hover (md) exits 0', 'c16')]
    [TestCase('Echo hover (json) exits 0', 'c17')]
    [TestCase('T1: hover plain never leaks the AUTO_MARK ownership token', 'c18')]
    [TestCase('T1: hover md never leaks the AUTO_MARK ownership token', 'c19')]
    [TestCase('T1: hover json never leaks the AUTO_MARK ownership token', 'c20')]
    [TestCase('T1: hover plain shows the cleaned Returns line', 'c21')]
    [TestCase('T1: hover md shows the cleaned Returns line', 'c22')]
    [TestCase('T1: hover json summary is empty after stripping (was ONLY the marker)', 'c23')]
    [TestCase('T3: hover plain NOW shows the doc-derived param row (name + type)', 'c24')]
    [TestCase('T3: hover md shows the doc-derived param row (name + type, no marker)', 'c25')]
    [TestCase('reindex + re-hover: Complexity line unchanged', 'c26')]
    [TestCase('reindex + re-hover: Reads/Writes line unchanged', 'c27')]
    [TestCase('CONSISTENCY (ADP3): the doc block carries a Mutates: line', 'c28')]
    [TestCase('CONSISTENCY (ADP3): hover carries a Mutates: line', 'c29')]
    [TestCase('CONSISTENCY (ADP3): doc and hover show the SAME Mutates: text', 'c30')]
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

/// <summary>The line "label: ..." (trimmed at the end) found in a text; pFound is False when absent.</summary>
function FactLine(const pText, pLabel: string; out pFound: Boolean): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?m)' + TRegEx.Escape(pLabel) + ': [^\r\n]*');
  pFound:= M.Success;
  Result:= '';
  if M.Success then Result:= M.Value.TrimRight;
end;

/// <summary>Runs `hover --qname` and returns stdout + stderr (the runner's 2&gt;&amp;1).</summary>
function Hover(const pQName, pDb, pWork, pFormat: string; out pExit: Integer): string;
begin
  var R: TDLProcResult:=
    (if pFormat = '' then TFX.Document(['hover', '--qname', pQName, '--db', pDb], pWork)
     else TFX.Document(['hover', '--qname', pQName, '--db', pDb, '--format', pFormat], pWork));
  pExit:= R.ExitCode;
  Result:= R.StdOut + R.StdErr;
end;

procedure TDLT5as1DocP2HoverTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5hover', ['tests\autodoc\fixtures\docp2\p2hover.pas'], Src);
  var Target: string:= Src + '\p2hover.pas';
  var Db: string:= FWork + '\docp2hover.sqlite';
  var Ex: Integer;
  var F1, F2, F3, F4: Boolean;
  FRec.Note('c01', TD1.Idx(Src, Db, FWork) = 0);
  var Md1: string:= Hover('p2hover.TBusy.Complex', Db, FWork, 'md', Ex);
  FRec.Note('c02', Ex = 0);
  var Cx1: string:= FactLine(Md1, 'Complexity', F1);
  FRec.Note('c03', F1, Md1);
  var M: TMatch:= TRegEx.Match(Cx1, 'Complexity: (\d+) \(cyclomatic, outer body\), (\d+) lines \(full implementation\)');
  FRec.Note('c04', F1 and M.Success, Cx1);
  FRec.Note('c05', F1 and M.Success and (StrToInt(M.Groups[1].Value) >= 10), Cx1);  // dl:ok magic-literal@5ee0 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  FRec.Note('c06', F1 and M.Success and (StrToInt(M.Groups[2].Value) > 0), Cx1);
  var Rw1: string:= FactLine(Md1, 'Reads', F2);
  FRec.Note('c07', F2 and (Rw1 = 'Reads: FCount   Writes: FCount'), Rw1);
  FRec.Note('c08', TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork).ExitCode = 0);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Target));
  var Block: string:= TRegEx.Replace(TD1.BlockAbove(Lines, '^\s*function Complex\(A, B, C: Integer\): Integer;\s*$'), '</?para>', '');
  FRec.Note('c09', Block.Contains('<!-- drag-lint:auto BEGIN -->'), Block);
  var DocCx: string:= FactLine(Block, 'Complexity', F3);
  FRec.Note('c10', F3, Block);
  var DocRw: string:= FactLine(Block, 'Reads', F4);
  FRec.Note('c11', F4 and (DocRw = 'Reads: FCount   Writes: FCount'), DocRw);
  var Md2: string:= Hover('p2hover.TBusy.Complex', Db, FWork, 'md', Ex);
  FRec.Note('c12', Ex = 0);
  var Dummy: Boolean;
  var HovCx2: string:= FactLine(Md2, 'Complexity', Dummy);
  var HovRw2: string:= FactLine(Md2, 'Reads', Dummy);
  FRec.Note('c13', F3 and (DocCx = HovCx2), 'doc=[' + DocCx + '] hover=[' + HovCx2 + ']');
  FRec.Note('c14', F4 and (DocRw = HovRw2), 'doc=[' + DocRw + '] hover=[' + HovRw2 + ']');
  TD1.Idx(Src, Db, FWork);
  TD1.Spawn(['document', '--qname', 'p2hover.Echo', '--db', Db, '--apply'], FWork);
  TD1.Idx(Src, Db, FWork);
  var Plain: string:= Hover('p2hover.Echo', Db, FWork, '', Ex);
  FRec.Note('c15', Ex = 0);
  var Md: string:= Hover('p2hover.Echo', Db, FWork, 'md', Ex);
  FRec.Note('c16', Ex = 0);
  var Json: string:= Hover('p2hover.Echo', Db, FWork, 'json', Ex);
  FRec.Note('c17', Ex = 0);
  FRec.Note('c18', not TD1.M(Plain, 'drag-lint:auto'), Plain);
  FRec.Note('c19', not TD1.M(Md, 'drag-lint:auto'), Md);
  FRec.Note('c20', not TD1.M(Json, 'drag-lint:auto'), Json);
  FRec.Note('c21', TD1.M(Plain, 'Returns: (?:[^\n]*-- )?Observed: AValue\.'), Plain);
  FRec.Note('c22', TD1.M(Md, '\*\*Returns:\*\* (?:[^\n]*-- )?Observed: AValue\.'), Md);
  FRec.Note('c23', TD1.M(Json, '"summary":""'), Json);
  FRec.Note('c24', TD1.M(Plain, 'AValue -- const Integer'), Plain);
  FRec.Note('c25', TD1.M(Md, '(?m)^- `AValue` const Integer\s*$'), Md);
  TD1.Idx(Src, Db, FWork);
  var Md3: string:= Hover('p2hover.TBusy.Complex', Db, FWork, 'md', Ex);
  FRec.Note('c26', FactLine(Md3, 'Complexity', Dummy) = HovCx2);
  FRec.Note('c27', FactLine(Md3, 'Reads', Dummy) = HovRw2);
  { ADP3: Mutates: in the doc block and in hover agree }
  var SrcP3: string;
  FWorkP3:= TFX.Stage('t5hoverp3', ['tests\autodoc\fixtures\docp3\mutates.pas'], SrcP3);
  var P3Src: string:= SrcP3 + '\mutates.pas';
  var P3Db: string:= FWorkP3 + '\p3.sqlite';
  TD1.Idx(SrcP3, P3Db, FWorkP3);
  TD1.Spawn(['document', '--unit', P3Src, '--db', P3Db, '--apply'], FWorkP3);
  TD1.Idx(SrcP3, P3Db, FWorkP3);
  var DocMut: string:= '';
  for var L: string in TD1.Lines(TD1.Get(P3Src)) do
  begin
    var T: string:= TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s?', ''), '</?para>', '').Trim;
    var MM: TMatch:= TRegEx.Match(T, '^Mutates: (.*)$');
    if MM.Success then
    begin
      DocMut:= MM.Groups[1].Value.Trim;
      Break;
    end;
  end;
  var P3Hover: string:= Hover('mutates.FillBoth', P3Db, FWorkP3, 'md', Ex);
  var HovMut: string:= '';
  var HM: TMatch:= TRegEx.Match(P3Hover, '(?m)^\W*\*{0,2}Mutates:\*{0,2}\s*(.+?)\s*$');
  if HM.Success then HovMut:= HM.Groups[1].Value.Trim;
  FRec.Note('c28', DocMut <> '', 'doc=[' + DocMut + ']');
  FRec.Note('c29', HovMut <> '', P3Hover);
  FRec.Note('c30', (DocMut <> '') and (DocMut = HovMut), 'doc=[' + DocMut + '] hover=[' + HovMut + ']');
end;

procedure TDLT5as1DocP2HoverTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWorkP3);
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1DocP2HoverTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocP2HoverTest);

end.
