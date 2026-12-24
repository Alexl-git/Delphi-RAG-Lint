unit DLT.V250rttidfm25.Rules;

/// <summary>RTTIDFM25 (2.5): rtti-unavailable stays silent for a published record property of a class with its own Writer and Reader (FPFIX25-7) only when no indexed .dfm streams the class. A .dfm that instantiates the class, or a descendant of it, runs TWriter / TReader over the component, so the skipped record property is lost and the finding fires.</summary>
/// <remarks>Fixtures: tests\lint-project\rttidfm25\src (uRdDirect + .dfm, uRdDesc + .dfm, uRdNone). The engine is TT3.Exe (DLTESTER_ENGINE_EXE selects it, so the same area runs RED on the FPFIX25-7 engine and GREEN on the fixed one). Category v250rttidfm25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per check.</summary>
  [TestFixture]
  [Category('v250rttidfm25')]
  TDLV250Rttidfm25Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check id.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250Rttidfm25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  IdDirect = 'rd1 class with Writer + Reader that a .dfm instantiates: the record property fires (1)';
  IdDesc   = 'rd2 class with Writer + Reader whose descendant a .dfm instantiates: fires (1)';
  IdNone   = 'rd3 CONTROL (FPFIX25-7): the same class in no .dfm stays silent (0)';

/// <summary>Findings of rtti-unavailable in one fixture unit.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The project index.</param>
/// <param name="pUnit">Fixture unit file name.</param>
/// <returns>The rtti-unavailable findings.</returns>
function Hits(pFx: TC4Fx; const pDb, pUnit: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in TT3.Finds(pFx, ['lint', pFx.P('src\' + pUnit), '--db', pDb, '--rule', 'rtti-unavailable']) do
    if SameText(F.Rule, 'rtti-unavailable') then Inc(Result);
end;

procedure TDLV250Rttidfm25Test.SetupFixture;
var
  Fx: TC4Fx;
  Db: string;
  procedure Check(const pId, pUnit: string; pWant: Integer);
  begin
    var N: Integer:= Hits(Fx, Db, pUnit);
    FRec.Add(pId, N = pWant, 'hits=' + IntToStr(N) + ' want=' + IntToStr(pWant));  // dl:ok string-equality-comparison@5458 -- REVIEWED 2026-12-23 RTTIDFM25: N and pWant are Integers; the rule cannot type the inline var (FPFIX25-1 owns that shape)
  end;
begin
  FRec:= TC4Rec.Create;
  Fx:= TC4Fx.Create('v250rttidfm25');
  try
    TT5.Stage(Fx, 'tests\lint-project\rttidfm25\src', 'src');
    TT5.Stage(Fx, 'tests\lint-project\rttidfm25\src', 'src', '*.dfm');
    Db:= Fx.P('fx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    Check(IdDirect, 'uRdDirect.pas', 1);
    Check(IdDesc, 'uRdDesc.pas', 1);
    Check(IdNone, 'uRdNone.pas', 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLV250Rttidfm25Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV250Rttidfm25Test.V250Rttidfm25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250Rttidfm25Check', [IdDirect, IdDesc, IdNone]);
  TDUnitX.RegisterTestFixture(TDLV250Rttidfm25Test);
end.