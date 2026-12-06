unit DLT.T4bs2.PurityByvalueParam;

/// <summary>Twin of run_purity_byvalue_param.ps1 (DTEST4B slice 2, 1.68): purity: a write to a by-value parameter is no effect (effect_free 1, empty summary) while var / out parameters, aliases and calls of a var-writing routine stay reported (p0 / p1 / p2).</summary>
/// <remarks>Spawned engine: index --project over a one-unit App.dpr, then sql over symbol_facts. The check ids drop the data part of the runner names (free= / summary=) into the detail so an id is stable. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_purity_byvalue_param.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2PurityByvalueParamTest = class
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
    procedure T1PurityByvalueParamCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs2.Common;

const
  Ctl: array[0..5, 0..2] of string = (('C1', 'IncVar', 'p0'), ('C2', 'IncOut', 'p0'), ('C3', 'IncSecondVar', 'p1'), ('C4', 'MultiVar', 'p2'), ('C5', 'IncAlias', 'p0'), ('C6', 'CallsIncVarV', 'p0'));

procedure TDLT4bs2PurityByvalueParamTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2purityby');
  try
    TT4.PutFix(Fx, 'purity_uP.pas', 'uP.pas');
    Fx.Put('App.dpr', 'program App;'#10'uses'#10'  uP in ''uP.pas'';'#10'begin'#10'end.'#10);
    var Db: string:= Fx.P('App.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('App.dpr'), '--db', Db]);
    FRec.Add('V the fixture index was built', TFile.Exists(Db), Db);
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT s.name, f.effect_free, f.effect_summary, f.effect_witness FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id WHERE s.kind IN (''procedure'',''method'') AND f.effect_free IS NOT NULL');
    FRec.Add('V the routines carry a verdict (12)', Rows.Count = 12, IntToStr(Rows.Count));  // dl:ok magic-literal@f283 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    for var N: string in ['T1 IncValue', 'T2 IncSecond', 'T3 MultiName', 'T4 IncDefault', 'T5 CallsIncVar', 'T6 M'] do
    begin
      var F: TT4Fact:= TT4.FactOf(Rows, N.Substring(N.IndexOf(' ') + 1));
      FRec.Add(N + ': a by-value write is no effect', F.Found and (F.Free = '1') and (F.Sum = ''), Format('free=%s summary=''%s'' %s', [F.Free, F.Sum, F.Why]));
    end;
    for var K: Integer:= 0 to 5 do  // dl:ok magic-literal@7147 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    begin
      var F: TT4Fact:= TT4.FactOf(Rows, Ctl[K, 1]);
      FRec.Add(Ctl[K, 0] + ' CONTROL ' + Ctl[K, 1] + ': stays reported as ' + Ctl[K, 2], F.Found and (F.Free = '0') and (F.Sum = Ctl[K, 2]), Format('free=%s summary=''%s'' %s', [F.Free, F.Sum, F.Why]));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2PurityByvalueParamTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2PurityByvalueParamTest.T1PurityByvalueParamCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1PurityByvalueParamCheck', [
    'V the fixture index was built', 'V the routines carry a verdict (12)', 'T1 IncValue: a by-value write is no effect', 'T2 IncSecond: a by-value write is no effect',
    'T3 MultiName: a by-value write is no effect', 'T4 IncDefault: a by-value write is no effect', 'T5 CallsIncVar: a by-value write is no effect',
    'T6 M: a by-value write is no effect', 'C1 CONTROL IncVar: stays reported as p0', 'C2 CONTROL IncOut: stays reported as p0',
    'C3 CONTROL IncSecondVar: stays reported as p1', 'C4 CONTROL MultiVar: stays reported as p2', 'C5 CONTROL IncAlias: stays reported as p0',
    'C6 CONTROL CallsIncVarV: stays reported as p0']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2PurityByvalueParamTest);

end.
