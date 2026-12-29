unit DLT.V312tails.SmallRules;

/// <summary>Rules that named good code: a semicolon in a string or a comment is no end of a statement.</summary>
/// <remarks>The units are written by the test, no index. Category v312tails.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test for each rule.</summary>
  [TestFixture]
  [Category('v312tails')]
  TDLTV312tailsSmallRulesTest = class
  strict private
    FWork: string;
    function LintProject(const pRule: string): string;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>multiple-statements-per-line on one line of code.</summary>
    /// <param name="pLine">The line.</param>
    /// <param name="pFound">Is it reported?</param>
    [Test]
    [TestCase('InlineIf', '  D.AddOrSetValue(N, if D.TryGetValue(N, O) then O + '';'' + Trim(L) else Trim(L));|False', '|')]
    [TestCase('CommentInArguments', '  Foo(Bar(A) { one; two }, Baz(B));|False', '|')]
    [TestCase('OldComment', '  Foo(Bar(A) (* one; two *), Baz(B));|False', '|')]
    [TestCase('TwoAssignments', '  A:= 1; B:= 2;|True', '|')]
    [TestCase('CommentBetween', '  Foo(A) { it''s one }; Foo(B);|True', '|')]
    [TestCase('OldCommentBetween', '  Foo(A) (* ;'' *); Foo(B);|True', '|')]
    procedure MultipleStatements(const pLine: string; pFound: Boolean);
    /// <summary>One script that another program holds: the rules go on with the others, and no key is called missing.</summary>
    [Test] procedure LockedScript_CostsOnlyItself;
    /// <summary>Assigned takes no function (E2036): is-always-true writes the comparison with nil there, nil-comparison leaves the line. A field and
    /// a property get Assigned, which is the control.</summary>
    [Test] procedure Assigned_NeverAroundAFunction;
    /// <summary>contains-before-remove reads the key once instead of twice: written as certain for a variable, a parameter, a field and a literal,
    /// not for a property, whose getter may do something.</summary>
    [Test] procedure Remove_PropertyKeyIsNotCertain;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLTV312tailsSmallRulesTest.Setup;
begin
  FWork:= TDLWorkDir.New('v312tails');
end;

procedure TDLTV312tailsSmallRulesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV312tailsSmallRulesTest.MultipleStatements(const pLine: string; pFound: Boolean);
begin
  var Path:= TPath.Combine(FWork, 'uLine.pas');
  TFile.WriteAllText(Path, string.Join(#13#10, ['unit uLine;', 'interface', 'implementation', 'uses System.Generics.Collections, System.SysUtils;',
    'procedure P(D: TDictionary<string, string>; const N, L: string);', 'var', '  O: string;', '  A, B: Integer;', 'begin', pLine, 'end;', 'end.', '']), TEncoding.ASCII);
  var Said:= TDLEngine.Run(['lint', Path, '--rule', 'multiple-statements-per-line', '--library-db', 'none'], FWork).StdOut;
  Assert.AreEqual(pFound, Said.Contains('uLine.pas:10:'), Said);
end;

function TDLTV312tailsSmallRulesTest.LintProject(const pRule: string): string;
begin
  Result:= TDLEngine.Run(['lint-all', '--db', TPath.Combine(FWork, 'p.sqlite'), '--rule', pRule, '--library-db', 'none'], FWork).Both;
end;

procedure TDLTV312tailsSmallRulesTest.LockedScript_CostsOnlyItself;
const
  JOIN_RULE = 'sql-join-without-condition';
  KEY_RULE = 'sql-table-without-primary-key';
  KEY_SCRIPT = 'aaa.sql';
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'uOne.pas'), 'unit uOne;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, KEY_SCRIPT), 'COMMIT;'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'zzz.sql'), 'CREATE TABLE ONE (ID INTEGER NOT NULL);'#13#10'SELECT A.ID, B.ID FROM ONE A, TWO B;'#13#10, TEncoding.ASCII);  // dl:ok sql-join-without-condition@2bc0,sql-table-without-primary-key@2bc0 -- the fixture is the fault itself
  TDLEngine.Run(['index', FWork, '--db', TPath.Combine(FWork, 'p.sqlite'), '--library-db', 'none'], FWork);
  Assert.Contains(LintProject(KEY_RULE), 'zzz.sql:1:', 'control: both read');
  var Held:= TFileStream.Create(TPath.Combine(FWork, KEY_SCRIPT), fmOpenReadWrite or fmShareExclusive);
  try
    var Said:= LintProject(JOIN_RULE);
    Assert.Contains(Said, 'zzz.sql:2:');
    Assert.Contains(Said, KEY_SCRIPT, 'the file that was not read is named');
    Assert.DoesNotContain(LintProject(KEY_RULE), 'zzz.sql:1:', 'the key can stand in the script that was not read');
  finally
    Held.Free;
  end;
