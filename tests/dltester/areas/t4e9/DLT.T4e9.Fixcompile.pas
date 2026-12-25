unit DLT.T4e9.Fixcompile;

/// <summary>Twin of run_v1523_FIXCOMPILE.ps1: `lint --fix --apply` must never emit code that does not compile: the exact failing statements (A ifthen-to-if-expression in a generic routine over interface method calls, B ifthen-to-if-expression with an array-concatenation arm, C nonminimal-bool on TTSNode operands whose helper declares Equal and no NotEqual, D no doubled grouping pair) are fixed in a scratch copy, the fixed unit must compile (dcc32), the unsafe statements are left as written and the positive controls in the same file are still rewritten.</summary>
/// <remarks>FIXDCC: the three fixtures are the runner's here-strings, copied verbatim into data\*.fxsrc of this area; each is written to a TC4Fx scratch folder and compiled with dcc32 through TT4e9.Dcc32Errors (gated). The fixer runs with --no-compile-gate (the compile is the twin's). rsvars.bat or dcc32.exe missing -> SKIP (the runner exits 0 with SKIP when dcc32 is missing). 14 checks -> 14 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_FIXCOMPILE.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9FixcompileTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9FixcompileCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e9.Common;

const
  NAMES: array[0..13] of string = (
    'A: the fixture compiles before the fix', 'A: the fixed generic unit compiles',
    'A: the generic-typed method-call arms are left as written',
    'A control: the Integer target in the same generic routine is still rewritten',
    'B: the fixture compiles before the fix', 'B: the fixed array unit compiles (no E2010, no F2084)',
    'B: no array-concatenation arm became an if-expression',
    'B control: the Integer assignment in the same routine is still rewritten',
    'C: the fixture compiles before the fix', 'C: the fixed TTSNode unit compiles (no E2015)',
    'C: every TTSNode comparison is left as written', 'C control: the Integer comparison is still rewritten',
    'C control: the enum comparison is still rewritten', 'D: no doubled grouping pair ((A <> B))');

function Ids: TArray<string>;
begin
  Result:= [];
  for var N: string in NAMES do
    Result:= Result + [N];
end;

function Fix(pFx: TT4e9Fx; const pPath, pRule: string): string;
begin
  Result:= pFx.Run(['lint', '--in', pPath, '--fix', '--apply', '--no-backup', '--no-compile-gate', '--enable', pRule, '--rule', pRule,
    '--fix-rule', pRule]).Out;
end;

procedure TDLT4e9FixcompileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9fixcomp');
  try
    try
      var Nm: TArray<string>:= Ids;
      var Idx: Integer:= 0;
      var Ck: TProc<Boolean, string>:= procedure(pOk: Boolean; pDetail: string)
        begin
          FRec.Add(Nm[Idx], pOk, pDetail);
          Inc(Idx);
        end;
      var Pa: string:= Fx.P('FxGeneric.pas');
      TT4e9.PutText(Pa, TT4e9.FixSource('FxGeneric.pas'));
      Ck(TT4e9.Dcc32Errors(Pa) = '', 'the fixture does not compile');
      Fix(Fx, Pa, 'ifthen-to-if-expression');
      var Ta: string:= TT4e9.GetText(Pa);
      var Err: string:= TT4e9.Dcc32Errors(Pa);
      Ck(Err = '', Err);
      Ck(Ta.Contains('if B = Boundary then Acc := AAnalysis.Boundary') and Ta.Contains('if Fwd then Acc := AAnalysis.Join(Acc, AOut[P])'), Ta);
      Ck(Ta.Contains('Boundary := if Fwd then ACfg.EntryIdx else ACfg.ExitIdx;'), Ta);

      var Pb: string:= Fx.P('FxArrays.pas');
      TT4e9.PutText(Pb, TT4e9.FixSource('FxArrays.pas'));
      Ck(TT4e9.Dcc32Errors(Pb) = '', 'the fixture does not compile');
      Fix(Fx, Pb, 'ifthen-to-if-expression');
      var Tb: string:= TT4e9.GetText(Pb);
      Err:= TT4e9.Dcc32Errors(Pb);
      Ck(Err = '', Err);
      Ck(not C4Rx(Tb, ':=\s*if\s[^;]*\+\s*\['), Tb);
      Ck(Tb.Contains('N := if ADfmExact then 1 else 2;'), Tb);

      var Pc: string:= Fx.P('FxNodes.pas');
      TT4e9.PutText(Pc, TT4e9.FixSource('FxNodes.pas'));
      Ck(TT4e9.Dcc32Errors(Pc) = '', 'the fixture does not compile');
      Fix(Fx, Pc, 'nonminimal-bool');
      var Tc: string:= TT4e9.GetText(Pc);
      Err:= TT4e9.Dcc32Errors(Pc);
      Ck(Err = '', Err);
      Ck(Tc.Contains('not (N = ARoutine)') and Tc.Contains('not (ANode.NamedChild(I) = StartN)') and  // dl:ok boolean-expression-complexity@b1e5 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        Tc.Contains('not (ANode.NamedChild(I) = ANode.ChildByField(''body''))') and Tc.Contains('not (N = OwnerProc)') and
        Tc.Contains('not (TargetList = TargetListTo)') and Tc.Contains('not (N = ASel.Proc)'), Tc);
      Ck(Tc.Contains('(I <> 0) and (Result > 0)'), Tc);
      Ck(Tc.Contains('if (K <> kA) then'), Tc);
      Ck(not C4Rx(Tc, '\(\(I <> 0\)\)'), Tc);
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9FixcompileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9FixcompileTest.TT4e9FixcompileCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9FixcompileCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9FixcompileTest);

end.