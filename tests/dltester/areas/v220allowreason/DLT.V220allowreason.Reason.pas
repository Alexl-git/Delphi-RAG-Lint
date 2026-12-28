unit DLT.V220allowreason.Reason;

/// <summary>2.2 ALLOWREASON: `allow --apply --reason` (1) stores a reason with commas whole when it arrives as ONE argv
/// element (control: the engine does not split it), (2) warns on stderr about a stray positional word after a value flag
/// (a PowerShell array splat `--reason a b` used to drop `b` silently), (3) when the line's marker is shared with another
/// rule, a new reason that EXTENDS an existing segment replaces that segment instead of repeating its text.</summary>
/// <remarks>Fixture: one 9-line unit, line 7 `X:= 42;`. Controls: a different reason on a shared marker is still appended
/// (INT-W2b), and the same reason twice is a byte-identical no-op. Category v220allowreason.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>allow --reason (ALLOWREASON).</summary>
  [TestFixture]
  [Category('v220allowreason')]
  TDLV220allowreasonReasonTest = class
  strict private
    FFx: TC4Fx;
    function Fresh(const pName: string): string;
    function Allow(const pPath, pRule: string; const pExtra: array of string; out pErr: string): string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>CONTROL: one argv element with commas is stored whole.</summary>
    [Test] procedure CommaReasonStoredWhole;
    /// <summary>RED on 2.1: a stray word after --reason's value is named on stderr.</summary>
    [Test] procedure StrayPositionalWarns;
    /// <summary>The stray-word run still stores the reason it was given.</summary>
    [Test] procedure StrayPositionalStillWritesReason;
    /// <summary>CONTROL: no warning when every argument is consumed.</summary>
    [Test] procedure NoWarningOnCleanCall;
    /// <summary>RED on 2.1: an extended reason on a shared marker replaces its prefix instead of repeating it.</summary>
    [Test] procedure ExtendedReasonOnSharedMarkerIsNotRepeated;
    /// <summary>CONTROL: an unrelated reason on a shared marker is still appended.</summary>
    [Test] procedure UnrelatedReasonOnSharedMarkerIsAppended;
    /// <summary>CONTROL: the same reason twice is a no-op.</summary>
    [Test] procedure SameReasonTwiceIsNoOp;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4as5.Common;

function TDLV220allowreasonReasonTest.Fresh(const pName: string): string;
begin
  FFx.Put(pName + '.pas', TT45.Ln(['unit ' + pName + ';', 'interface', 'implementation', 'procedure P;', 'var X: Integer;', 'begin',
    '  try X:= 42; except end;', 'end;' { both rules have a finding on the line }, 'end.']));
  Result:= FFx.P(pName + '.pas');
end;

function TDLV220allowreasonReasonTest.Allow(const pPath, pRule: string; const pExtra: array of string; out pErr: string): string;
begin
  var A: TArray<string>:= ['allow', pPath, '--fix-line', '7', '--fix-rule', pRule, '--apply'];
  for var X: string in pExtra do
    A:= A + [X];
  var R: TDLProcResult:= TT45.Go(FFx, A);
  pErr:= TT45.Err(R);
  Result:= TFile.ReadAllLines(pPath)[6];
end;

procedure TDLV220allowreasonReasonTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v220allowreason');
end;

procedure TDLV220allowreasonReasonTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV220allowreasonReasonTest.CommaReasonStoredWhole;
var E: string;
begin
  var L: string:= Allow(Fresh('ArComma'), 'magic-literal', ['--reason', 'one, two, three'], E);
  Assert.IsTrue(TT45.Rx(L, '-- one, two, three$'), L);
end;

procedure TDLV220allowreasonReasonTest.StrayPositionalWarns;
var E: string;
begin
  Allow(Fresh('ArStray'), 'magic-literal', ['--reason', 'one,', 'two'], E);
  Assert.IsTrue(TT45.Rx(E, 'two') and TT45.Rx(E, 'quote'), E);
end;

procedure TDLV220allowreasonReasonTest.StrayPositionalStillWritesReason;
var E: string;
begin
  var L: string:= Allow(Fresh('ArStray2'), 'magic-literal', ['--reason', 'one,', 'two'], E);
  Assert.IsTrue(TT45.Rx(L, '-- one,$'), L);
end;

procedure TDLV220allowreasonReasonTest.NoWarningOnCleanCall;
var E: string;
begin
  Allow(Fresh('ArClean'), 'magic-literal', ['--reason', 'one, two'], E);
  Assert.AreEqual('', E);
end;

procedure TDLV220allowreasonReasonTest.ExtendedReasonOnSharedMarkerIsNotRepeated;
var E: string;
begin
  var P: string:= Fresh('ArExtend');
  Allow(P, 'magic-literal', ['--reason', 'a, b'], E);
  Allow(P, 'empty-except', ['--reason', 'e'], E);
  var L: string:= Allow(P, 'magic-literal', ['--reason', 'a, b, c'], E);
  Assert.IsTrue(TT45.Rx(L, '-- a, b, c; e$'), L);
end;

procedure TDLV220allowreasonReasonTest.UnrelatedReasonOnSharedMarkerIsAppended;
var E: string;
begin
  var P: string:= Fresh('ArAppend');
  Allow(P, 'magic-literal', ['--reason', 'a, b'], E);
  Allow(P, 'empty-except', ['--reason', 'e'], E);
  var L: string:= Allow(P, 'magic-literal', ['--reason', 'zzz'], E);
  Assert.IsTrue(TT45.Rx(L, '-- a, b; e; zzz$'), L);
end;

procedure TDLV220allowreasonReasonTest.SameReasonTwiceIsNoOp;
var E: string;
begin
  var P: string:= Fresh('ArTwice');
  var L1: string:= Allow(P, 'magic-literal', ['--reason', 'a, b'], E);
  var L2: string:= Allow(P, 'magic-literal', ['--reason', 'a, b'], E);
  Assert.AreEqual(L1, L2);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220allowreasonReasonTest);

end.
