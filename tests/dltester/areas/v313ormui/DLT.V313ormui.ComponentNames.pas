unit DLT.V313ormui.ComponentNames;

/// <summary>Names of components in strings: the rule findcomponent-name-not-on-form on tests\lint-project\findcomp, and what the commands say
/// about a component that only a string names, on tests\lint-project\stringnames.</summary>
/// <remarks>In findcomp a name that starts with Hit is on no form and one that starts with Ok must stay silent. Category v313ormui.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The rule.</summary>
  [TestFixture]
  [Category('v313ormui')]
  TDLTV313ComponentNamesTest = class
  strict private
    FWork: string;
    FFound: string;
    function LintAll(const pMore: TArray<string>): string;
  public
    /// <summary>Indexes the project once and runs the rule, without a library index.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>Each name that no form has is reported once, at the literal, and nothing else is.</summary>
    /// <remarks>Silent: a component of the form, its ancestor, a descendant or a frame; a component made in code with that name, with a name in
    /// parts, or by a routine that gets the name; the name of an owned form; a computed name; another owner; `with`; an unknown ancestor; an own
    /// FindComponent; a name that is looked up here and then in the owner.</remarks>
    [Test]
    procedure NamesThatNoFormHas;
    /// <summary>The message names the component, the form, and for a constant the place of the call.</summary>
    [Test]
    [TestCase('Literal', 'No component "HitPlain" on TMainForm (uMain.dfm): FindComponent returns nil.', '|')]
    [TestCase('Element', 'No component "HitDeletedBevel" on TMainForm (uMain.dfm): FindComponent returns nil for this value of Bevels, see uMain.pas line 98.', '|')]
    [TestCase('Frame', 'No component "HitInPart" on TPart (uPart.dfm)', '|')]
    procedure Messages(const pText: string);
    /// <summary>The rule is OFF: without --enable it says nothing.</summary>
    [Test]
    procedure OffByDefault;
  end;

  /// <summary>The commands.</summary>
  [TestFixture]
  [Category('v313ormui')]
  TDLTV313NamedInStringsTest = class
  strict private
    FWork: string;
    function Db: string;
    function Ask(const pArguments: TArray<string>; pExpectedExit: Integer): string;
  public
    /// <summary>Indexes the project and a small library.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>`usages`, `find-callers`, `find-callers --resolved` and `impact` count the two strings and give their places; for the component that
    /// stands only in a comment they say nothing about strings.</summary>
    [Test]
    [TestCase('Usages', 'usages|--name|0', '|')]
    [TestCase('ReadersWriters', 'usages --rw|--name|0', '|')]
    [TestCase('Callers', 'query find-callers|--name|1', '|')]
    [TestCase('Resolved', 'query find-callers --resolved|--name|1', '|')]
    [TestCase('Impact', 'impact|--qname|1', '|')]
    procedure Shows(const pVerb, pNameSwitch: string; pExitOfIdle: Integer);
    /// <summary>The JSON of `usages` and `find-callers` has the places; --calls-only leaves them out.</summary>
    [Test]
    procedure Json;
    /// <summary>`safe-delete` refuses the component that a string names, says where, and changes nothing; the other one can go.</summary>
    [Test]
    procedure SafeDelete;
    /// <summary>`find-deadcode` leaves it out, as a field and as a component.</summary>
    [Test]
    [TestCase('Field', 'field')]
    [TestCase('Component', 'component')]
    procedure DeadCode(const pKind: string);
    /// <summary>The rules for unused components report the other one only, on a form and on a data module.</summary>
    [Test]
    [TestCase('Form', 'dfm-component-unused,IdleQuiet: TQuiet,NamedQuiet')]
    [TestCase('DataModule', 'datamodule-component-unused,LeftTable,AskedTable')]
    procedure UnusedComponentRules(const pRule, pReported, pSilent: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v313ormui';
  // positive-control: findcomponent-name-not-on-form
  RULE = 'findcomponent-name-not-on-form';
  NAMED = 'uHolder.THolderForm.NamedQuiet';
  IDLE = 'uHolder.THolderForm.IdleQuiet';
  SHOWN = 300;

{ ---------- TDLTV313ComponentNamesTest ---------- }

function TDLTV313ComponentNamesTest.LintAll(const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, 'app.sqlite'), '--json', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir',
    TDLPaths.Repo('rules'), '--library-db', 'none'];
  Result:= TDLEngine.Run(Arguments + pMore, FWork).StdOut;
end;

procedure TDLTV313ComponentNamesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\findcomp'), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'app.sqlite')], FWork);
  FFound:= LintAll(['--enable', RULE]);
end;

procedure TDLTV313ComponentNamesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `unit.name` of each finding of the rule, sorted: the text in quotes at its place. }
function NamesAt(const pJson: string): string;
begin
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  var Literal:= TRegEx.Create('^''(\w+)''');
  var Names:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN));
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('rule', '') = RULE then
      begin
        var Path:= Item.GetValue<string>('file_path', '');
        var Line:= TFile.ReadAllLines(Path)[Item.GetValue<Integer>('start_line', 0) - 1];
        var Text:= Literal.Match(Line.Substring(Item.GetValue<Integer>('start_col', 0) - 1));
        Assert.IsTrue(Text.Success, 'the finding stands at a literal: ' + Line);
        Names.Add(TPath.GetFileNameWithoutExtension(Path) + '.' + Text.Groups[1].Value);
      end;
    Names.Sort;
    Result:= string.Join(' ', Names.ToArray);
  finally
    Names.Free;
    Doc.Free;
  end;
end;

