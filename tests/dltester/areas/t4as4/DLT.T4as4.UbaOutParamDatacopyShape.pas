unit DLT.T4as4.UbaOutParamDatacopyShape;

/// <summary>Twin of run_uba_out_param_datacopy_shape.ps1: locals passed to `out` parameters of a wrapped cross-unit signature in an if-not call are not reported, while the same shape passed by value still is.</summary>
/// <remarks>Same 5 checks as the runner: one spawned `index` of the three-file fixture and one spawned text-mode `lint &lt;caller&gt; --db`. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uba_out_param_datacopy_shape.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4UbaOutParamDatacopyShapeTest = class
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
    procedure T4OutParamCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4as1.Common,
  DLT.T4as4.Fixtures;

function Count(const pLines: string; const pLocal: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines.Split([#10]) do
    if L.Contains('used-before-assignment') and L.ToLower.Contains('"' + pLocal + '"') then
      Inc(Result);
end;

procedure TDLT4as4UbaOutParamDatacopyShapeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4outparam');
  try
    Fx.Put('uOutCallee.pas', TT44Fix.UbaOutParamDatacopyShape1);
    Fx.Put('uOutCaller.pas', TT44Fix.UbaOutParamDatacopyShape2);
    Fx.Put('OutParams.dpr', TT44Fix.UbaOutParamDatacopyShape3);
    var Db: string:= Fx.P('OutParams.sqlite');
    TT4.Go(Fx, ['index', Fx.Work, '--db', Db]);
    FRec.Add('fixture indexed', TFile.Exists(Db), '');
    var Out: string:= TT4.Go(Fx, ['lint', Fx.P('uOutCaller.pas'), '--db', Db]).Both;
    FRec.Add('by-value VChanged is reported', Count(Out, 'vchanged') >= 1, Out);
    FRec.Add('by-value VErrCode is reported', Count(Out, 'verrcode') >= 1, Out);
    FRec.Add('LChanged passed to `out` is NOT reported', Count(Out, 'lchanged') = 0, Out);
    FRec.Add('LErrCode passed to `out` is NOT reported', Count(Out, 'lerrcode') = 0, Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4UbaOutParamDatacopyShapeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4UbaOutParamDatacopyShapeTest.T4OutParamCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4OutParamCheck', ['fixture indexed', 'by-value VChanged is reported', 'by-value VErrCode is reported', 'LChanged passed to `out` is NOT reported',
    'LErrCode passed to `out` is NOT reported']);
  TDUnitX.RegisterTestFixture(TDLT4as4UbaOutParamDatacopyShapeTest);

end.
