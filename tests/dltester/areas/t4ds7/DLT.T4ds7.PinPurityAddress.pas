unit DLT.T4ds7.PinPurityAddress;

/// <summary>Twin of run_v167_PIN_purity_address.ps1: the purity stage reads an 'address' call edge as what it is (a routine's address taken, nothing runs), never as a call that pulls the target's effects into the taker, and the caller closure of a scoped purity run counts call edges only (incremental verdicts equal a fresh index).</summary>
/// <remarks>All 16 checks (1:1). Fixture tests\fixtures\v168\pinpurity plus ten generated filler units (so the incremental run is SCOPED); the sql rows are mapped onto column names. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_PIN_purity_address.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7PinPurityAddressTest = class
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
    procedure T1PinPurityAddressCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.RegularExpressions;

const
  CFacts = 'SELECT s.qualified_name AS q, f.effect_free AS ef, COALESCE(f.effect_witness, '''') AS w ' +
    'FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id WHERE s.qualified_name LIKE ''uPur%'' ORDER BY 1';

type
  /// <summary>One run: the fixture DB, the edge table and the effect verdicts.</summary>
  TPinRun = class
  strict private
    FRec: TC4Rec;
    FEdges: TTwinRows;
    function Fact(const pRows: TTwinRows; const pQ: string): Integer;
    function ShowF(const pRows: TTwinRows; const pQ: string): string;
    function EdgeKindAt(const pEncl, pKind, pName: string): string;
    function Verdicts(const pRows: TTwinRows): string;
  public
    /// <summary>Creates the run.</summary>
    /// <param name="pRec">The recorder.</param>
    constructor Create(pRec: TC4Rec);
    /// <summary>Runs the whole script.</summary>
    /// <param name="pFx">The scratch folder.</param>
    procedure Run(pFx: TC4Fx);
  end;

constructor TPinRun.Create(pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
end;

function TPinRun.Fact(const pRows: TTwinRows; const pQ: string): Integer;  // dl:ok method-could-be-static@95a7 -- REVIEWED 2026-12-06 DTEST4D: helper kept beside the run state like the runner function it mirrors
begin
  var M: TArray<Integer>:= pRows.Idx(['q', pQ]);
  Result:= (if Length(M) = 1 then M[0] else -1);
end;

function TPinRun.ShowF(const pRows: TTwinRows; const pQ: string): string;
begin
  var I: Integer:= Fact(pRows, pQ);
  Result:= (if I < 0 then '<no single symbol_facts row>' else Format('effect_free=%s witness=''%s''', [pRows.Cell(I, 'ef'), pRows.Cell(I, 'w')]));
end;

function TPinRun.EdgeKindAt(const pEncl, pKind, pName: string): string;
begin
  var M: TArray<Integer>:= FEdges.Idx(['encl', pEncl, 'kind', pKind, 'name', pName]);
  Result:= (if Length(M) = 1 then '[' + FEdges.Cell(M[0], 'ek') + ']' else Format('<%d rows>', [Length(M)]));
end;

function TPinRun.Verdicts(const pRows: TTwinRows): string;  // dl:ok method-could-be-static@ce77 -- REVIEWED 2026-12-06 DTEST4D: helper kept beside the run state like the runner function it mirrors
begin
  Result:= '';
  for var R: Integer:= 0 to pRows.Count - 1 do
    Result:= Result + (if Result = '' then '' else '; ') + pRows.Cell(R, 'q') + '=' + pRows.Cell(R, 'ef') + '|' + pRows.Cell(R, 'w');
end;

