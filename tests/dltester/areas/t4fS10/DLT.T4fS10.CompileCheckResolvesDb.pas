unit DLT.T4fS10.CompileCheckResolvesDb;

/// <summary>Twin of run_compile_check_resolves_db.ps1: `compile-check &lt;dpr&gt; --format json` must report what dcc says even when no database resolves for the target (the store is a cache for the answer, not the answer). Two fixtures with no project file and no _D-RAG beside them: Tiny.dpr (compiles clean) and Broken.dpr (an undeclared identifier, a real compile error); a third call passes an explicit --db and must print no skip warning.</summary>
/// <remarks>Twin of run_compile_check_resolves_db.ps1. 7 checks, 1:1 with the runner. The spawned engine runs the real dcc (RAD Studio), exactly as the runner does. Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_compile_check_resolves_db.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10CompileCheckResolvesDbTest = class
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
    procedure T1S10CompileCheckDbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Id1 = '1. does NOT exit 2 (the old "no --db" bail)';
  Id2 = '2. the "no --db was given" refusal is gone';
  Id3 = '3. a JSON array is still emitted';
  Id4 = '4. it SAYS caching was skipped, rather than skipping it silently';
  Id5 = '5. positive control: a real compile ERROR comes back as JSON';
  Id6 = '6. positive control: an error run exits 1, so exit codes still mean something';
  Id7 = '7. an explicit --db is honoured (no skip warning)';
  TextGood = 'program Tiny;'#10#10'{$APPTYPE CONSOLE}'#10#10'begin'#10'  Writeln(''hi'');'#10'end.';
  TextBad = 'program Broken;'#10#10'{$APPTYPE CONSOLE}'#10#10'begin'#10'  ThisIdentifierDoesNotExist;'#10'end.';
  SkipWarn = 'no database resolved for this target';
  CompileTimeoutMs = 600000;

procedure TDLT4fS10CompileCheckResolvesDbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-ccdb');
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Fx.Work;
    Fx.Put('Tiny.dpr', TextGood);
    var Good: string:= Fx.P('Tiny.dpr');

    var R1: TDLProcResult:= TDLProcess.Run(Eng, ['compile-check', Good, '--format', 'json'], Work, CompileTimeoutMs);
    var Out1: string:= R1.Both;
    FRec.Add(Id1, R1.ExitCode <> 2, 'exit=' + IntToStr(R1.ExitCode));
    FRec.Add(Id2, not TRegEx.IsMatch(Out1, 'no --db was given and no project database resolves here', [roIgnoreCase]), 'this string returning means the cache became mandatory again');
    FRec.Add(Id3, TRegEx.IsMatch(Out1, '\[\s*\]|\[\s*\{', [roIgnoreCase]), 'output=[' + Out1.Trim + ']');
    FRec.Add(Id4, TRegEx.IsMatch(Out1, SkipWarn, [roIgnoreCase]), 'a silent skip is how the original defect stayed invisible');

    Fx.Put('Broken.dpr', TextBad);
    var R2: TDLProcResult:= TDLProcess.Run(Eng, ['compile-check', Fx.P('Broken.dpr'), '--format', 'json'], Work, CompileTimeoutMs);
    FRec.Add(Id5, TRegEx.IsMatch(R2.Both, '"severity":"Error"', [roIgnoreCase]), 'exit=' + IntToStr(R2.ExitCode) + ' output=[' + R2.Both.Trim + ']');
    FRec.Add(Id6, R2.ExitCode = 1, 'exit=' + IntToStr(R2.ExitCode));

    var Db: string:= TT4fDb.Guard(Fx.P('cache.sqlite'));
    TDLProcess.Run(Eng, ['index', Work, '--db', Db, '--rebuild'], Work);
    var Out3: string:= TDLProcess.Run(Eng, ['compile-check', Good, '--db', Db, '--format', 'json'], Work, CompileTimeoutMs).Both;
    FRec.Add(Id7, not TRegEx.IsMatch(Out3, SkipWarn, [roIgnoreCase]), 'output=[' + Out3.Trim + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fS10CompileCheckResolvesDbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10CompileCheckResolvesDbTest.T1S10CompileCheckDbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S10CompileCheckDbCheck', [Id1, Id2, Id3, Id4, Id5, Id6, Id7]);
  TDUnitX.RegisterTestFixture(TDLT4fS10CompileCheckResolvesDbTest);

end.
