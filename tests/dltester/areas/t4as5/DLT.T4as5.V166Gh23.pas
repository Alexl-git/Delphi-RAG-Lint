unit DLT.T4as5.V166Gh23;

/// <summary>Twin of run_v166_GH23.ps1 (GitHub #23): `impact --qname` on a property or a public field counts only the resolved callers (1 caller in 1 unit, also in --format json), depth 2 still walks, callgraph agrees and a type target keeps its by-name answer.</summary>
/// <remarks>Same 8 checks as the runner, in the runner's order; every engine call is spawned. The fixture is the repo folder tests\fixtures\v166\gh23-impact-property, copied to a scratch folder. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_GH23.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V166Gh23Test = class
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
    procedure T5Gh23Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T4as5.Common;

/// First callers count of levels[0] of an impact --format json answer; -1 when the shape is wrong.
function FirstLevelCallers(const pOut: string): Integer;
begin
  Result:= -1;
  var Root: TJSONValue:= TT45.Json(pOut);
  try
    var J: TJSONValue:= Root;
    if J is TJSONArray then
      if TJSONArray(J).Count > 0 then
        J:= TJSONArray(J).Items[0]
      else
        Exit;
    var L: TJSONValue:= nil;
    if J <> nil then
      L:= J.FindValue('levels');
    if (L is TJSONArray) and (TJSONArray(L).Count >= 1) then
    begin
      var C: TJSONValue:= TJSONArray(L).Items[0].FindValue('callers');
      if C <> nil then
        Result:= StrToIntDef(C.Value, -1);
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLT4as5V166Gh23Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5gh23');
  try
    var I: TDLProcResult:= TT45.IndexFixture(Fx, 'tests\fixtures\v166\gh23-impact-property', 'gh23');
    FRec.Add('fixture indexed', I.ExitCode = 0, TT45.Summary(I));
    for var Q: string in ['UTarget.TTarget.UserPassword', 'UTarget.TTarget.Pwd'] do
    begin
      var R: TDLProcResult:= TT45.Go(Fx, ['impact', '--qname', Q, '--depth', '1', '--db', Fx.Db]);
      FRec.Add(Q + ' depth 1 = 1 caller in 1 unit', TT45.Rx(R.StdOut, 'Depth 1:\s+1 callers in 1 units'), 'out=[' + R.StdOut + ']');
      R:= TT45.Go(Fx, ['impact', '--qname', Q, '--depth', '1', '--format', 'json', '--db', Fx.Db]);
      FRec.Add(Q + ' json depth-1 callers = 1', FirstLevelCallers(R.StdOut) = 1, 'out=[' + R.StdOut + ']');
    end;
    var G: TDLProcResult:= TT45.Go(Fx, ['callgraph', '--qname', 'UTarget.TTarget.UserPassword', '--direction', 'callers', '--depth', '1', '--db', Fx.Db]);
    FRec.Add('control: callgraph agrees (SetKnown only)', TT45.Rx(G.StdOut, 'SetKnown') and not TT45.Rx(G.StdOut, 'SetUnknown'), 'out=[' + G.StdOut + ']');
    var D2: TDLProcResult:= TT45.Go(Fx, ['impact', '--qname', 'UTarget.TTarget.UserPassword', '--depth', '2', '--db', Fx.Db]);
    FRec.Add('control: depth 2 walks on to UCaller.Outer', TT45.Rx(D2.StdOut, 'Depth 2:\s+1 callers in 1 units'), 'out=[' + D2.StdOut + ']');
    var T: TDLProcResult:= TT45.Go(Fx, ['impact', '--qname', 'UTarget.TTarget', '--depth', '1', '--db', Fx.Db]);
    FRec.Add('control: a type keeps its by-name answer', (T.ExitCode = 0) and TT45.Rx(T.StdOut, 'Depth 1:\s+[1-9]'), 'rc=' + IntToStr(T.ExitCode) + ' out=[' + T.StdOut + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as5V166Gh23Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V166Gh23Test.T5Gh23Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5Gh23Check', ['fixture indexed',
    'UTarget.TTarget.UserPassword depth 1 = 1 caller in 1 unit', 'UTarget.TTarget.UserPassword json depth-1 callers = 1',
    'UTarget.TTarget.Pwd depth 1 = 1 caller in 1 unit', 'UTarget.TTarget.Pwd json depth-1 callers = 1',
    'control: callgraph agrees (SetKnown only)', 'control: depth 2 walks on to UCaller.Outer', 'control: a type keeps its by-name answer']);
  TDUnitX.RegisterTestFixture(TDLT4as5V166Gh23Test);

end.
