unit DLT.V313index.Numbers;

/// <summary>query --text finds a number that is an argument of a call.</summary>
/// <remarks>Before 2.13 the search read strings and comments only: BindTCP(8080) was in the index and no search showed it.
/// Category v313index.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V313index.CommonUQ;

type
  /// <summary>One unit with numbers in calls, in a string, in a comment and in an assignment.</summary>
  [TestFixture]
  [Category('v313index')]
  TNumbersTest = class(TIndexUQTest)
  strict private
    function Found(const pArgs: TArray<string>): string;
  public
    /// <summary>Writes and indexes the unit.</summary>
    [Setup] procedure Setup; override;
    /// <summary>The number argument is a row of its own: place, source, kind, text and the routine.</summary>
    [Test] procedure Argument_IsFound;
    /// <summary>The way the number is written: hexadecimal in another case, a sign, a fraction, digits in groups.</summary>
    /// <param name="pNumber">What is asked.</param>
    /// <param name="pLine">The only line of a number row.</param>
    [Test]
    [TestCase('Hex', '$ff00,11')]
    [TestCase('Sign', '-17,12')]
    [TestCase('Fraction', '2.5,13')]
    [TestCase('Groups', '1_000,14')]
    procedure Written_AsInTheSource(const pNumber, pLine: string);
    /// <summary>--source number and --kind number keep the numbers; --source pas and --kind literal leave them out.</summary>
    /// <param name="pSwitch">The switch.</param>
    /// <param name="pValue">Its value.</param>
    /// <param name="pWant">The sources found, sorted as they come.</param>
    [Test]
    [TestCase('SourceNumber', '--source,number,number')]
    [TestCase('KindNumber', '--kind,number,number')]
    [TestCase('SourcePas', '--source,pas,pas;pas')]
    [TestCase('KindLiteral', '--kind,literal,pas')]
    procedure Switches_Narrow(const pSwitch, pValue, pWant: string);
    /// <summary>A part of a number is found with --substring only.</summary>
    [Test] procedure Part_NeedsSubstring;
    /// <summary>The exact answer comes before texts that only hold the number, so a small --limit shows it.</summary>
    [Test] procedure Limit_KeepsTheNumber;
    /// <summary>Known limit, told in the help: a number in an assignment is not stored.</summary>
    [Test] procedure Assignment_IsNotFound;
    /// <summary>Control: a word is searched as before.</summary>
    [Test] procedure Word_AsBefore;
  end;

implementation

uses
  System.JSON,
  System.SysUtils,
  DLT.Engine,
  DLT.Json;

const
  NET_UNIT = 'unit uNet;|interface|procedure Go;|implementation|procedure Bind(const pPort: Integer); begin end;|procedure Rate(const pRate: Double); begin end;|' +
    'procedure Go;|begin|  Bind(8080); // port 8080 is open|  Rate(3);|  Bind($FF00);|  Bind(-17);|  Rate(2.5);|  Bind(1_000);|' +
    '  Writeln(''on 8080 now'');|  ExitCode:= 4711;|end;|end.';

procedure TNumbersTest.Setup;
begin
  inherited Setup;
  Write('src\uNet.pas', NET_UNIT);
  Index;
end;

{ source:line of every row, joined by ";" }
function TNumbersTest.Found(const pArgs: TArray<string>): string;
begin
  var Args: TArray<string>:= ['query', '--db', Path('idx.sqlite'), '--json', '--text'];
  Args:= Args + pArgs;
  var Answer: TDLRunResult:= Run(Args);
  Result:= '';
  var Rows: TJSONArray:= TDLJson.RequireArray(Answer.StdOut, 'query --text');
  try
    for var Row: TJSONValue in Rows do
      Result:= Result + (if Result = '' then '' else ';') + Row.GetValue<string>('source') + ':' + Row.GetValue<string>('start_line');
    Assert.AreEqual(Rows.Count > 0, Answer.ExitCode = 0, 'exit code');
  finally
    Rows.Free;
  end;
end;

procedure TNumbersTest.Argument_IsFound;
begin
  var Answer: TDLRunResult:= Run(['query', '--db', Path('idx.sqlite'), '--text', '8080', '--source', 'number']);
  Assert.Contains(Answer.StdOut, 'uNet.pas:9:8  [number/number]  8080  -> uNet.Go');
  Assert.AreEqual('number:9;pas:15;pas:9', Found(['8080']));
end;

procedure TNumbersTest.Written_AsInTheSource(const pNumber, pLine: string);
begin
  Assert.AreEqual('number:' + pLine, Found([pNumber, '--source', 'number']));
end;

procedure TNumbersTest.Switches_Narrow(const pSwitch, pValue, pWant: string);
begin
  var Sources: TArray<string>:= nil;
  for var Row: string in Found(['8080', pSwitch, pValue]).Split([';']) do
    Sources:= Sources + [Row.Split([':'])[0]];
  Assert.AreEqual(pWant, string.Join(';', Sources));
end;

procedure TNumbersTest.Part_NeedsSubstring;
begin
  Assert.AreEqual('', Found(['808', '--source', 'number']));
  Assert.AreEqual('number:9', Found(['808', '--substring', '--source', 'number']));
end;

procedure TNumbersTest.Limit_KeepsTheNumber;
begin
  Assert.AreEqual('number:9', Found(['8080', '--limit', '1']));
end;

procedure TNumbersTest.Assignment_IsNotFound;
begin
  Assert.AreEqual('', Found(['4711']));
end;

procedure TNumbersTest.Word_AsBefore;
begin
  Assert.AreEqual('pas:9', Found(['open']));
end;

initialization
  TDUnitX.RegisterTestFixture(TNumbersTest);

end.
