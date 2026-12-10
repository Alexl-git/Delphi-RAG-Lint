unit DLT.T4fs14.IndexStaleLibraryGuard;

/// <summary>Twin of run_index_stale_library_guard.ps1 (149 INT): `index --library-db &lt;stale schema&gt;` degrades, never crashes. A library unit indexed into a scratch lib.sqlite and a project whose unit calls TLibThing.Create / Free: P1 positive control (current-schema library -> exit 0 and '+ library-db'), then the library stamped one version below the engine's READ range (engine_schema_read_min - 1, else schema_version - 1): S1 exit 0, S2 the output names 'library-db skipped' and 'schema', S3 no access violation.</summary>
/// <remarks>Twin of run_index_stale_library_guard.ps1. 4 checks as the runner, same order and conditions; the labels carry the runner's printed values (exit 0 / got 0). The runner's DlSqlite UPDATE is TT4fSqlite on the scratch library. The library is built from a fixture unit, never a real library DB. Every engine call is a spawned private engine. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_stale_library_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14IndexStaleLibraryGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1StaleLibraryCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Sqlite;

const
  LibSrc = '''
unit LibU;

interface

type
  TLibThing = class
  public
    procedure Run;
  end;

implementation

procedure TLibThing.Run;
begin
end;

end.
''';
  AppUSrc = '''
unit AppU;

interface

procedure Go;

implementation

uses LibU;

procedure Go;
var
  T: TLibThing;
begin
  T:= TLibThing.Create;
  T.Run;
  T.Free;
end;

end.
''';
  AppDprSrc = '''
program App;

uses
  AppU in 'AppU.pas';

begin
  Go;
end.
''';

procedure TDLT4fs14IndexStaleLibraryGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-stalelib');
  try
    Fx.Put('lib\LibU.pas', LibSrc);
    Fx.Put('app\AppU.pas', AppUSrc);
    Fx.Put('app\App.dpr', AppDprSrc);
    var Lib: string:= TT4fDb.Guard(Fx.P('lib.sqlite'));
    var LibIdx: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib]);
    Assert.AreEqual(0, LibIdx.ExitCode, 'FATAL: library index exit ' + LibIdx.Both);
    var Dpr: string:= Fx.P('app\App.dpr');

    var P1: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', TT4fDb.Guard(Fx.P('p1.sqlite')), '--library-db', Lib]);
    FRec.Add('P1 current-schema library is attached (exit ' + IntToStr(P1.ExitCode) + ')', (P1.ExitCode = 0) and TRegEx.IsMatch(P1.Both, '\+ library-db'), P1.Both);

    // 'stale' = below the engine's READ range (engine_schema_read_min - 1), else one version old.
    var Sch: string:= TT3.Go(Fx, ['schema', '--db', Lib, '--format', 'json']).Both;
    var Target: Integer;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Sch.Substring(Sch.IndexOf('{')));
    try
      Target:= (if C4Str(J, 'engine_schema_read_min') <> '' then C4Int(J, 'engine_schema_read_min') else C4Int(J, 'schema_version')) - 1;
    finally
      J.Free;
    end;
    TT4fSqlite.Exec(Lib, 'UPDATE schema_meta SET value = ''' + IntToStr(Target) + ''' WHERE key = ''schema_version''');

    var S: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', TT4fDb.Guard(Fx.P('s1.sqlite')), '--library-db', Lib]);
    var OutS: string:= S.Both;
    FRec.Add('S1 stale-schema library: index exits 0 (got ' + IntToStr(S.ExitCode) + ')', S.ExitCode = 0, OutS);
    FRec.Add('S2 the skip names the library and its schema', TRegEx.IsMatch(OutS, 'library-db skipped') and TRegEx.IsMatch(OutS, 'schema'), OutS);
    FRec.Add('S3 no access violation', not TRegEx.IsMatch(OutS, 'AccessViolation'), OutS);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14IndexStaleLibraryGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14IndexStaleLibraryGuardTest.T1StaleLibraryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1StaleLibraryCheck', ['P1 current-schema library is attached (exit 0)', 'S1 stale-schema library: index exits 0 (got 0)',
    'S2 the skip names the library and its schema', 'S3 no access violation']);
  TDUnitX.RegisterTestFixture(TDLT4fs14IndexStaleLibraryGuardTest);

end.
