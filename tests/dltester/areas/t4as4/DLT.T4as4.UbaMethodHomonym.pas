unit DLT.T4as4.UbaMethodHomonym;

/// <summary>Twin of run_uba_method_homonym.ps1: a bare call to a method of the enclosing class must not take its parameter modes from an unrelated free routine of the same name (the out argument is not a read), with a control and a vacuity check.</summary>
/// <remarks>Same 3 checks as the runner: one spawned `index` of the two-unit fixture and one spawned `lint-all --db --rules-dir --quiet` in text mode. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uba_method_homonym.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4UbaMethodHomonymTest = class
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
    procedure T4HomonymCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4as1.Common,
  DLT.T4as3.Common,
  DLT.T4as4.Common,
  DLT.T4as4.Fixtures;

procedure TDLT4as4UbaMethodHomonymTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4homonym');
  try
    Fx.Put('src\uFree.pas', TT44Fix.UbaMethodHomonym1);
    Fx.Put('src\uRun.pas', TT44Fix.UbaMethodHomonym2);
    TT4.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var All: TArray<string>:= TT44.Reported(TT4.Go(Fx, ['lint-all', '--db', Fx.Db, '--rules-dir', TT43.Rules, '--quiet']).Both);
    var Shown: string:= TT44.Show(All);
    FRec.Add('H1 an out-arg to a homonym METHOD is NOT reported (the free routine must not answer)', not TT44.Has(All, 'hinfo'), Shown);
    FRec.Add('C1 CONTROL a never-assigned local passed by value to a free routine IS reported', TT44.Has(All, 'ctlval'), Shown);
    FRec.Add('C2 VACUITY the run reported something at all', Length(All) > 0, 'no findings -- the fixture is measuring nothing');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4UbaMethodHomonymTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4UbaMethodHomonymTest.T4HomonymCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4HomonymCheck', ['H1 an out-arg to a homonym METHOD is NOT reported (the free routine must not answer)',
    'C1 CONTROL a never-assigned local passed by value to a free routine IS reported', 'C2 VACUITY the run reported something at all']);
  TDUnitX.RegisterTestFixture(TDLT4as4UbaMethodHomonymTest);

end.
