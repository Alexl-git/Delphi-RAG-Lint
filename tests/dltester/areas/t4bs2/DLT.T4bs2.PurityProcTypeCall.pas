unit DLT.T4bs2.PurityProcTypeCall;

/// <summary>Twin of run_purity_proc_type_call.ps1 (DTEST4B slice 2, 1.68): purity: calling a procedural-typed value (TProc, TFunc, method pointer, parameter, bare variable or member read) is not effect-free, while direct calls of pure code, assigning and comparing a procedure variable stay effect-free.</summary>
/// <remarks>Spawned engine: index --project over a one-unit App.dpr, then sql over symbol_facts. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_purity_proc_type_call.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2PurityProcTypeCallTest = class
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
    procedure T1PurityProcTypeCallCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs2.Common;

procedure TDLT4bs2PurityProcTypeCallTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2purityproc');
  try
    TT4.PutFix(Fx, 'purity_uProcs.pas', 'uProcs.pas');
    Fx.Put('App.dpr', 'program App;'#10'uses'#10'  uProcs in ''uProcs.pas'';'#10'begin'#10'end.'#10);
    var Db: string:= Fx.P('App.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('App.dpr'), '--db', Db]);
    FRec.Add('V the fixture index was built', TFile.Exists(Db), Db);
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT s.name, f.effect_free, f.effect_summary, f.effect_witness FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id WHERE s.name IN (''CallTProc'',''CallTFunc'',''CallMethodPtr'',''CallParam'',''CallDirect'',''PureAdd'',''AssignOnly'',''BareProc'',''BareFunc'',''BareMethod'',''BareGlobal'',''BareMember'',''CompareOnly'')');
    FRec.Add('V all thirteen routines carry a purity verdict', Rows.Count = 13, IntToStr(Rows.Count));  // dl:ok magic-literal@1d2a -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    for var N: string in ['T1 CallTProc', 'T2 CallTFunc', 'T3 CallMethodPtr', 'T4 CallParam', 'T5 BareProc', 'T6 BareFunc', 'T7 BareMethod', 'T8 BareGlobal', 'T9 BareMember'] do
    begin
      var F: TT4Fact:= TT4.FactOf(Rows, N.Substring(N.IndexOf(' ') + 1));
      FRec.Add(N + ' is NOT effect-free', F.Found and (F.Free = '0'), Format('effect_free=%s summary=''%s'' %s', [F.Free, F.Sum, F.Why]));
    end;
    for var N: string in ['BareFunc', 'BareMember'] do
    begin
      var F: TT4Fact:= TT4.FactOf(Rows, N);
      FRec.Add('W ' + N + ' witness names the procedural read', C4Rx(F.Why, 'procedur'), F.Why);
    end;
    var D: TT4Fact:= TT4.FactOf(Rows, 'CallDirect');
    FRec.Add('C1 CONTROL a direct call of a writing routine is not effect-free', D.Found and (D.Free = '0'), D.Why);
    var A: TT4Fact:= TT4.FactOf(Rows, 'PureAdd');
    FRec.Add('C2 CONTROL pure arithmetic stays effect-free', A.Found and (A.Free = '1'), A.Why);
    var S: TT4Fact:= TT4.FactOf(Rows, 'AssignOnly');
    FRec.Add('C3 CONTROL assigning a routine to a proc var (no call) stays effect-free', S.Found and (S.Free = '1'), S.Why);
    var K: TT4Fact:= TT4.FactOf(Rows, 'CompareOnly');
    FRec.Add('C4 CONTROL Assigned(P) (no call) stays effect-free', K.Found and (K.Free = '1'), K.Why);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2PurityProcTypeCallTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2PurityProcTypeCallTest.T1PurityProcTypeCallCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1PurityProcTypeCallCheck', [
    'V the fixture index was built', 'V all thirteen routines carry a purity verdict', 'T1 CallTProc is NOT effect-free', 'T2 CallTFunc is NOT effect-free',
    'T3 CallMethodPtr is NOT effect-free', 'T4 CallParam is NOT effect-free', 'T5 BareProc is NOT effect-free', 'T6 BareFunc is NOT effect-free',
    'T7 BareMethod is NOT effect-free', 'T8 BareGlobal is NOT effect-free', 'T9 BareMember is NOT effect-free', 'W BareFunc witness names the procedural read',
    'W BareMember witness names the procedural read', 'C1 CONTROL a direct call of a writing routine is not effect-free', 'C2 CONTROL pure arithmetic stays effect-free',
    'C3 CONTROL assigning a routine to a proc var (no call) stays effect-free', 'C4 CONTROL Assigned(P) (no call) stays effect-free']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2PurityProcTypeCallTest);

end.
