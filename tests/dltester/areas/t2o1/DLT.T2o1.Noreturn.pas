unit DLT.T2o1.Noreturn;

/// <summary>Twin of run_v161_NORETURN.ps1: noreturn-contract reports a routine DECLARED noreturn whose body falls off the end (or leaves by Exit) on tests\fixtures\v161-noreturn; every other line stays silent.</summary>
/// <remarks>Same checks and expectations as the runner. A fixture line that must report carries "// FIRE noreturn-contract". The runner's per-line "fires <key>" check is one test per FIRE line (3 of them; the "three firing controls" check pins the number). The engine runs as a spawned process (TDLProcess, DLTESTER_ENGINE_EXE), stdout only: in the whole battery the in-process engine reported two extra findings (System.SysUtils.pas:30, uNr.pas:69) from state an earlier test left behind, which the runner's fresh process never sees. Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_NORETURN.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1NoreturnTest = class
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
    procedure O1NoreturnCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit;

const
  Rule = 'noreturn-contract';
  FireLines = 3;

/// <summary>Runs a lint verb as a spawned engine with --json and reads the findings.</summary>
function SpawnLint(const pArgs: array of string; const pDir: string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= nil;
  for var S: string in pArgs do
    A:= A + [S];
  Result:= TTwinKit.FindsOf(TDLProcess.Run(TDLPaths.EngineExe, A + ['--json'], pDir).StdOut);
end;

function SortedJoin(const pKeys: TArray<string>): string;
begin
  var A: TArray<string>:= Copy(pKeys);
  TArray.Sort<string>(A);
  Result:= string.Join(' ', A);
end;

procedure TDLT2o1NoreturnTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2onoreturn');
  try
    Fx.CopyFixture('tests\fixtures\v161-noreturn', 'src');
    var Cfg: string:= Fx.P('cfg.json');
    TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
    var Ix: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', Fx.P('src'), '--db', Fx.Db], Fx.Work);
    FRec.Add('index exit 0', Ix.ExitCode = 0, 'rc=' + IntToStr(Ix.ExitCode));
    var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), Rule);
    var Got: TArray<TTwinFind>:= SpawnLint(['lint-all', '--db', Fx.Db, '--config', Cfg, '--rule', Rule], Fx.Work);
    var Keys: TArray<string>:= TTwinKit.Keys(Got);
    FRec.Add('the fixture has three firing controls', Length(Want) = FireLines, IntToStr(Length(Want)));
    for var I: Integer:= 0 to FireLines - 1 do
      FRec.Add('fires FIRE line ' + IntToStr(I + 1), (I <= High(Want)) and TTwinKit.Has(Keys, Want[I]), 'missing ' + (if I <= High(Want) then Want[I] else '(no such FIRE line)'));
    var Extra: TArray<string>:= TTwinKit.Minus(Keys, Want);
    FRec.Add(Rule + ' is silent elsewhere', Length(Extra) = 0, TTwinKit.Join(Extra));
    var NotWarn: Integer:= 0;
    for var F: TTwinFind in Got do
      if F.Severity <> 'warning' then
        Inc(NotWarn);
    FRec.Add('the falls-off-the-end finding is a warning', NotWarn = 0, IntToStr(NotWarn) + ' finding(s) of another severity');
    var One: TArray<TTwinFind>:= SpawnLint(['lint', Fx.P('src\uNr.pas'), '--db', Fx.Db, '--config', Cfg, '--rule', Rule], Fx.Work);
    FRec.Add('lint <file> reports the same lines as lint-all', SortedJoin(TTwinKit.Keys(One)) = SortedJoin(Keys), 'file [' + SortedJoin(TTwinKit.Keys(One)) + '] all [' + SortedJoin(Keys) + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2o1NoreturnTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1NoreturnTest.O1NoreturnCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1NoreturnCheck', ['index exit 0', 'the fixture has three firing controls', 'fires FIRE line 1', 'fires FIRE line 2', 'fires FIRE line 3',
    Rule + ' is silent elsewhere', 'the falls-off-the-end finding is a warning', 'lint <file> reports the same lines as lint-all']);
  TDUnitX.RegisterTestFixture(TDLT2o1NoreturnTest);

end.
