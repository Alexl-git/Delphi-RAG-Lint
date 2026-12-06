unit DLT.T4bs2.PurityUnitQualifiedWrite;

/// <summary>Twin of run_purity_unit_qualified_write.ps1 (DTEST4B slice 2, 1.68): purity: a unit-qualified write (uVars.GFlag := True) scores a global write like the bare spelling and names the unit-level variable in its witness, a unit-qualified read is no effect, and a member write on a local object is not global.</summary>
/// <remarks>Spawned engine: index --project over a two-unit App.dpr, then sql over symbol_facts. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_purity_unit_qualified_write.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2PurityUnitQualifiedWriteTest = class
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
    procedure T1PurityUnitQualifiedWriteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs2.Common;

procedure TDLT4bs2PurityUnitQualifiedWriteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2purityunitq');
  try
    TT4.PutFix(Fx, 'purity_uVars.pas', 'uVars.pas');
    TT4.PutFix(Fx, 'purity_uUse.pas', 'uUse.pas');
    Fx.Put('App.dpr', 'program App;'#10'uses'#10'  uVars in ''uVars.pas'','#10'  uUse in ''uUse.pas'';'#10'begin'#10'end.'#10);
    var Db: string:= Fx.P('App.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('App.dpr'), '--db', Db]);
    FRec.Add('V the fixture index was built', TFile.Exists(Db), Db);
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT s.name, f.effect_free, f.effect_summary, f.effect_witness FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id WHERE s.name IN (''SetQualified'',''SetBare'',''ReadQualified'',''SetField'')');
    FRec.Add('V all four routines carry a purity verdict', Rows.Count = 4, IntToStr(Rows.Count));  // dl:ok magic-literal@f224 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    var Q: TT4Fact:= TT4.FactOf(Rows, 'SetQualified');
    FRec.Add('T1 uVars.GFlag := True scores a GLOBAL write', Q.Found and (Q.Free = '0') and (Q.Sum = 'g'), Format('summary=''%s'' %s', [Q.Sum, Q.Why]));
    FRec.Add('T1b and names the unit-level write in its witness', C4Rx(Q.Why, 'uVars\.GFlag'), Q.Why);
    var B: TT4Fact:= TT4.FactOf(Rows, 'SetBare');
    FRec.Add('C1 CONTROL the bare spelling scores the same ''g''', B.Found and (B.Free = '0') and (B.Sum = 'g'), Format('summary=''%s'' %s', [B.Sum, B.Why]));
    var R: TT4Fact:= TT4.FactOf(Rows, 'ReadQualified');
    FRec.Add('C2 CONTROL a unit-qualified READ is no effect', R.Found and (R.Free = '1'), R.Why);
    var F: TT4Fact:= TT4.FactOf(Rows, 'SetField');
    FRec.Add('C3 CONTROL a member write on a LOCAL object is not scored global', F.Found and not F.Sum.Contains('g'), Format('summary=''%s'' %s', [F.Sum, F.Why]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2PurityUnitQualifiedWriteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2PurityUnitQualifiedWriteTest.T1PurityUnitQualifiedWriteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1PurityUnitQualifiedWriteCheck', [
    'V the fixture index was built', 'V all four routines carry a purity verdict', 'T1 uVars.GFlag := True scores a GLOBAL write',
    'T1b and names the unit-level write in its witness', 'C1 CONTROL the bare spelling scores the same ''g''', 'C2 CONTROL a unit-qualified READ is no effect',
    'C3 CONTROL a member write on a LOCAL object is not scored global']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2PurityUnitQualifiedWriteTest);

end.
