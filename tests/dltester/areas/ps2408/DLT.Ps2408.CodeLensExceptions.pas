unit DLT.Ps2408.CodeLensExceptions;

/// <summary>Twin of run_codelens_exceptions.ps1 (which delegates to run_codelens_cache_lru.ps1 with another .dpr): builds tests\CodeLensExceptionsTests.dpr with the gated dcc64 and runs it; one test per check line the harness prints, plus the build and the exit-and-summary check.</summary>
/// <remarks>Same build as the cache-LRU twin (dcc64 -B, -U src\delphi-plugin;src\core). Build + 22 harness checks + exit = 24 tests. Category ps2408.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_codelens_exceptions.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2408')]
  TDLPs2408CodeLensExceptionsTest = class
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
    procedure TPs2408CodeLensExceptionsCheck(const pId: string);
  end;

implementation

uses
  DLT.Ps2408.Common;

const
  HARNESS_DPR = 'CodeLensExceptionsTests.dpr';
  FX_TAG = 'ps2408exc';
  ID_BUILD = 'harness builds (dcc64 -B, plugin + core source folders on -U)';
  ID_EXIT = 'harness exit code 0 and a "N passed, 0 failed" summary (PASS)';
  NAMES: array[0..21] of string = (
    'label: callers + exceptions',
    'label: exceptions only (no caller entry)',
    'label: callers + implementors + exceptions',
    'label control: no exception title = the 1.48 label',
    'label control: zero callers still labelled',
    'label control: nothing = empty',
    'parse: ok',
    'parse: the four arrays agree in length',
    'parse: title merged onto the caller line',
    'parse: title-only line appended with no caller label',
    'parse: title merged onto an implementor-only line',
    'parse: line without a title gets empty',
    'parse control: old engine reply is ok',
    'parse control: old engine -> no titles, arrays agree',
    'parse control: no counts = not ok, empty arrays',
    'lens: caller line shows the exception title',
    'lens: raising routine without callers shows the title alone',
    'lens: implementor line keeps its part and gains the title',
    'lens: untitled line unchanged',
    'lens control: old engine caller line unchanged',
    'lens control: old engine has no line 30 label',
    'lens control: old engine implementor line unchanged');

function Ids: TArray<string>;
begin
  Result:= [ID_BUILD];
  for var N: string in NAMES do
    Result:= Result + [N];
  Result:= Result + [ID_EXIT];
end;

procedure TDLPs2408CodeLensExceptionsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TPs2408.RunNamed(FRec, ID_BUILD, NAMES, ID_EXIT, HARNESS_DPR, FX_TAG,
    TPs2408.Switches(['src\delphi-plugin', 'src\core']), 'PASS  ');
end;

procedure TDLPs2408CodeLensExceptionsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2408CodeLensExceptionsTest.TPs2408CodeLensExceptionsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2408CodeLensExceptionsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLPs2408CodeLensExceptionsTest);

end.
