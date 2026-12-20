unit DLT.T210c14.ForwardStubPairing;

/// <summary>Twin of run_forward_stub_pairing.ps1 : builds tests\ForwardStubTests.dpr with the gated dcc64 and runs it; one test per check line the
/// harness prints, plus the build and the exit code.</summary>
/// <remarks>The harness is built by TT210c14.RunDpr (gated dcc64, the engine source folders on -U, -B) into a scratch
/// folder, never into the tree. The runner has no SKIP of its own; a failed build or a missing exe records every check
/// as red ("not reached"). Build + 24 harness checks + exit code: 26 checks -> 26 tests. Category t210c14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_forward_stub_pairing.ps1 twin.</summary>
  [TestFixture]
  [Category('t210c14')]
  TDLT210c14ForwardStubPairingTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds and runs the harness once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT210c14ForwardStubPairingCheck(const pId: string);
  end;

implementation

uses
  DLT.T210c14.Common;

const
  HARNESS_DPR = 'ForwardStubTests.dpr';
  FX_TAG = 't210c14fwd';

function Ids: TArray<string>;
begin
  Result:= TT210c14.AllIds([
    'one index per row',
    'S1: class stub (id 2) pairs with the real TFoo (id 5)',
    'S7: interface stub (id 3) pairs with the real IFoo (id 7)',
    'the real TFoo is not itself a stub',
    'the real IFoo (heritage-less but WITH a member) is not a stub',
    'S2: lone TOnlyStub is not a stub',
    'S3: empty TEmpty is not a stub',
    'members are never stubs',
    'two rows fewer',
    'stub id 2 is gone',
    'stub id 3 is gone',
    'real TFoo survives',
    'S1: real TFoo carries ForwardLine = 4',
    'S7: real IFoo carries ForwardLine = 5',
    'S2: lone stub survives with ForwardLine 0',
    'S3: empty class survives with ForwardLine 0',
    'input array untouched (fold returns a copy)',
    'single row returned as is',
    'nil in, nil out',
    'a row the callback calls parented is never folded',
    'nil callback = no children known = fold happens',
    'nearest later twin in the SAME file wins (line 9, id 3)',
    'a twin in another file is not a target',
    'tfoo completes TFoo'
  ]);
end;

procedure TDLT210c14ForwardStubPairingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT210c14.RunDpr(FRec, Ids, HARNESS_DPR, FX_TAG);
end;

procedure TDLT210c14ForwardStubPairingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c14ForwardStubPairingTest.TT210c14ForwardStubPairingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT210c14ForwardStubPairingCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT210c14ForwardStubPairingTest);

end.
