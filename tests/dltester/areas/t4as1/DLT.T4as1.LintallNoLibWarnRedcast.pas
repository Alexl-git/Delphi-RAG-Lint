unit DLT.T4as1.LintallNoLibWarnRedcast;

/// <summary>Twin of run_lintall_no_library_warning.ps1: lint-all with no platform library named anywhere writes ONE "no platform library for this run" warning line (saying what is dropped and what to do), stays silent for --library-db none and for a named library, and still warns under --quiet and --json (stderr).</summary>
/// <remarks>Same 7 checks as the runner (S0, W1, W2, C1-C4). The engine is the HERMETIC copy (no drag-lint.json, the runners' Get-HermeticEngine) and SPAWNED; the fixture is tests\fixtures\refactor\redcast. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lintall_no_library_warning.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1LintallNoLibWarnRedcastTest = class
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
    procedure T1NoLibWarnCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T4as1.Common;

const
  Warn = 'no platform library for this run';

/// <summary>stderr of `lint-all --rule unused-global` plus extra arguments.</summary>
function Err(pFx: TC4Fx; const pDb: string; const pMore: array of string): string;
begin
  var A: TArray<string>:= ['lint-all', '--output', pFx.P('out.txt'), '--db', pDb, '--rule', 'unused-global'];
  for var S: string in pMore do
    A:= A + [S];
  Result:= TT4.Go(pFx, A, True).StdErr;
end;

procedure TDLT4as1LintallNoLibWarnRedcastTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1nolibw');
  try
    Fx.CopyFixture('tests\fixtures\refactor\redcast', 'p');
    var Db: string:= Fx.P('p\p.sqlite');
    var Ix: Integer:= TT4.Go(Fx, ['index', '--project', Fx.P('p\RedCast.dproj'), '--db', Db, '--library-db', 'none'], True).ExitCode;
    FRec.Add('S0 the fixture indexes', Ix = 0, 'exit ' + IntToStr(Ix));
    var None: string:= Err(Fx, Db, []);
    FRec.Add('W1 no library named anywhere: one warning line', TRegEx.Matches(None, Warn).Count = 1, None);
    FRec.Add('W2 the line says what is lost and what to do', None.Contains('stays unknown') and None.Contains('--library-db'), None);  // v169 TAILS-CODE: was 'are dropped' -- untrue, dataset-open-without-close still fires
    FRec.Add('C1 control: --library-db none says nothing', not Err(Fx, Db, ['--library-db', 'none']).Contains(Warn));
    FRec.Add('C2 control: a named library says nothing', not Err(Fx, Db, ['--library-db', Db]).Contains(Warn));
    FRec.Add('C3 --quiet still warns (1.65 FIX165 item 3: the warning is in EVERY output mode)', Err(Fx, Db, ['--quiet']).Contains(Warn));
    FRec.Add('C4 --json still warns on stderr (1.65 FIX165 item 3; stderr never carries the JSON)', Err(Fx, Db, ['--json']).Contains(Warn));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1LintallNoLibWarnRedcastTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1LintallNoLibWarnRedcastTest.T1NoLibWarnCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NoLibWarnCheck', ['S0 the fixture indexes', 'W1 no library named anywhere: one warning line', 'W2 the line says what is lost and what to do',
    'C1 control: --library-db none says nothing', 'C2 control: a named library says nothing', 'C3 --quiet still warns (1.65 FIX165 item 3: the warning is in EVERY output mode)',
    'C4 --json still warns on stderr (1.65 FIX165 item 3; stderr never carries the JSON)']);
  TDUnitX.RegisterTestFixture(TDLT4as1LintallNoLibWarnRedcastTest);

end.
