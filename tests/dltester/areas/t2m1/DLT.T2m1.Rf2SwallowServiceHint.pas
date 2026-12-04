unit DLT.T2m1.Rf2SwallowServiceHint;

/// <summary>Twin of run_v156_RF2_swallow_service_hint.ps1: try-except-swallowed adds a log-file / EurekaLog hint for a service unit and not for a VCL unit (both fixtures still fire).</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_RF2_swallow_service_hint.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1Rf2SwallowServiceHintTest = class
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
    procedure M1Rf2SwallowServiceHintCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.RegularExpressions;

/// <summary>Messages of the try-except-swallowed findings of one fixture file.</summary>
function Msgs(pFx: TC4Fx; const pName: string): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in TTwinKit.Lint(pFx, ['lint', pFx.P('fx\' + pName), '--rule', 'try-except-swallowed', '--quiet']) do
    if F.Rule = 'try-except-swallowed' then
      Result:= Result + [F.Msg];
end;
procedure TDLT2m1Rf2SwallowServiceHintTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mrf2');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v156-rf2', 'fx');
    var Svc: TArray<string>:= Msgs(Fx, 'RF2Service.pas');
    var Vcl: TArray<string>:= Msgs(Fx, 'RF2Vcl.pas');
    FRec.Add('service fixture still fires', Length(Svc) = 1, IntToStr(Length(Svc)));
    FRec.Add('VCL fixture still fires', Length(Vcl) = 1, IntToStr(Length(Vcl)));
    FRec.Add('service message carries the hint', (Length(Svc) = 1) and TRegEx.IsMatch(Svc[0], 'log file', [roIgnoreCase]) and TRegEx.IsMatch(Svc[0], 'EurekaLog', [roIgnoreCase]) and TRegEx.IsMatch(Svc[0], 'call stack', [roIgnoreCase]), TTwinKit.Join(Svc));
    FRec.Add('VCL message has no hint', (Length(Vcl) = 1) and not TRegEx.IsMatch(Vcl[0], 'EurekaLog', [roIgnoreCase]) and not TRegEx.IsMatch(Vcl[0], 'log file', [roIgnoreCase]), TTwinKit.Join(Vcl));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1Rf2SwallowServiceHintTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1Rf2SwallowServiceHintTest.M1Rf2SwallowServiceHintCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('M1Rf2SwallowServiceHintCheck', ['service fixture still fires', 'VCL fixture still fires', 'service message carries the hint', 'VCL message has no hint']);
  TDUnitX.RegisterTestFixture(TDLT2m1Rf2SwallowServiceHintTest);

end.