procedure TPinRun.Run(pFx: TC4Fx);
begin
  pFx.CopyFixture('tests\fixtures\v168\pinpurity', 'fx');
  var Work: string:= pFx.P('fx');
  for var I: Integer:= 1 to 10 do  // dl:ok magic-literal@0403 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
    pFx.Put(Format('fx\uFill%d.pas', [I]), Format('unit uFill%d;'#10#10'interface'#10#10'function Fill%d(A: Integer): Integer;'#10#10'implementation'#10#10'function Fill%d(A: Integer): Integer;'#10'begin'#10'  Result := A + %d;'#10'end;'#10#10'end.'#10, [I, I, I, I]));
  var Db: string:= pFx.P('fx.sqlite');
  var Ix: string:= TT3.Go(pFx, ['index', Work, '--db', Db]).Both;
  FRec.Add('index built', TFile.Exists(Db), Ix);
  FEdges:= TT3.Sql(pFx, Db, 'SELECT e.qualified_name AS encl, r.kind AS kind, r.name_text AS name, COALESCE(ce.edge_kind, '''') AS ek FROM call_edges ce JOIN refs r ON r.id = ce.ref_id JOIN symbols e ON e.id = r.enclosing_symbol_id');
  FRec.Add('P1 TakeProc  P := GlobalBump -> one address edge', EdgeKindAt('uPurAddr.TakeProc', 'read', 'GlobalBump') = '[address]', EdgeKindAt('uPurAddr.TakeProc', 'read', 'GlobalBump'));
  FRec.Add('P2 TakeAddr  @GlobalBump -> one address edge', EdgeKindAt('uPurAddr.TakeAddr', 'read', 'GlobalBump') = '[address]', EdgeKindAt('uPurAddr.TakeAddr', 'read', 'GlobalBump'));
  FRec.Add('P3 TakeMethod M := pB.Bump -> one address edge', EdgeKindAt('uPurAddr.TakeMethod', 'member-access', 'Bump') = '[address]', EdgeKindAt('uPurAddr.TakeMethod', 'member-access', 'Bump'));
  FRec.Add('P4 CallsIt   GlobalBump; -> one plain call edge', EdgeKindAt('uPurAddr.CallsIt', 'call', 'GlobalBump') = '[]', EdgeKindAt('uPurAddr.CallsIt', 'call', 'GlobalBump'));
  var F1: TTwinRows:= TT3.Sql(pFx, Db, CFacts);
  for var Q: string in ['uPurLib.GlobalBump', 'uPurLib.TBox.Bump'] do
    FRec.Add('P5 ' + Q + ' writes a global: not effect-free', (Fact(F1, Q) >= 0) and (F1.Cell(Fact(F1, Q), 'ef') = '0'), ShowF(F1, Q));
  FRec.Add('P6 CallsIt (a real call of GlobalBump) is not effect-free', (Fact(F1, 'uPurAddr.CallsIt') >= 0) and (F1.Cell(Fact(F1, 'uPurAddr.CallsIt'), 'ef') = '0'), ShowF(F1, 'uPurAddr.CallsIt'));
  var Tm: Integer:= Fact(F1, 'uPurAddr.TakeMethod');
  FRec.Add('X1 TakeMethod (M := pB.Bump, address taken) is effect-free, no witness', (Tm >= 0) and (F1.Cell(Tm, 'ef') = '1') and (F1.Cell(Tm, 'w') = ''), ShowF(F1, 'uPurAddr.TakeMethod'));
  for var Q: string in ['uPurAddr.TakeProc', 'uPurAddr.TakeAddr'] do
  begin
    var I: Integer:= Fact(F1, Q);
    FRec.Add('X2 ' + Q + ' (address taken) is effect-free, no witness', (I >= 0) and (F1.Cell(I, 'ef') = '1') and (F1.Cell(I, 'w') = ''), ShowF(F1, Q));
  end;
  // scoped: GlobalBump stops writing; incremental == fresh
  var U: string:= Work + '\uPurLib.pas';
  var T: string:= TFile.ReadAllText(U, TEncoding.ANSI);
  var T2: string:= TRegEx.Replace(T, '(procedure GlobalBump;\r\nbegin\r\n)  Inc\(GCount\);\r\n', '$1', [roSingleLine]);
  FRec.Add('S0 instrument: the edit removed GlobalBump''s write', T2 <> T);
  TFile.WriteAllText(U, T2, TEncoding.ASCII);
  var Ix2: string:= TT3.Go(pFx, ['index', Work, '--db', Db]).Both;
  FRec.Add('S1 the incremental run is SCOPED and re-derives purity in scope', Ix2.Contains('starting SCOPED pass') and TRegEx.IsMatch(Ix2, 'purity scope -- \d+ of \d+ routine\(s\) re-derived'), 'no scoped purity line');
  var Ms: TMatch:= TRegEx.Match(Ix2, 'purity scope -- (\d+) of (\d+) routine\(s\) re-derived');
  FRec.Add('S1b the scoped purity run re-derives exactly 3 routines (GlobalBump, TBox.Bump, CallsIt), no address taker', Ms.Success and (StrToInt(Ms.Groups[1].Value) = 3), Ms.Value);  // dl:ok magic-literal@a86b -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
  var Fresh: string:= pFx.P('fresh.sqlite');
  TT3.Go(pFx, ['index', Work, '--db', Fresh]);
  var Fs: TTwinRows:= TT3.Sql(pFx, Db, CFacts);
  var Ff: TTwinRows:= TT3.Sql(pFx, Fresh, CFacts);
  FRec.Add('S2 every uPurLib / uPurAddr verdict after the scoped run equals a fresh index', (Fs.Count >= 6) and (Verdicts(Fs) = Verdicts(Ff)), 'scoped: ' + Verdicts(Fs) + #10'fresh:  ' + Verdicts(Ff));  // dl:ok magic-literal@3bf9 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
  var Ci: Integer:= Fact(Fs, 'uPurAddr.CallsIt');
  FRec.Add('S3 CallsIt is effect-free once GlobalBump writes nothing (the caller closure followed the CALL edge)', (Ci >= 0) and (Fs.Cell(Ci, 'ef') = '1'), ShowF(Fs, 'uPurAddr.CallsIt'));
end;

procedure TDLT4ds7PinPurityAddressTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7pinpur');
  var Run: TPinRun:= TPinRun.Create(FRec);
  try
    Run.Run(Fx);
  finally
    Run.Free;
    Fx.Free;
  end;
end;


procedure TDLT4ds7PinPurityAddressTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7PinPurityAddressTest.T1PinPurityAddressCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PinPurityAddressCheck', [
    'index built',
    'P1 TakeProc  P := GlobalBump -> one address edge',
    'P2 TakeAddr  @GlobalBump -> one address edge',
    'P3 TakeMethod M := pB.Bump -> one address edge',
    'P4 CallsIt   GlobalBump; -> one plain call edge',
    'P6 CallsIt (a real call of GlobalBump) is not effect-free',
    'X1 TakeMethod (M := pB.Bump, address taken) is effect-free, no witness',
    'S0 instrument: the edit removed GlobalBump''s write',
    'S1 the incremental run is SCOPED and re-derives purity in scope',
    'S1b the scoped purity run re-derives exactly 3 routines (GlobalBump, TBox.Bump, CallsIt), no address taker',
    'S2 every uPurLib / uPurAddr verdict after the scoped run equals a fresh index',
    'S3 CallsIt is effect-free once GlobalBump writes nothing (the caller closure followed the CALL edge)',
    'P5 uPurLib.GlobalBump writes a global: not effect-free',
    'P5 uPurLib.TBox.Bump writes a global: not effect-free',
    'X2 uPurAddr.TakeProc (address taken) is effect-free, no witness',
    'X2 uPurAddr.TakeAddr (address taken) is effect-free, no witness']);
  TDUnitX.RegisterTestFixture(TDLT4ds7PinPurityAddressTest);

end.