procedure TDLTV313ComponentNamesTest.NamesThatNoFormHas;
begin
  Assert.AreEqual('uChild.HitInChild uMain.HitAsked uMain.HitDeletedBevel uMain.HitHeading uMain.HitInPart uMain.HitLocalArray uMain.HitPlain uMain.HitSelf ' +
    'uMain.HitShared uMain.HitTurn uOther.HitFromOutside', NamesAt(FFound));
end;

procedure TDLTV313ComponentNamesTest.Messages(const pText: string);
begin
  var Doc:= TJSONObject.ParseJSONValue(FFound);
  try
    var All: TArray<string>:= nil;
    for var Item in TJSONArray(Doc) do
      All:= All + [Item.GetValue<string>('message', '')];
    Assert.Contains(string.Join(sLineBreak, All), pText);
  finally
    Doc.Free;
  end;
end;

procedure TDLTV313ComponentNamesTest.OffByDefault;
begin
  Assert.AreEqual('', NamesAt(LintAll([])));
end;

{ ---------- TDLTV313NamedInStringsTest ---------- }

function TDLTV313NamedInStringsTest.Db: string;
begin
  Result:= TPath.Combine(FWork, 'app.sqlite');
end;

procedure TDLTV313NamedInStringsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\stringnames'), FWork);
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'lib'), '--db', TPath.Combine(FWork, 'lib.sqlite')], FWork);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', Db, '--library-db', TPath.Combine(FWork, 'lib.sqlite')], FWork);
end;

procedure TDLTV313NamedInStringsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV313NamedInStringsTest.Ask(const pArguments: TArray<string>; pExpectedExit: Integer): string;
begin
  var Which: TArray<string>:= ['--db', Db];
  var Answer:= TDLEngine.Run(pArguments + Which, FWork);
  Result:= Answer.StdOut;
  Assert.AreEqual(pExpectedExit, Answer.ExitCode, string.Join(' ', pArguments) + sLineBreak + Answer.Both.Substring(0, SHOWN));
end;

procedure TDLTV313NamedInStringsTest.Shows(const pVerb, pNameSwitch: string; pExitOfIdle: Integer);
begin
  var IsQualified:= pNameSwitch = '--qname';
  var OfNamed: TArray<string>:= [pNameSwitch, if IsQualified then NAMED else 'NamedQuiet'];
  var OfIdle: TArray<string>:= [pNameSwitch, if IsQualified then IDLE else 'IdleQuiet'];
  var Text:= Ask(pVerb.Split([' ']) + OfNamed, 0);
  Assert.Contains(Text, 'named in a string: 2');
  Assert.Contains(Text, 'uHolder.pas:23:');
  Assert.Contains(Text, '''namedquiet''  in uHolder.Names');
  Assert.Contains(Text, 'uHolder.pas:31:');
  Assert.DoesNotContain(Ask(pVerb.Split([' ']) + OfIdle, pExitOfIdle), 'named in a string');
end;

procedure TDLTV313NamedInStringsTest.Json;
begin
  var Doc:= TJSONObject.ParseJSONValue(Ask(['usages', '--name', 'NamedQuiet', '--json'], 0));
  try
    var Places:= Doc.GetValue<TJSONArray>('named_in_strings');
    Assert.AreEqual(2, Places.Count);
    Assert.AreEqual(23, Places[0].GetValue<Integer>('line'));
    Assert.AreEqual('namedquiet', Places[0].GetValue<string>('text'));
    Assert.AreEqual('uHolder.Names', Places[0].GetValue<string>('holder'));
  finally
    Doc.Free;
  end;
  Assert.AreEqual(2, TRegEx.Matches(Ask(['query', 'find-callers', '--name', 'NamedQuiet', '--json'], 0), '"kind": "named-in-string"').Count);
  Assert.AreEqual(2, TRegEx.Matches(Ask(['query', 'find-callers', '--resolved', '--name', 'NamedQuiet', '--json'], 0), '"confidence": "named-in-string"').Count);
  Assert.DoesNotContain(Ask(['query', 'find-callers', '--name', 'NamedQuiet', '--calls-only', '--json'], 1), 'named-in-string');
end;

procedure TDLTV313NamedInStringsTest.SafeDelete;
begin
  var Source:= TPath.Combine(FWork, 'src\uHolder.pas');
  var Before:= TFile.ReadAllText(Source);
  var Text:= Ask(['safe-delete', '--name', NAMED, '--apply', '--no-compile-gate'], 2);
  Assert.Contains(Text, 'REFUSED');
  Assert.Contains(Text, 'uHolder.pas:23');
  Assert.AreEqual(Before, TFile.ReadAllText(Source));
  Assert.Contains(Ask(['safe-delete', '--name', IDLE], 0), 'Dry run');
end;

procedure TDLTV313NamedInStringsTest.DeadCode(const pKind: string);
begin
  var Text:= Ask(['find-deadcode', '--kind', pKind], 0);
  Assert.Contains(Text, 'IdleQuiet');
  Assert.DoesNotContain(Text, 'NamedQuiet');
end;

procedure TDLTV313NamedInStringsTest.UnusedComponentRules(const pRule, pReported, pSilent: string);
begin
  var Text:= Ask(['lint-all', '--quiet', '--json', '--rule', pRule, '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'), '--library-db',
    TPath.Combine(FWork, 'lib.sqlite')], 1);
  Assert.Contains(Text, pReported);
  Assert.DoesNotContain(Text, pSilent);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313ComponentNamesTest);
  TDUnitX.RegisterTestFixture(TDLTV313NamedInStringsTest);

end.
