unit DLT.T4cs7.ExtGh24addr;

/// <summary>Twin of run_v168_EXT_GH24ADDR.ps1 (EXT168-GH24ADDR, GitHub #24): a routine whose ADDRESS is taken (method-pointer assignment, argument, member-access form, @Routine) gets a call edge of kind address (call_edges.edge_kind), and the calls-stage log counts address edges apart from calls. P = positive controls, X = the extraction contract.</summary>
/// <remarks>13 runner checks -> 13 tests, 1:1. Spawned engine: index of the copied fixture tests\fixtures\v168\gh24addr, then `sql --json`. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_EXT_GH24ADDR.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7ExtGh24addrTest = class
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
    procedure T4cs7ExtGh24addrCheck(const pId: string);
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
  ID_P1 = 'P1 Run -> Execute call edge (certain)';
  ID_P2 = 'P2 R.OnPage := HandlePage ref bound to Ev.TOwner.HandlePage (find-callers sees it)';
  ID_P3 = 'P3 V := GetValue stays a PLAIN call edge (edge_kind NULL or column absent)';
  ID_P4 = 'P4 field read FCount gets no call edge';
  ID_P5 = 'P5 indirect_edges already link Execute -> HandlePage (event, bound at line 45)';
  ID_X0 = 'X0 call_edges.edge_kind column exists';
  ID_X1 = 'X1 R.OnPage := HandlePage -> edge to Ev.TOwner.HandlePage, edge_kind address';
  ID_X2 = 'X2 R.Attach(HandlePage) -> edge to Ev.TOwner.HandlePage, edge_kind address';
  ID_X3 = 'X3 pR.OnTick := pO.Tick (member-access) -> edge to EvMa.TMaOwner.Tick, edge_kind address, identity kept';
  ID_X4 = 'X4 Result := @Helper -> edge to EvMa.Helper, edge_kind address, identity kept';
  ID_X5 = 'X5 log: main-stream address line + parenless address count = stored address edges (main >= 1, parenless >= 3)';

function RefAt(const pRows: TTwinRows; const pKind, pName: string; pLine: Integer): Integer;
begin
  Result:= S7One(pRows, ['kind', pKind, 'name', pName, 'line', IntToStr(pLine)]);
end;

