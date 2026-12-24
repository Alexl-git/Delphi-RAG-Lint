unit DLT.V260known26.JsonControl;

/// <summary>KNOWN26 item 1: a control character in the indexed source or in a query result is a \uXXXX escape in every
/// JSON answer, never a raw character (RFC 8259: a strict parser refuses the whole document).</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>JSON answers over a unit whose literal holds #31.</summary>
  [TestFixture]
  [Category('v260known26')]
  TDLTV260JsonControlTest = class
  private
    FDir: string;
    procedure CheckJson(const pArgs: TArray<string>);
    function Db: string;
  public
    /// <summary>Indexes one unit with a #31 inside a string literal.</summary>
    [SetupFixture] procedure Setup;
    /// <summary>sql --json: a value with #31.</summary>
    [Test] procedure Sql_Value;
    /// <summary>sql --json: a column name with #31.</summary>
    [Test] procedure Sql_ColumnName;
    /// <summary>sql --json --output: the file is as clean as stdout.</summary>
    [Test] procedure Sql_OutputFile;
    /// <summary>query --text --json: a literal with #31.</summary>
    [Test] procedure QueryText;
    /// <summary>Control: tab, line feed, quote and backslash keep their short escapes and the document its line breaks.</summary>
    [Test] procedure Sql_CommonEscapesUnchanged;
    /// <summary>Control: the text answer of sql is not JSON and keeps the character.</summary>
    [Test] procedure Sql_TextAnswerUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.V260known26.Common;

const
  UNIT_SEPARATOR = #31;
  ESCAPED = '\u001f';

{ The characters a JSON document may not hold raw: below U+0020, except the line breaks between its tokens. }
function RawControls(const pText: string): Integer;
begin
  Result:= 0;
  for var C: Char in pText do
    if (C < ' ') and (C <> #13) and (C <> #10) then Inc(Result);
end;

procedure TDLTV260JsonControlTest.Setup;
begin
  FDir:= TDLWorkDir.New('v260kjson');
  WriteSource(TPath.Combine(FDir, 'src\Ctl.pas'), UnitText('Ctl', '  WriteLn(''alpha' + UNIT_SEPARATOR + 'beta phrase'');' + CRLF));
  EngineExits(0, FDir, ['index', TPath.Combine(FDir, 'src'), '--db', Db]);
end;

function TDLTV260JsonControlTest.Db: string;
begin
  Result:= TPath.Combine(FDir, 'ctl.sqlite');
end;

procedure TDLTV260JsonControlTest.CheckJson(const pArgs: TArray<string>);  // dl:ok method-order@48bf -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  var Answer: string:= EngineExits(0, FDir, pArgs + ['--db', Db, '--json']).StdOut;
  Assert.Contains(Answer, ESCAPED, 'the character is escaped');
  Assert.AreEqual(0, RawControls(Answer), 'no raw control character: ' + Answer);
end;

procedure TDLTV260JsonControlTest.Sql_Value;
begin
  CheckJson(['sql', '--query', 'SELECT ''a'' || char(31) || ''b'' AS v']);
end;

procedure TDLTV260JsonControlTest.Sql_ColumnName;
begin
  CheckJson(['sql', '--query', 'SELECT 1 AS [a' + UNIT_SEPARATOR + 'b]']);
end;

procedure TDLTV260JsonControlTest.Sql_OutputFile;
begin
  var Target: string:= TPath.Combine(FDir, 'answer.json');
  EngineExits(0, FDir, ['sql', '--query', 'SELECT ''a'' || char(31) || ''b'' AS v', '--db', Db, '--json', '--output', Target]);
  var Answer: string:= TFile.ReadAllText(Target);
  Assert.Contains(Answer, ESCAPED);
  Assert.AreEqual(0, RawControls(Answer), 'no raw control character: ' + Answer);
end;

procedure TDLTV260JsonControlTest.QueryText;
begin
  CheckJson(['query', '--text', 'phrase']);
end;

procedure TDLTV260JsonControlTest.Sql_CommonEscapesUnchanged;
begin
  var Answer: string:= EngineExits(0, FDir, ['sql', '--query',
    'SELECT ''a'' || char(9) || ''b'' || char(10) || ''c'' || char(34) || ''d'' || char(92) || ''e'' AS v', '--db', Db, '--json']).StdOut;
  Assert.Contains(Answer, '"a\tb\nc\"d\\e"');
  Assert.Contains(Answer, '{' + CRLF + '  "schema"', 'the document is still pretty-printed');
end;

procedure TDLTV260JsonControlTest.Sql_TextAnswerUnchanged;
begin
  var Answer: string:= EngineExits(0, FDir, ['sql', '--query', 'SELECT ''a'' || char(31) || ''b'' AS v', '--db', Db]).StdOut;
  Assert.Contains(Answer, 'a' + UNIT_SEPARATOR + 'b');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260JsonControlTest);

end.