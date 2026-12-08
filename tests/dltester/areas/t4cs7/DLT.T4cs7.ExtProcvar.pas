unit DLT.T4cs7.ExtProcvar;

/// <summary>Twin of run_v168_EXT_PROCVAR.ps1 (EXT168-PROCVAR): a call through a procedural-type variable (record field, local, parameter, global, method-pointer field, Self-qualified field, property) is a call ref bound to that variable. P = positive controls, X = the extraction contract.</summary>
/// <remarks>14 runner checks -> 14 tests, 1:1. Spawned engine: index of the copied fixture tests\fixtures\v168\procvar, then `sql --json`. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_EXT_PROCVAR.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7ExtProcvarTest = class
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
    procedure T4cs7ExtProcvarCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T4cs7.Common;

const
  ID_IX = 'index built';
  ID_INS = 'instrument: refs read back (>= 30 rows)';
  ID_P1 = 'P1 plain call Twice(4) bound + edge to PvUnit.Twice';
  ID_P2 = 'P2 member-access pT[0].GetVal bound to PvUnit.TRec.GetVal';
  ID_P3 = 'P3 Assigned(FOnPing) read stays a read with no call edge';
  ID_P4 = 'P4 call_edges stay routine-targeted (no edge to a variable / field / param)';
  ID_P5 = 'P5 indirect_edges already link vF(1) (line 47) -> PvUnit.Twice (method-pointer)';
  ID_X1 = 'X1 record field pT[0].GetVal(1): call ref bound to PvUnit.TRec.GetVal';
  ID_X2 = 'X2 local vF(1): call ref bound to PvUnit.UseLocal.vF';
  ID_X3 = 'X3 parameter pF(2): call ref bound to PvUnit.UseParam.pF';
  ID_X4 = 'X4 global GVal(3): call ref bound to PvUnit.GVal';
  ID_X5 = 'X5 method-pointer field FOnPing(Self): call ref bound to PvUnit.THolder.FOnPing';
  ID_X6 = 'X6 Self.FOnPm(Self): call ref bound to PvMore.TPmHolder.FOnPm';
  ID_X7 = 'X7 property OnPm(Self): call ref bound to PvMore.TPmHolder.OnPm';

function RefAt(const pRows: TTwinRows; const pKind, pName: string; pLine: Integer): Integer;
begin
  Result:= S7One(pRows, ['kind', pKind, 'name', pName, 'line', IntToStr(pLine)]);
end;