end;

procedure TDLTV312tailsSmallRulesTest.Assigned_NeverAroundAFunction;
const
  ALWAYS_RULE = 'is-always-true';
  NIL_RULE = 'nil-comparison';
begin
  var Path:= TPath.Combine(FWork, 'uCall.pas');
  var Db:= TPath.Combine(FWork, 'call.sqlite');
  TFile.WriteAllText(Path, string.Join(#13#10, ['unit uCall;', 'interface', 'type', '  TThing = class', '  end;', '  THolder = class', '  private',
    '    FThing: TThing;', '    function GetThing: TThing;', '  public', '    function Next: TThing;', '    function Find(I: Integer): TThing;',
    '    procedure Go(Other: THolder);', '    property Thing: TThing read GetThing;', '  end;', 'implementation',
    'function THolder.GetThing: TThing;', 'begin', '  Result:= FThing;', 'end;', 'function THolder.Next: TThing;', 'begin', '  Result:= FThing;', 'end;',
    'function THolder.Find(I: Integer): TThing;', 'begin', '  Result:= FThing;', 'end;', 'procedure THolder.Go(Other: THolder);', 'begin',
    '  if Next is TThing then Exit;', '  if Other.Next is TThing then Exit;', '  if FThing is TThing then Exit;', '  if Thing is TThing then Exit;',
    '  if Other.Next <> nil then Exit;', '  if Other.Find(1) = nil then Exit;', '  if Other.Thing <> nil then Exit;', 'end;', 'end.', '']), TEncoding.ASCII);
  TDLEngine.Run(['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  for var Rule in [NIL_RULE, ALWAYS_RULE] do
    TDLEngine.Run(['lint', Path, '--db', Db, '--rule', Rule, '--fix', '--fix-rule', Rule, '--apply', '--no-compile-gate', '--library-db', 'none'], FWork);
  var Text:= TFile.ReadAllText(Path);
  Assert.Contains(Text, '  if (Next <> nil) then Exit;');
  Assert.Contains(Text, '  if (Other.Next <> nil) then Exit;');
  Assert.Contains(Text, '  if Assigned(FThing) then Exit;', 'control: a field');
  Assert.Contains(Text, '  if Assigned(Thing) then Exit;', 'control: a property');
  Assert.Contains(Text, '  if Other.Next <> nil then Exit;');
  Assert.Contains(Text, '  if Other.Find(1) = nil then Exit;');
  Assert.Contains(Text, '  if Assigned(Other.Thing) then Exit;', 'control: the property of another object');
end;
procedure TDLTV312tailsSmallRulesTest.Remove_PropertyKeyIsNotCertain;
const
  RULE = 'contains-before-remove';
begin
  var Path:= TPath.Combine(FWork, 'uKey.pas');
  var Db:= TPath.Combine(FWork, 'key.sqlite');
  TFile.WriteAllText(Path, string.Join(#13#10, ['unit uKey;', 'interface', 'uses', '  System.Generics.Collections;', 'type', '  TBox = class',
    '  private', '    FN: Integer;', '    function GetNumber: Integer;', '    procedure Go(D: TDictionary<Integer, Integer>; X: Integer);',
    '    property Number: Integer read GetNumber;', '  end;', 'implementation', 'function TBox.GetNumber: Integer;', 'begin', '  Inc(FN);',
    '  Result:= FN;', 'end;', 'procedure TBox.Go(D: TDictionary<Integer, Integer>; X: Integer);', 'var', '  L: Integer;', 'begin', '  L:= X;',
    '  if D.ContainsKey(Number) then D.Remove(Number);', '  if D.ContainsKey(X) then D.Remove(X);', '  if D.ContainsKey(L) then D.Remove(L);',
    '  if D.ContainsKey(FN) then D.Remove(FN);', '  if D.ContainsKey(7) then D.Remove(7);', 'end;', 'end.', '']), TEncoding.ASCII);
  TDLEngine.Run(['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  TDLEngine.Run(['lint', Path, '--db', Db, '--rule', RULE, '--enable', RULE, '--fix', '--apply', '--no-compile-gate', '--library-db', 'none'], FWork);
  var Text:= TFile.ReadAllText(Path);
  Assert.Contains(Text, '  if D.ContainsKey(Number) then D.Remove(Number);');
  for var Key in ['X', 'L', 'FN', '7'] do Assert.Contains(Text, #10'  D.Remove(' + Key + ');', 'control');
end;
initialization
  TDUnitX.RegisterTestFixture(TDLTV312tailsSmallRulesTest);

end.