function Show(const pRows: TTwinRows; pRow: Integer): string;
begin
  if pRow < 0 then
    Exit('<no such ref>');
  Result:= 'sym=''' + pRows.Cell(pRow, 'sym') + ''' edge=' + pRows.Cell(pRow, 'has_edge') + ' tgt=''' + pRows.Cell(pRow, 'tgt') + ''' conf=''' + pRows.Cell(pRow, 'conf') + ''' edge_kind=''' + pRows.Cell(pRow, 'ek') + '''';
end;

function IsAddr(const pRows: TTwinRows; pRow: Integer; const pTgt: string): Boolean;
begin
  Result:= (pRow >= 0) and (pRows.Cell(pRow, 'has_edge') = '1') and SameText(pRows.Cell(pRow, 'tgt'), pTgt) and (pRows.Cell(pRow, 'ek') = 'address');
end;
procedure TDLT4cs7ExtGh24addrTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7gh24addr');
  try
    var Log: string;
    FRec.Add(ID_IX, S7IndexFixture(Fx, 'tests\fixtures\v168\gh24addr', Log), Log);
    var Ddl: TTwinRows:= S7Sql(Fx, 'SELECT sql FROM sqlite_master WHERE type=''table'' AND name=''call_edges''');
    var HasKind: Boolean:= (Ddl.Count = 1) and TRegEx.IsMatch(Ddl.Cell(0, 'sql'), '\bedge_kind\b', [roIgnoreCase]);
    var KindCol: string:= (if HasKind then 'COALESCE(ce.edge_kind, '''')' else '''<no column>''');
    var Rows: TTwinRows:= S7Sql(Fx, 'SELECT r.kind AS kind, r.name_text AS name, r.start_line AS line, COALESCE(s.qualified_name, '''') AS sym, COALESCE(t.qualified_name, '''') AS tgt, CASE WHEN ce.ref_id IS NULL THEN 0 ELSE 1 END AS has_edge, COALESCE(ce.confidence, '''') AS conf, ' + KindCol + ' AS ek FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id LEFT JOIN symbols t ON t.id = ce.target_symbol_id');
    FRec.Add(ID_INS, Rows.Count >= 30, 'got ' + IntToStr(Rows.Count));  // dl:ok magic-literal@b58d -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Ex: Integer:= RefAt(Rows, 'call', 'Execute', 46);  // dl:ok large-magic-number@39c8 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P1, (Ex >= 0) and (Rows.Cell(Ex, 'has_edge') = '1') and SameText(Rows.Cell(Ex, 'tgt'), 'Ev.TRunner.Execute'), Show(Rows, Ex));
    var A1: Integer:= RefAt(Rows, 'read', 'HandlePage', 45);  // dl:ok large-magic-number@c50c -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P2, (A1 >= 0) and SameText(Rows.Cell(A1, 'sym'), 'Ev.TOwner.HandlePage'), Show(Rows, A1));
    var Gv: Integer:= RefAt(Rows, 'read', 'GetValue', 61);  // dl:ok large-magic-number@7c9d -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P3, (Gv >= 0) and (Rows.Cell(Gv, 'has_edge') = '1') and SameText(Rows.Cell(Gv, 'tgt'), 'Ev.TOwner.GetValue') and ((not HasKind) or (Rows.Cell(Gv, 'ek') = '')), Show(Rows, Gv));
    var Fc: Integer:= RefAt(Rows, 'read', 'FCount', 62);  // dl:ok large-magic-number@53f1 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P4, (Fc >= 0) and (Rows.Cell(Fc, 'has_edge') = '0'), Show(Rows, Fc));
    var IE: TTwinRows:= S7Sql(Fx, 'SELECT c.qualified_name AS caller, t.qualified_name AS tgt, ie.kind AS kind, ie.bind_line AS bl FROM indirect_edges ie JOIN symbols c ON c.id = ie.caller_symbol_id JOIN symbols t ON t.id = ie.target_symbol_id');
    FRec.Add(ID_P5, IE.CountWhere(['caller', 'Ev.TRunner.Execute', 'tgt', 'Ev.TOwner.HandlePage', 'kind', 'event', 'bl', '45']) = 1, 'indirect_edges rows=' + IntToStr(IE.Count));
    FRec.Add(ID_X0, HasKind, (if Ddl.Count > 0 then Ddl.Cell(0, 'sql') else '<no ddl>'));
    FRec.Add(ID_X1, IsAddr(Rows, A1, 'Ev.TOwner.HandlePage'), Show(Rows, A1));
    var A2: Integer:= RefAt(Rows, 'read', 'HandlePage', 54);  // dl:ok large-magic-number@ff4b -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_X2, IsAddr(Rows, A2, 'Ev.TOwner.HandlePage'), Show(Rows, A2));
    var A3: Integer:= RefAt(Rows, 'member-access', 'Tick', 26);  // dl:ok large-magic-number@a301 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_X3, IsAddr(Rows, A3, 'EvMa.TMaOwner.Tick') and SameText(Rows.Cell(A3, 'sym'), 'EvMa.TMaOwner.Tick'), Show(Rows, A3));
    var A4: Integer:= RefAt(Rows, 'read', 'Helper', 39);  // dl:ok large-magic-number@0154 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_X4, IsAddr(Rows, A4, 'EvMa.Helper') and SameText(Rows.Cell(A4, 'sym'), 'EvMa.Helper'), Show(Rows, A4));
    var MMain: TMatch:= TRegEx.Match(Log, 'calls\s+address: (\d+) edge\(s\)', [roIgnoreCase]);
    var MPar: TMatch:= TRegEx.Match(Log, 'parenless: \d+ of \d+ bare read\(s\) bound as call\(s\), (\d+) address edge\(s\)', [roIgnoreCase]);
    var NAddr: Integer:= -1;
    if HasKind then
      NAddr:= StrToIntDef(S7Sql(Fx, 'SELECT COUNT(*) AS n FROM call_edges WHERE edge_kind = ''address''').Cell(0, 'n'), -1);
    var NMain: Integer:= (if MMain.Success then StrToIntDef(MMain.Groups[1].Value, -1) else -1);
    var NPar: Integer:= (if MPar.Success then StrToIntDef(MPar.Groups[1].Value, -1) else -1);
    FRec.Add(ID_X5, MMain.Success and MPar.Success and (NMain >= 1) and (NPar >= 3) and (NMain + NPar = NAddr), 'main=''' + MMain.Value + ''' parenless=''' + MPar.Value + ''' stored=' + IntToStr(NAddr));  // dl:ok magic-literal@61d0 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7ExtGh24addrTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7ExtGh24addrTest.T4cs7ExtGh24addrCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7ExtGh24addrCheck', [ID_IX, ID_INS, ID_P1, ID_P2, ID_P3, ID_P4, ID_P5, ID_X0, ID_X1, ID_X2, ID_X3, ID_X4, ID_X5]);
  TDUnitX.RegisterTestFixture(TDLT4cs7ExtGh24addrTest);

end.
