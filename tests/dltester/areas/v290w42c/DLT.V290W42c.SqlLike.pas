unit DLT.V290W42c.SqlLike;

/// <summary>2.9: `drag-lint sql --timeout-ms` also holds for one long LIKE or GLOB, and their answers stay SQLite's.</summary>
/// <remarks>Category v290w42c.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One small index, asked with statements that spend their time inside one call.</summary>
  [TestFixture]
  [Category('v290w42c')]
  TDLV290W42cSqlLikeTest = class
  private
    FFx: TC4Fx;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The statement ends with exit 2 and names the time cap within about a second of it.</summary>
    /// <param name="pSql">The statement; a semicolon stands for a comma.</param>
    [Test]
    [TestCase('like', 'SELECT printf(''%.*c'';4000000;''a'') LIKE ''%''||printf(''%.*c'';20000;''a'')||''b''')]
    [TestCase('glob', 'SELECT printf(''%.*c'';4000000;''a'') GLOB ''*''||printf(''%.*c'';20000;''a'')||''b''')]
    procedure LongMatch_IsStopped(const pSql: string);
    /// <summary>A match that finishes within the cap answers as before.</summary>
    [Test] procedure ShortMatch_Answers;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  DLT.Process,
  DLT.T3s1.Common;

const
  CAP_MS  = 1000;
  LATE_MS = 8000; { the cap, the start of the process and a full machine; without the cap the match takes minutes }
  RUN_MS  = 300000;
  EXIT_NO_ANSWER = 2;

procedure TDLV290W42cSqlLikeTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290w42csql');
  FFx.Put('src\UOne.pas', 'unit UOne;'#10'interface'#10'implementation'#10'end.'#10);
  Assert.AreEqual(0, FFx.Index(FFx.P('src')).Code, 'indexed');
end;

procedure TDLV290W42cSqlLikeTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290W42cSqlLikeTest.LongMatch_IsStopped(const pSql: string);
begin
  var Watch: TStopwatch:= TStopwatch.StartNew;
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--query', pSql.Replace(';', ','), '--db', FFx.Db, '--timeout-ms', CAP_MS.ToString], FFx.Work, RUN_MS);
  var Took: Int64:= Watch.ElapsedMilliseconds;
  Assert.AreEqual(EXIT_NO_ANSWER, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdErr, 'time cap');
  Assert.IsTrue(Took < LATE_MS, Took.ToString + ' ms');
end;

procedure TDLV290W42cSqlLikeTest.ShortMatch_Answers;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--query', 'SELECT (''AbC'' LIKE ''a_c'') + 2 * (''abc'' GLOB ''a[b]*'') AS v',
    '--db', FFx.Db, '--timeout-ms', CAP_MS.ToString, '--json'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdErr);
  Assert.Contains(Ran.StdOut, '3');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290W42cSqlLikeTest);

end.