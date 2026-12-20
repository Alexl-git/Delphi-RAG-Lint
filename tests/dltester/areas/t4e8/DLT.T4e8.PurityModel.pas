unit DLT.T4e8.PurityModel;

/// <summary>Twin of run_purity_model.ps1: the database-free test of DRagLint.Analysis.Purity (effect-summary lattice, purity axioms and built-in table, call-argument lexer, body scanner, escape classifier, callee translation). The runner builds tests\PurityModelTests.dpr with dcc64 against the engine unit folders and runs it;
/// the test exe prints one [PASS] / [FAIL] line per check and the runner's verdict is its exit code.</summary>
/// <remarks>FIXDCC: build through TT4e8.BuildRun (gated, scratch). Without rsvars.bat the tests pass with a SKIP text.
/// One test per runner outcome (compile, exit code) plus one per printed [PASS] label (93): a label is checked by its
/// [PASS] line in the exe output. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_purity_model.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8PurityModelTest = class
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
    procedure TT4e8PurityModelCheck(const pId: string);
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
  C_BUILD = 'PurityModelTests.dpr compiled and produced its exe';
  C_EXIT = 'PurityModelTests.exe exit 0';
  LABELS: array[0..92] of string = (
    'empty summary is effect-free',
    'empty encodes as ""',
    'params sorted and distinct',
    'first blocker is the witness',
    'a param write is NOT effect-free',
    're-adding changes nothing',
    'encode order g,h,s,p,?',
    'decode round-trips flags',
    'decode round-trips params',
    'decode "" is empty',
    'decode h,s',
    'Exit is an axiom',
    'length is an axiom (case-insensitive)',
    'Integer cast is an axiom',
    'PChar cast is an axiom',
    'Inc is NOT an axiom',
    'SetLength is NOT an axiom',
    'Halt is NOT an axiom',
    'Assert is NOT an axiom',
    'Format is NOT an axiom',
    'SetLength -> p0',
    'Inc -> p0',
    'Insert -> p1',
    'Delete -> p0',
    'Val -> p1,p2',
    'Str -> p1',
    'Move -> p1',
    'FillChar -> p0',
    'New -> p0',
    'GetMem -> p0',
    'Dispose -> h',
    'FreeMem -> h',
    'Include -> p0',
    'Exclude -> p0',
    'Trim is not built in',
    'simple two args',
    'nested call, string comma, set comma',
    'multi-line list',
    'no parenthesis = zero args, lexed',
    'brace comment skipped',
    'a directive inside the list is UNLEXABLE',
    'unbalanced is UNLEXABLE',
    'empty parentheses = zero args',
    'only the FIRST group after the name',
    'doubled quote inside a literal',
    'paren-star comment skipped',
    'address-of and typecast are single arguments',
    'var block seen',
    'with seen',
    'bare inherited seen',
    'no inline var',
    'inline var seen',
    'with inside comment/string NOT seen',
    'inherited inside comment/string NOT seen; explicit inherited Create is not BARE',
    'no var block',
    'for var is an inline var',
    'non-escaping local',
    'escaping local is unknown',
    'local with a suffix is unknown',
    'parameter -> its ordinal',
    'member of a parameter is still the parameter',
    'field -> self',
    'Self -> self',
    'member of a field -> self',
    'numeric literal',
    'string literal',
    'unclassified name is unknown',
    'address-of is unknown',
    'RHS of := escapes',
    'LHS of := does not',
    'argument position is reported, not an escape',
    'address-of escapes',
    'address-of inside a call escapes (no := present)',
    'an @ on ANOTHER argument does not escape this one',
    'condition does not escape',
    'receiver position does not escape',
    'p0 through a local: caller stays effect-free',
    'p0 through a field: s',
    'witness names callee, ordinal and field',
    'p0 through param #1: p1',
    'unlexed arguments: unknown',
    'unlexed witness',
    'g propagates through a local argument',
    'g witness',
    's with Self receiver: s',
    's with a parameter receiver: p0',
    's with a non-escaping local receiver: nothing',
    's with an unknown receiver: ?',
    'h and ? propagate',
    'two names, modifiers stripped',
    'capped list is flagged',
    'capped list still yields the shown names',
    'empty');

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

procedure TDLT4e8PurityModelTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8purity');
  try
    try
      var B, R: TDLProcResult;
      var Ok: Boolean:= TT4e8.BuildRun(Fx, TDLPaths.Repo('tests'), 'PurityModelTests.dpr', '-B ' + TT4e8.CliDccArgs, False, [], B, R);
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

procedure TDLT4e8PurityModelTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8PurityModelTest.TT4e8PurityModelCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8PurityModelCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8PurityModelTest);

end.