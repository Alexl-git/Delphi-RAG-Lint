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
    /// <summary>The command opens the database read only: a run ended at the cap leaves its bytes, writes no --output
    /// file, and the next statement answers.</summary>
    [Test] procedure Ended_LeavesNothingHalfWritten;
    /// <summary>Only the sql verb uses the unit that can end the process, only the CLI dispatch calls that verb, and only
    /// the one-shot program allows the end. MCP, serve, LSP and the index rules of lint-all reach none of it.</summary>
    [Test] procedure OnlyTheOneShotCommand_MayEndTheProcess;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  DLT.Paths,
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

procedure TDLV290W42cSqlLikeTest.Ended_LeavesNothingHalfWritten;
begin
  var Before: string:= THashSHA2.GetHashStringFromFile(FFx.Db);
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--query', 'SELECT printf(''%.*c'',4000000,''a'') LIKE ''%''||printf(''%.*c'',20000,''a'')||''b''',
    '--db', FFx.Db, '--timeout-ms', CAP_MS.ToString, '--output', FFx.P('out.txt')], FFx.Work, RUN_MS);
  Assert.AreEqual(EXIT_NO_ANSWER, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.IsFalse(TFile.Exists(FFx.P('out.txt')), 'an output file was left');
  Assert.AreEqual(Before, THashSHA2.GetHashStringFromFile(FFx.Db), 'the database changed');
  Ran:= TDLProcess.Run(TT3.Exe, ['sql', '--query', 'SELECT COUNT(*) FROM files', '--db', FFx.Db], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdErr);
end;

procedure TDLV290W42cSqlLikeTest.OnlyTheOneShotCommand_MayEndTheProcess;
var
  Deadline, Verb, Allows: string;
begin
  Deadline:= '';
  Verb    := '';
  Allows  := '';
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('src'), '*', TSearchOption.soAllDirectories) do
  begin
    if not (F.EndsWith('.pas', True) or F.EndsWith('.dpr', True) or F.EndsWith('.dpk', True)) then Continue;
    var Name: string:= ExtractFileName(F) + ' ';
    var Text: string:= TFile.ReadAllText(F, TEncoding.ANSI);
    if TRegEx.IsMatch(Text, ':=\s*TSqlDeadline\.Create\b') then Deadline:= Deadline + Name;
    if TRegEx.IsMatch(Text, '\bDoSql\s*\(\s*Args\b') then Verb:= Verb + Name;
    if TRegEx.IsMatch(Text, 'GSqlDeadlineMayEndProcess\s*:=\s*True') then Allows:= Allows + Name;
  end;
  Assert.AreEqual('DRagLint.CLI.Sql.pas ', Deadline);
  Assert.AreEqual('DRagLint.CLI.pas ', Verb);
  Assert.AreEqual('drag-lint.dpr ', Allows);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290W42cSqlLikeTest);

end.