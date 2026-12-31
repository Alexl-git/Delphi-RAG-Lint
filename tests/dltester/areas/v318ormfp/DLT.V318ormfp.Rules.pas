unit DLT.V318ormfp.Rules;

/// <summary>2.18 ORMFP318: findings of ORM3 and its Loader, rebuilt in the project tests\lint-project\ormfp.</summary>
/// <remarks>A line marked // HIT rule must be reported by that rule; no rule of the marks may report another line. The folder src is the
/// project, with two units of the RTL in it as at ORM3, the folder lib its library. Category v318ormfp.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines and texts of the repaired rules.</summary>
  [TestFixture]
  [Category('v318ormfp')]
  TDLTV318OrmFpRulesTest = class
  strict private
    FWork : string;
    FFound: TArray<string>;
    FRules: TArray<string>;
    FJson : string;
    function Lint(const pArgs: TArray<string>): string;
    function MessageAt(const pUnit, pText, pRule: string): string;
  public
    /// <summary>Copies the project, indexes library and project and runs lint-all with every rule that a mark names.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all reports the marked lines of the unit and no other.</summary>
    /// <param name="pUnit">The unit: uPast has indexes behind the last element, uStreams narrow casts of a count, uFrames a tested rest, uPdf a file that
    /// is no text, uSql values, names and pieces, uTrans transactions of the caller, uAssign a copy to itself.</param>
    [Test]
    [TestCase('past the end', 'uPast')]
    [TestCase('streams', 'uStreams')]
    [TestCase('frames', 'uFrames')]
    [TestCase('pdf', 'uPdf')]
    [TestCase('sql', 'uSql')]
    [TestCase('transactions', 'uTrans')]
    [TestCase('assign', 'uAssign')]
    procedure MarkedLinesOnly(const pUnit: string);
    /// <summary>lint of the one file with the index agrees, for rules that need no other file.</summary>
    /// <param name="pUnit">The unit.</param>
    [Test]
    [TestCase('past the end', 'uPast')]
    [TestCase('frames', 'uFrames')]
    procedure OneFileAgrees(const pUnit: string);
    /// <summary>doc-drift accepts an exception that a unit of the RTL in the project index raises, and no other.</summary>
    [Test] procedure ExceptionsOfTheRtl;
    /// <summary>The advice fits what the %s stands for: a value is bound, a name comes from a list, a piece is built from constants.</summary>
    /// <param name="pStatement">Text on the line of the statement.</param>
    /// <param name="pAdvice">Text of the finding.</param>
    [Test]
    [TestCase('name', 'SELECT 1 FROM %s WHERE %s = :KEYVAL,cannot stand for a name')]
    [TestCase('list', 'INSERT INTO,piece of SQL')]
    [TestCase('condition', 'WHERE NOT,piece of SQL')]
    [TestCase('value', 'WHERE NAME = ''''%s'''',bind it as a parameter')]
    [TestCase('value by number', '%1:s = %0:s,bind it as a parameter')]
    [TestCase('limit', 'BETWEEN 1 AND,bind it as a parameter')]
    [TestCase('block', 'EXECUTE BLOCK,piece of SQL')]
    [TestCase('begin of a text', 'NAME LIKE,bind it as a parameter')]
    procedure AdviceForSql(const pStatement, pAdvice: string);
    /// <summary>The finding about a parameter without a description says who left the tag empty.</summary>
    [Test] procedure WhoLeftTheTagEmpty;
    /// <summary>A run without self-assignment keeps the finding of with-hides-outer-symbol.</summary>
    [Test] procedure HiddenNameAlone;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Generics.Collections, System.RegularExpressions, System.StrUtils,
  DLT.Engine, DLT.Paths, DLT.WorkDir;

const
  AREA = 'v318ormfp';
  FIXTURE = 'tests\lint-project\ormfp';
  R_DRIFT = 'doc-drift';
  R_NO_TEXT = 'doc-param-no-description';
  R_SQL = 'sql-injection-format';
  R_HIDES = 'with-hides-outer-symbol';
  UNITS: array[0..6] of string = ('uPast', 'uStreams', 'uFrames', 'uPdf', 'uSql', 'uTrans', 'uAssign');

function SourceOf(const pUnit: string): TArray<string>;
begin
  Result:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\src\' + pUnit + '.pas'));
end;

{ The marks of one unit as `unit:line rule`, sorted. }
function MarksOf(const pUnit: string): TArray<string>;
begin
  Result:= nil;
  var Text: TArray<string>:= SourceOf(pUnit);
  var Marker: TRegEx:= TRegEx.Create('// HIT ([\w\-, ]+)$');
  for var I: Integer:= 0 to High(Text) do
  begin
    var Mark: TMatch:= Marker.Match(Text[I]);
    if not Mark.Success then Continue;
    for var Rule: string in Mark.Groups[1].Value.Split([',']) do Result:= Result + [Format('%s:%.4d %s', [pUnit, I + 1, Trim(Rule)])];
  end;
  TArray.Sort<string>(Result);
end;

{ Calls pVisit with unit, line, rule and message of each finding. }
procedure EachFinding(const pJson: string; const pVisit: TProc<string, Integer, string, string>);
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson);
    for var Finding: TJSONValue in TJSONArray(Doc) do
      pVisit(TPath.GetFileNameWithoutExtension(Finding.GetValue<string>('file_path', '')), Finding.GetValue<Integer>('start_line', 0),
        Finding.GetValue<string>('rule', ''), Finding.GetValue<string>('message', ''));
  finally
    Doc.Free;
  end;
