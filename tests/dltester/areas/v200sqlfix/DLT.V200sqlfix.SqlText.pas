unit DLT.V200sqlfix.SqlText;

/// <summary>Two repairs of the SQL text rules: a comment between the parts of a string sum does not cut the SQL text, and
/// lint of a .sql file leaves out the rules that are OFF by default.</summary>
/// <remarks>The files are written by the test. The engine is spawned. Category v200sqlfix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The SQL text reader and lint of a .sql file.</summary>
  [TestFixture]
  [Category('v200sqlfix')]
  TDLV200SqlFixTest = class
  strict private
    FDir: string;
    function Lines(const pFile, pRule: string; const pArgs: array of string): string;
  public
    /// <summary>Writes the unit and the script to a scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The part after a comment is read, in one sum, in S := S + X and in a sum without a comment.</summary>
    [Test] procedure CommentInSum;
    /// <summary>A plain lint of a script reports the rules that are ON and not the LIKE rule, which is OFF.</summary>
    [Test] procedure ScriptDefaults;
    /// <summary>--enable and --rule still give the rule that is OFF.</summary>
    [Test] procedure ScriptOnRequest;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.WorkDir,
  DLT.Engine;

const
  F_UNIT = 'Sums.pas';
  F_SQL = 'Script.sql';
  F_CONFIG = 'empty.json';
  RULE_NULL = 'sql-null-comparison';
  RULE_LIKE = 'sql-like-leading-wildcard';
  UNIT_TEXT: array[0..18] of string = (
    'unit Sums;',
    'interface',
    'procedure Run(const ASql: string);',
    'implementation',
    'procedure Run(const ASql: string);',
    'var',
    '  S: string;',
    'begin',
    '  Run(''select A from T where B '' + // why',
    '    ''= null'');',            // line 10
    '  S:= ''select A from T where B '';',
    '  S:= S + { why }',
    '    ''= null'';',             // line 13
    '  Run(''select A from T where B '' +',
    '    ''= null'');',            // line 15
    '  Run(''select A from T where B '' + // = null',
    '    ''is null'');',
    'end;',
    'end.');
  SQL_TEXT: array[0..1] of string = (
    'select A from T where B = null;',
    'select A from T where B like ''%x'';');

procedure TDLV200SqlFixTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v200sqlfix');
  TFile.WriteAllText(TPath.Combine(FDir, F_UNIT), string.Join(sLineBreak, UNIT_TEXT), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, F_SQL), string.Join(sLineBreak, SQL_TEXT), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, F_CONFIG), '{}', TEncoding.ASCII);
end;

procedure TDLV200SqlFixTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The lines on which the rule reports, sorted as text. }
function TDLV200SqlFixTest.Lines(const pFile, pRule: string; const pArgs: array of string): string;
begin
  var LArgs: TArray<string>:= ['lint', TPath.Combine(FDir, pFile), '--json', '--config', TPath.Combine(FDir, F_CONFIG)];
  for var LArg: string in pArgs do LArgs:= LArgs + [LArg];
  var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsTrue(LRoot is TJSONArray, 'no JSON array; stderr: ' + R.StdErr);
    var LFound: TArray<string>:= nil;
    for var LItem: TJSONValue in TJSONArray(LRoot) do
      if LItem.GetValue<string>('rule') = pRule then LFound:= LFound + [LItem.GetValue<string>('start_line')];
    TArray.Sort<string>(LFound);
    Result:= string.Join(' ', LFound);
  finally
    LRoot.Free;
  end;
end;

procedure TDLV200SqlFixTest.CommentInSum;
begin
  Assert.AreEqual('10 13 15', Lines(F_UNIT, RULE_NULL, []));
end;

procedure TDLV200SqlFixTest.ScriptDefaults;
begin
  Assert.AreEqual('1', Lines(F_SQL, RULE_NULL, []), RULE_NULL + ' is ON');
  Assert.AreEqual('', Lines(F_SQL, RULE_LIKE, []), RULE_LIKE + ' is OFF');
end;

procedure TDLV200SqlFixTest.ScriptOnRequest;
begin
  Assert.AreEqual('2', Lines(F_SQL, RULE_LIKE, ['--enable', RULE_LIKE]), '--enable');
  Assert.AreEqual('2', Lines(F_SQL, RULE_LIKE, ['--rule', RULE_LIKE]), '--rule');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV200SqlFixTest);

end.