function Show(const pRows: TTwinRows; pRow: Integer): string;
begin
  if pRow < 0 then
    Exit('<no such ref>');
  Result:= 'sym=''' + pRows.Cell(pRow, 'sym') + ''' edge=' + pRows.Cell(pRow, 'has_edge') + ' tgt=''' + pRows.Cell(pRow, 'tgt') + '''';
end;

procedure WantCall(pRec: TC4Rec; const pId: string; const pRows: TTwinRows; const pName: string; pLine: Integer; const pWant: string);
begin
  var R: Integer:= RefAt(pRows, 'call', pName, pLine);
  pRec.Add(pId, (R >= 0) and SameText(pRows.Cell(R, 'sym'), pWant), Show(pRows, R));
end;
procedure TDLT4cs7ExtProcvarTest.SetupFixture;  // dl:ok duplicate-code@980a -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7procvar');
  try
    var Log: string;
    FRec.Add(ID_IX, S7IndexFixture(Fx, 'tests\fixtures\v168\procvar', Log), Log);
    var Rows: TTwinRows:= S7Sql(Fx, 'SELECT r.id AS id, r.kind AS kind, r.name_text AS name, r.start_line AS line, COALESCE(s.qualified_name, '''') AS sym, COALESCE(t.qualified_name, '''') AS tgt, COALESCE(t.kind, '''') AS tkind, CASE WHEN ce.ref_id IS NULL THEN 0 ELSE 1 END AS has_edge FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id LEFT JOIN symbols t ON t.id = ce.target_symbol_id');
    FRec.Add(ID_INS, Rows.Count >= 30, 'got ' + IntToStr(Rows.Count));  // dl:ok magic-literal@b58d -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var D: Integer:= RefAt(Rows, 'call', 'Twice', 62);  // dl:ok large-magic-number@e891 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P1, (D >= 0) and (Rows.Cell(D, 'sym') = 'PvUnit.Twice') and (Rows.Cell(D, 'has_edge') = '1') and (Rows.Cell(D, 'tgt') = 'PvUnit.Twice'), Show(Rows, D));
    var M: Integer:= RefAt(Rows, 'member-access', 'GetVal', 39);  // dl:ok large-magic-number@c215 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P2, (M >= 0) and SameText(Rows.Cell(M, 'sym'), 'PvUnit.TRec.GetVal'), Show(Rows, M));
    var Rd: Integer:= RefAt(Rows, 'read', 'FOnPing', 67);  // dl:ok large-magic-number@4bb6 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P3, (Rd >= 0) and (Rows.Cell(Rd, 'has_edge') = '0'), Show(Rows, Rd));
    var Bad: string:= '';
    for var I: Integer:= 0 to Rows.Count - 1 do
      if (Rows.Cell(I, 'has_edge') = '1') and not MatchText(Rows.Cell(I, 'tkind'), ['function', 'procedure', 'method', 'constructor', 'destructor']) then
        Bad:= Bad + (if Bad = '' then '' else ', ') + Rows.Cell(I, 'name') + '@' + Rows.Cell(I, 'line') + '->' + Rows.Cell(I, 'tgt') + '[' + Rows.Cell(I, 'tkind') + ']';
    FRec.Add(ID_P4, Bad = '', Bad);
    var IE: TTwinRows:= S7Sql(Fx, 'SELECT r.name_text AS via, r.start_line AS line, t.qualified_name AS tgt, ie.kind AS kind FROM indirect_edges ie JOIN refs r ON r.id = ie.ref_id JOIN symbols t ON t.id = ie.target_symbol_id');
    FRec.Add(ID_P5, IE.CountWhere(['via', 'vF', 'line', '47', 'tgt', 'PvUnit.Twice', 'kind', 'method-pointer']) = 1, 'indirect_edges rows=' + IntToStr(IE.Count));
    WantCall(FRec, ID_X1, Rows, 'GetVal', 39, 'PvUnit.TRec.GetVal');  // dl:ok large-magic-number@f132 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    WantCall(FRec, ID_X2, Rows, 'vF', 47, 'PvUnit.UseLocal.vF');  // dl:ok large-magic-number@e886 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    WantCall(FRec, ID_X3, Rows, 'pF', 52, 'PvUnit.UseParam.pF');  // dl:ok large-magic-number@15e8 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    WantCall(FRec, ID_X4, Rows, 'GVal', 57, 'PvUnit.GVal');  // dl:ok large-magic-number@e89e -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    WantCall(FRec, ID_X5, Rows, 'FOnPing', 68, 'PvUnit.THolder.FOnPing');  // dl:ok large-magic-number@25a0 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    WantCall(FRec, ID_X6, Rows, 'FOnPm', 20, 'PvMore.TPmHolder.FOnPm');
    WantCall(FRec, ID_X7, Rows, 'OnPm', 25, 'PvMore.TPmHolder.OnPm');  // dl:ok large-magic-number@838f -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7ExtProcvarTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7ExtProcvarTest.T4cs7ExtProcvarCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7ExtProcvarCheck', [ID_IX, ID_INS, ID_P1, ID_P2, ID_P3, ID_P4, ID_P5, ID_X1, ID_X2, ID_X3, ID_X4, ID_X5, ID_X6, ID_X7]);
  TDUnitX.RegisterTestFixture(TDLT4cs7ExtProcvarTest);

end.