end;

{ The findings of pRules in a --json answer, in the form of MarksOf, each once, sorted. }
function FindingsIn(const pJson: string; const pRules: TArray<string>): TArray<string>;
begin
  var Lines: TArray<string>:= nil;
  EachFinding(pJson,
    procedure(pUnit: string; pLine: Integer; pRule, pText: string)
    begin
      var Line: string:= Format('%s:%.4d %s', [pUnit, pLine, pRule]);
      if MatchStr(pRule, pRules) and not MatchStr(Line, Lines) then Lines:= Lines + [Line];
    end);
  TArray.Sort<string>(Lines);
  Result:= Lines;
end;

function OfUnit(const pLines: TArray<string>; const pUnit: string): string;
begin
  Result:= '';
  for var Line: string in pLines do
    if Line.StartsWith(pUnit + ':') then Result:= Result + Line + sLineBreak;
end;

function TDLTV318OrmFpRulesTest.Lint(const pArgs: TArray<string>): string;
begin
  Result:= TDLEngine.Run(pArgs + ['--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--library-db', TPath.Combine(FWork, 'lib.sqlite'), '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
end;

procedure TDLTV318OrmFpRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'p'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'p\lib'), '--db', TPath.Combine(FWork, 'lib.sqlite'), '--library-db', 'none'], FWork);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'p\src'), '--db', TPath.Combine(FWork, 'm.sqlite'), '--library-db', TPath.Combine(FWork, 'lib.sqlite')], FWork);
  FRules:= nil;
  for var Name: string in UNITS do
    for var Mark: string in MarksOf(Name) do
      if not MatchStr(Mark.Split([' '])[1], FRules) then FRules:= FRules + [Mark.Split([' '])[1]];
  FJson:= Lint(['lint-all', '--quiet', '--enable', string.Join(',', FRules + [R_DRIFT, R_NO_TEXT])]);
  FFound:= FindingsIn(FJson, FRules);
end;

procedure TDLTV318OrmFpRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The text of the finding of pRule on the line that holds pText, '' without one. }
function TDLTV318OrmFpRulesTest.MessageAt(const pUnit, pText, pRule: string): string;
begin
  var Text: TArray<string>:= SourceOf(pUnit);
  var Found: string:= '';
  EachFinding(FJson,
    procedure(pName: string; pLine: Integer; pId, pMessage: string)
    begin
      if SameText(pName, pUnit) and (pId = pRule) and Text[pLine - 1].Contains(pText) then Found:= pMessage;
    end);
  Result:= Found;
end;

// positive-control: every unit has marked lines, true findings of the same rules
procedure TDLTV318OrmFpRulesTest.MarkedLinesOnly(const pUnit: string);
begin
  var Marks: string:= OfUnit(MarksOf(pUnit), pUnit);
  Assert.AreNotEqual('', Marks, 'the unit has marks');
  Assert.AreEqual(Marks, OfUnit(FFound, pUnit));
end;

// positive-control: both units have marked lines
procedure TDLTV318OrmFpRulesTest.OneFileAgrees(const pUnit: string);
begin
  var Json: string:= Lint(['lint', TPath.Combine(FWork, 'p\src\' + pUnit + '.pas'), '--enable', string.Join(',', FRules)]);
  Assert.AreEqual(OfUnit(MarksOf(pUnit), pUnit), OfUnit(FindingsIn(Json, FRules), pUnit));
end;

// positive-control: EConvertError is raised by nothing and reported
procedure TDLTV318OrmFpRulesTest.ExceptionsOfTheRtl;
begin
  var Texts: TArray<string>:= nil;
  EachFinding(FJson,
    procedure(pUnit: string; pLine: Integer; pRule, pText: string)
    begin
      if (pUnit = 'uDocs') and (pRule = R_DRIFT) then Texts:= Texts + [pText];
    end);
  Assert.AreEqual<Integer>(1, Length(Texts), string.Join(sLineBreak, Texts));
  Assert.Contains(Texts[0], 'EConvertError');
end;

procedure TDLTV318OrmFpRulesTest.AdviceForSql(const pStatement, pAdvice: string);
begin
  Assert.Contains(MessageAt('uSql', pStatement, R_SQL), pAdvice);
end;

// positive-control: the tag of pMine was left empty by its author and has the old text
procedure TDLTV318OrmFpRulesTest.WhoLeftTheTagEmpty;
begin
  var ByAuthor: string:= '';
  var ByEngine: string:= '';
  EachFinding(FJson,
    procedure(pUnit: string; pLine: Integer; pRule, pText: string)
    begin
      if (pUnit <> 'uDocs') or (pRule <> R_NO_TEXT) then Exit;
      if pText.Contains('"pMine"') then ByAuthor:= pText;
      if pText.Contains('"pAny"') then ByEngine:= pText;
    end);
  Assert.Contains(ByAuthor, 'has a <param> tag but no description');
  Assert.Contains(ByEngine, 'document wrote this tag and left it empty');
end;

procedure TDLTV318OrmFpRulesTest.HiddenNameAlone;
const
  BOTH_ROUTINES = 2;
begin
  var Lines: TArray<string>:= FindingsIn(Lint(['lint-all', '--quiet', '--rule', R_HIDES]), [R_HIDES]);
  Assert.AreEqual<Integer>(BOTH_ROUTINES, Length(Lines), string.Join(' ', Lines));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318OrmFpRulesTest);

end.
