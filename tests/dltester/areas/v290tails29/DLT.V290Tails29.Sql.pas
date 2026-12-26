unit DLT.V290Tails29.Sql;

/// <summary>2.9: `drag-lint sql --timeout-ms` also stops one long call of instr, replace or trim, and their answers are unchanged.</summary>
/// <remarks>Category v290tails29.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One small index, asked with statements that spend their time inside one function.</summary>
  [TestFixture]
  [Category('v290tails29')]
  TDLV290TailsSqlTest = class
  private
    FFx: TC4Fx;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The statement ends with exit 2 and names the time cap, long before the function would be done.</summary>
    /// <param name="pSql">The statement; a semicolon stands for a comma.</param>
    [Test]
    [TestCase('instr', 'SELECT instr(hex(zeroblob(4000000));hex(zeroblob(2000000))||''1'')')]
    [TestCase('trim', 'SELECT trim(printf(''%.*c'';4000000;''a'');printf(''%.*c'';400000;''b'')||''a'')')]
    procedure LongCall_IsStopped(const pSql: string);
    /// <summary>The answers of the five functions.</summary>
    /// <param name="pSql">The expression; a semicolon stands for a comma.</param>
    /// <param name="pWant">Its value.</param>
    [Test]
    [TestCase('instr', 'instr(''abcabc'';''ca''),3')]
    [TestCase('instr, none', 'instr(''abc'';''x''),0')]
    [TestCase('replace', 'replace(''a.b.c'';''.'';''--''),a--b--c')]
    [TestCase('trim', 'trim(''  a b  '')||''|'',a b|')]
    [TestCase('ltrim', 'ltrim(''xxaxx'';''x''),axx')]
    [TestCase('rtrim', 'rtrim(''xxaxx'';''x''),xxa')]
    procedure Answers(const pSql, pWant: string);
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  DLT.Process,
  DLT.T3s1.Common;

const
  CAP_MS  = 600;
  LATE_MS = 40000; { generous: the machine may be full; without the cap the calls take minutes }
  RUN_MS  = 300000;
  EXIT_NO_ANSWER = 2;

procedure TDLV290TailsSqlTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290tailssql');
  FFx.Put('src\UOne.pas', 'unit UOne;'#10'interface'#10'implementation'#10'end.'#10);
  Assert.AreEqual(0, FFx.Index(FFx.P('src')).Code, 'indexed');
end;

procedure TDLV290TailsSqlTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290TailsSqlTest.LongCall_IsStopped(const pSql: string);
begin
  var Watch: TStopwatch:= TStopwatch.StartNew;
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--query', pSql.Replace(';', ','), '--db', FFx.Db, '--timeout-ms', CAP_MS.ToString], FFx.Work, RUN_MS);
  Assert.AreEqual(EXIT_NO_ANSWER, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdErr, 'time cap');
  Assert.IsTrue(Watch.ElapsedMilliseconds < LATE_MS, Watch.ElapsedMilliseconds.ToString + ' ms');
end;

procedure TDLV290TailsSqlTest.Answers(const pSql, pWant: string);
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--query', 'SELECT ' + pSql.Replace(';', ',') + ' AS v', '--db', FFx.Db, '--json'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdErr);
  Assert.IsTrue(Ran.StdOut.Contains('"' + pWant + '"') or Ran.StdOut.Contains(' ' + pWant + #13) or Ran.StdOut.Contains(' ' + pWant + #10), Ran.StdOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290TailsSqlTest);

end.