unit DLT.T2g1.NamedArgReaders;

/// <summary>Grammar v1.4.9 wraps an Automation named argument in exprArgNamed. Row 2: unconditional-recursion sees the call in the VALUE
/// (`S.Calc(N := Rec(S))` fires, line 16) and never treats the LABEL as a call (`S.Calc(LabelOnly := 1)` is silent, line 21). Row 3:
/// magic-literal does not flag the ordinal of `external LibName index 5` (line 10); positive control: Sqr(41) at line 26 still fires.</summary>
/// <remarks>Twin of tests\autotest\run_named_arg_readers.ps1, complete (5 checks, one test each). Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_named_arg_readers.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1NamedArgReadersTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the lint once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure G1NamedArgReadersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.Engine,
  DLT.T2g1.Common;

const
  SRC = 'unit uNamedArgReaders;'#10#10'interface'#10#10'const'#10'  LibName = ''kernel32.dll'';'#10#10'function Rec(const S: OleVariant): Integer;'#10'function LabelOnly(const S: OleVariant): Integer;'#10 +
    'function TickB: Cardinal; stdcall; external LibName index 5;'#10#10'implementation'#10#10'function Rec(const S: OleVariant): Integer;'#10'begin'#10'  Result := S.Calc(N := Rec(S));'#10'end;'#10#10 +
    'function LabelOnly(const S: OleVariant): Integer;'#10'begin'#10'  Result := S.Calc(LabelOnly := 1);'#10'end;'#10#10'function Magic: Integer;'#10'begin'#10'  Result := Sqr(41) + Sqr(0);'#10'end;'#10#10'end.'#10;

procedure TDLT2g1NamedArgReadersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1namedread');
  try
    Fx.Put('uNamedArgReaders.pas', SRC);
    var R: TDLRunResult:= TT2g.Eng(Fx, ['lint', Fx.P('uNamedArgReaders.pas'), '--enable', 'magic-literal', '--json']);  // dl:ok duplicate-code@f3d3 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
    var Total: Integer;
    var Rec: TArray<string>:= TT2g.LintValues(R.StdOut, 'unconditional-recursion', 'start_line', '', Total);
    var Mag: TArray<string>:= TT2g.LintValues(R.StdOut, 'magic-literal', 'start_line', '', Total);
    var Msg: string:= Format('unconditional-recursion lines [%s] magic-literal lines [%s]', [string.Join(',', Rec), string.Join(',', Mag)]);
    FRec.Add('lint --json answered (non-empty array)', Total > 0, 'rows=' + IntToStr(Total) + ' ' + R.StdErr);
    FRec.Add('unconditional-recursion IS reported for S.Calc(N := Rec(S)) (line 16)', MatchText('16', Rec), Msg);
    FRec.Add('unconditional-recursion NOT reported for a label-only name (line 21)', not MatchText('21', Rec), Msg);
    FRec.Add('magic-literal NOT reported on `external LibName index 5` (line 10)', not MatchText('10', Mag), Msg);
    FRec.Add('magic-literal IS reported for Sqr(41) (line 26, positive control)', MatchText('26', Mag), Msg);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2g1NamedArgReadersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1NamedArgReadersTest.G1NamedArgReadersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1NamedArgReadersCheck', ['lint --json answered (non-empty array)', 'unconditional-recursion IS reported for S.Calc(N := Rec(S)) (line 16)',
    'unconditional-recursion NOT reported for a label-only name (line 21)', 'magic-literal NOT reported on `external LibName index 5` (line 10)',
    'magic-literal IS reported for Sqr(41) (line 26, positive control)']);
  TDUnitX.RegisterTestFixture(TDLT2g1NamedArgReadersTest);

end.
