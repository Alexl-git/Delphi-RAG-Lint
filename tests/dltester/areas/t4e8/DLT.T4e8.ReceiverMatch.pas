unit DLT.T4e8.ReceiverMatch;

/// <summary>Twin of run_receiver_match.ps1: DRagLint.Core.Model.SameKnownReceiver, the receiver comparison of the Charts trace walk; two receivers past the 4096-char cap are both (?) and must never match. The runner builds tests\ReceiverMatchTests.dpr with dcc64 against the engine unit folders and runs it;
/// the test exe prints one [PASS] / [FAIL] line per check and the runner's verdict is its exit code.</summary>
/// <remarks>FIXDCC: build through TT4e8.BuildRun (gated, scratch). Without rsvars.bat the tests pass with a SKIP text.
/// One test per runner outcome (compile, exit code) plus one per printed [PASS] label (7): a label is checked by its
/// [PASS] line in the exe output. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_receiver_match.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8ReceiverMatchTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Builds and runs the harness once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8ReceiverMatchCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  TAIL_LINES = 6;
  C_BUILD = 'ReceiverMatchTests.dpr compiled and produced its exe';
  C_EXIT = 'ReceiverMatchTests.exe exit 0';
  LABELS: array[0..6] of string = (
    'M1 two too-long receivers do not match',
    'M2 a too-long receiver does not match a short one',
    'M3 a short one does not match a too-long receiver',
    'PC1 equal receivers match',
    'PC2 receivers match ignoring case',
    'PC3 different receivers do not match',
    'PC4 two bare names ('''') match, as plain equality had it');

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_EXIT];
  for var L: string in LABELS do
    Result:= Result + [L];
end;

/// A [PASS] line (bracketed or bare) of the exe output that carries the label.
function HasPass(const pOut, pLabel: string): Boolean;
begin
  Result:= False;
  for var L: string in TT4e8.Lines(pOut) do
  begin
    var T: string:= L.Trim;
    if T.StartsWith('[PASS]') then
      T:= T.Substring(Length('[PASS]')).TrimLeft
    else if T.StartsWith('PASS ') then
      T:= T.Substring(Length('PASS')).TrimLeft
    else
      Continue;
    if (T = pLabel) or T.StartsWith(pLabel + '  ') then
      Exit(True);
  end;
end;

procedure TDLT4e8ReceiverMatchTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8recvmatch');
  try
    try
      var B, R: TDLProcResult;
      var Ok: Boolean:= TT4e8.BuildRun(Fx, TDLPaths.Repo('tests'), 'ReceiverMatchTests.dpr', '-B ' + TT4e8.CliDccArgs, False, [], B, R);
      FRec.Add(C_BUILD, Ok, TT4e8.Tail(B.StdOut, TAIL_LINES));
      if not Ok then
      begin
        TT4e8.NotReached(FRec, Ids, FRec.Count, 'compile failed');
        Exit;
      end;
      FRec.Add(C_EXIT, R.ExitCode = 0, 'exit=' + R.ExitCode.ToString + ' ' + TT4e8.Tail(R.Both, TAIL_LINES));
      for var L: string in LABELS do
        FRec.Add(L, HasPass(R.Both, L), TT4e8.Tail(R.Both, TAIL_LINES));
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8ReceiverMatchTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8ReceiverMatchTest.TT4e8ReceiverMatchCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8ReceiverMatchCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8ReceiverMatchTest);

end.