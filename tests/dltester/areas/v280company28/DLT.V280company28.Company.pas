unit DLT.V280company28.Company;

/// <summary>2.8 SILENT28. Every example of docs\examples\rules inside one large project: its rule says there what it says when
/// the example stands alone.</summary>
/// <remarks><para>The project also has two units that no unit uses. They declare every outside type (TForm, TTask, ..), routine
/// and member that an example names. A rule that asks "does the project have a TTask of its own?" instead of "can this unit see
/// one?" falls silent there; that was the fault of quit-from-thread and task-synchronize-deadlock.</para>
/// <para>2.9 BYNAME29: a third unit that nobody uses declares what the examples declare themselves, each name as something
/// else: a class as a record, a constant with another value, a routine as a member of an interface.</para>
/// <para>An example whose rule misses the wrong version or reports the right one is linted alone as well: the same answer there
/// is a matter for the area v280examples28, not for this one. company-exempt.txt lists the rules whose answer rightly depends on the whole project, with the reason. A rule there that
/// agrees after all turns the area red too. About fifteen examples whose file names occur in others are left out. Category
/// v280company28.</para></remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  FeatureGen.RuleExamples;

type
  /// <summary>Lints the collection in shared projects once and compares.</summary>
  [TestFixture]
  [Category('v280company28')]
  TDLTV280CompanyTest = class
  strict private
    FWork    : string;
    FGroups  : TArray<TArray<TRuleExample>>;
    FExempt  : TDictionary<string, string>;  { rule -> reason }
    FReported: TDictionary<string, Boolean>; { side, rule, file: a report of the example's own rule }
    FErrors  : string;
    FLibrary : string;                       { index of the stand-in library }
    class function Folder(const pRoot: string; const pExample: TRuleExample; pWrong: Boolean): string; static;
    procedure ReadExempt;
    procedure WriteBystanders(const pExamples: TArray<TRuleExample>);
    procedure WriteNamesakes(const pExamples: TArray<TRuleExample>);
    procedure Lint(const pName: string; const pExamples: TArray<TRuleExample>; pWrong, pInCompany: Boolean);
    function DiffersAlone(const pExample: TRuleExample; pWrong: Boolean): Boolean;
    function Reports(const pExample: TRuleExample; pWrong: Boolean): Boolean;
    function Count: Integer;
  public
    /// <summary>Writes the units, indexes the projects and lints them.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees what the fixture holds.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A rule that reports the wrong version alone reports it in the project too.</summary>
    [Test] procedure NoRuleFallsSilentInCompany;
    /// <summary>A rule that leaves the right version alone leaves it in the project too.</summary>
    [Test] procedure NoRightVersionIsReportedInCompany;
    /// <summary>Control: the run covers the collection, and every exempt rule is an example that is silent here.</summary>
    [Test] procedure ControlTheListsAreUsed;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  EXEMPT_FILE = 'tests\dltester\areas\v280company28\company-exempt.txt';
  LIBRARY_SOURCE = 'tests\fixtures\v280examples28\library';
  ENGINE_TIMEOUT_MS = 900000;
  BYSTANDERS: array[0..2] of string = ('Zz_Bystander', 'Zz_Members', 'Zz_Namesakes');
  MIN_GROUP = 7;
  MIN_EXAMPLES = 500;  { fewer means that the selection is broken, not that the collection shrank }
  NOT_NAMES = '|begin|end|if|then|else|for|to|do|while|repeat|until|case|of|try|except|finally|raise|var|const|type|procedure|'
    + 'function|class|record|not|and|or|xor|in|is|as|nil|inherited|exit|string|array|set|object|unit|uses|interface|implementation|'
    + 'program|div|mod|shl|shr|with|goto|property|read|write|default|private|public|protected|published|strict|constructor|'
    + 'destructor|override|virtual|abstract|dynamic|result|self|at|on|out|inline|';

function SideName(pWrong: Boolean): string;
begin
  Result:= if pWrong then 'wrong' else 'right';
end;

{ True for an example that a project with other units can take in. A lint configuration would count for all of them, and
  duplicate-global-decl reports whatever two examples both declare. }
function Joins(const pExample: TRuleExample): Boolean;
begin
  Result:= (pExample.NoProof = '') and (pExample.Config = '') and (pExample.Rule <> 'duplicate-global-decl');
  for var Source: TExampleSource in ExampleSources(pExample, True) + ExampleSources(pExample, False) do
    Result:= Result and MatchStr(TPath.GetExtension(Source.FileName), ['.pas', '.dfm', '.inc']);
end;

function HasAny(const pNames, pWanted: TArray<string>): Boolean;
begin
  Result:= False;
  for var Name: string in pWanted do Result:= Result or MatchText(Name, pNames);
end;

{ Groups without a file name twice, those with the stand-in library apart. A group of a few is dropped: it would cost as much
  time as a large one. }
function GroupsOf(const pExamples: TArray<TRuleExample>): TArray<TArray<TRuleExample>>;
begin
  Result:= nil;
  var Names: TArray<TArray<string>>:= nil;
  for var Example: TRuleExample in pExamples do
  begin
    var Own: TArray<string>:= nil;
    for var Source: TExampleSource in ExampleSources(Example, True) + ExampleSources(Example, False) do
      Own:= Own + [Source.FileName];
    var Group: Integer:= 0;
    while (Group < Length(Result)) and ((Result[Group][0].UsesLibrary <> Example.UsesLibrary) or HasAny(Names[Group], Own)) do
      Inc(Group);
    if Group = Length(Result) then
    begin
      Names:= Names + [nil];
      Result:= Result + [nil];
    end;
    Names[Group]:= Names[Group] + Own;
    Result[Group]:= Result[Group] + [Example];
  end;
  for var Group: Integer:= High(Result) downto 0 do
    if Length(Result[Group]) < MIN_GROUP then Delete(Result, Group, 1);
end;

class function TDLTV280CompanyTest.Folder(const pRoot: string; const pExample: TRuleExample; pWrong: Boolean): string;
begin
  Result:= TPath.Combine(pRoot, SideName(pWrong) + '\' + pExample.Rule);
end;

procedure TDLTV280CompanyTest.ReadExempt;
begin
  FExempt:= TDictionary<string, string>.Create;
  for var Line: string in TFile.ReadAllLines(TDLPaths.Repo(EXEMPT_FILE)) do
    if (Line.Trim <> '') and not Line.StartsWith('#') then FExempt.Add(Line.Split([' -- '])[0].Trim, Line);
end;

{ Two units that no unit uses: every outside type and routine the examples name, and every member. }
procedure TDLTV280CompanyTest.WriteBystanders(const pExamples: TArray<TRuleExample>);
const
  NOT_CODE = '''[^''\r\n]*''|//[^\r\n]*|\{[^}]*\}';
  RX_NAMES = '(?<![\w.])([TEI][A-Z]\w+)\b|(?<![\w.])([A-Za-z_]\w*)\s*\(|\.([A-Za-z_]\w*)\b';
  TYPES = 1;
  ROUTINES = 2;
  MEMBERS = 3;
var
  Found: array[TYPES..MEMBERS] of TStringList;
begin
  for var Kind: Integer:= TYPES to MEMBERS do Found[Kind]:= TStringList.Create(dupIgnore, True, False);
  try
    for var Example: TRuleExample in pExamples do
      for var Source: TExampleSource in ExampleSources(Example, True) + ExampleSources(Example, False) do
        if Source.FileName.EndsWith('.pas') then
          for var Match: TMatch in TRegEx.Matches(TRegEx.Replace(Source.Text, NOT_CODE, ''), RX_NAMES) do
          begin
            var Kind: Integer:= Match.Groups.Count - 1;
            var Name: string:= Match.Groups[Kind].Value;
            if not ContainsText(NOT_NAMES, '|' + Name + '|') and ((Kind <> ROUTINES) or (Found[TYPES].IndexOf(Name) < 0)) then Found[Kind].Add(Name);
          end;
    var Decls: string:= '';
    var Bodies: string:= '';
    for var Name: string in Found[TYPES] do Decls:= Decls + '  ' + Name + ' = class'#13#10'  end;'#13#10;
    for var Name: string in Found[ROUTINES] do
    begin
      if Found[TYPES].IndexOf(Name) >= 0 then Continue;
      Decls:= Decls + 'procedure ' + Name + ';'#13#10;
      Bodies:= Bodies + 'procedure ' + Name + ';'#13#10'begin'#13#10'end;'#13#10#13#10;
    end;
    TFile.WriteAllText(TPath.Combine(FWork, 'Zz_Bystander.pas'), 'unit Zz_Bystander;'#13#10#13#10'interface'#13#10#13#10'type'#13#10 + Decls
      + #13#10'implementation'#13#10#13#10 + Bodies + 'end.'#13#10, TEncoding.ASCII);
    Decls:= '';
    Bodies:= '';
    for var Name: string in Found[MEMBERS] do
    begin
      Decls:= Decls + '    procedure ' + Name + ';'#13#10;
      Bodies:= Bodies + 'procedure TZzMembers.' + Name + ';'#13#10'begin'#13#10'end;'#13#10#13#10;
    end;
    TFile.WriteAllText(TPath.Combine(FWork, 'Zz_Members.pas'), 'unit Zz_Members;'#13#10#13#10'interface'#13#10#13#10'type'#13#10
      + '  TZzMembers = class'#13#10'  public'#13#10 + Decls + '  end;'#13#10#13#10'implementation'#13#10#13#10 + Bodies + 'end.'#13#10, TEncoding.ASCII);
  finally
    for var Kind: Integer:= TYPES to MEMBERS do Found[Kind].Free;
  end;
end;

{ A third unit that no unit uses: every type, constant and routine the examples declare, as something else. }
procedure TDLTV280CompanyTest.WriteNamesakes(const pExamples: TArray<TRuleExample>);
const
  NOT_CODE = '''[^''\r\n]*''|//[^\r\n]*|\{[^}]*\}';
  RX_DECLARED = '(?im)^\s*(?:type\s+)?(\w+)\s*=\s*(?:packed\s+)?(?:class|record|interface|\(|set\s+of|\^|type\b|procedure|function|reference)'
    + '|^\s*(?:const\s+)?([A-Z_]\w*)\s*(?::\s*[\w.]+\s*)?=\s*[-+$\w.]+\s*;|^\s*(?:class\s+)?(?:procedure|function)\s+(?:\w+\.)*(\w+)';
  TYPES = 1;
  CONSTANTS = 2;
  ROUTINES = 3;
  AS_RECORD = '  %s = record'#13#10'    ZzPart: Integer;'#13#10'  end;'#13#10;
  AS_CLASS = '  %s = class'#13#10'  end;'#13#10;
  AS_CONSTANT = '  %s = ''zz'';'#13#10;
  AS_METHOD = '    procedure %s(var pZz: Integer);'#13#10;
begin
  var Known: TStringList:= TStringList.Create(dupIgnore, True, False);
  try
    var Parts: array[TYPES..ROUTINES] of string;
    for var Kind: Integer:= TYPES to ROUTINES do
      for var Example: TRuleExample in pExamples do
        for var Source: TExampleSource in ExampleSources(Example, True) do
          for var Match: TMatch in TRegEx.Matches(TRegEx.Replace(Source.Text, NOT_CODE, ''), RX_DECLARED) do
          begin
            var Name: string:= Match.Groups[Match.Groups.Count - 1].Value;
            if not Source.FileName.EndsWith('.pas') or (Match.Groups.Count - 1 <> Kind) or ContainsText(NOT_NAMES, '|' + Name + '|')
              or (Known.IndexOf(Name) >= 0) then Continue;
            Known.Add(Name);
            var Shape: string:= if Kind = CONSTANTS then AS_CONSTANT else if Kind = ROUTINES then AS_METHOD
              else if ContainsText(Match.Value, 'record') then AS_CLASS else AS_RECORD;
            Parts[Kind]:= Parts[Kind] + Format(Shape, [Name]);
          end;
    TFile.WriteAllText(TPath.Combine(FWork, 'Zz_Namesakes.pas'), 'unit Zz_Namesakes;'#13#10#13#10'interface'#13#10#13#10'const'#13#10 + Parts[CONSTANTS]
      + #13#10'type'#13#10 + Parts[TYPES] + '  IZzNamesakes = interface'#13#10 + Parts[ROUTINES] + '  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10,
      TEncoding.ASCII);
  finally
    Known.Free;
  end;
end;

{ Lints one version of the examples as one project and notes the reports of their own rules. }
procedure TDLTV280CompanyTest.Lint(const pName: string; const pExamples: TArray<TRuleExample>; pWrong, pInCompany: Boolean);
begin
  var Units: string:= '';
  var Rules: string:= '';
  for var Example: TRuleExample in pExamples do
  begin
    Rules:= Rules + ',' + Example.Rule;
    for var Source: TExampleSource in ExampleSources(Example, pWrong) do
      if Source.FileName.EndsWith('.pas') then
        Units:= Units + '  ' + TPath.GetFileNameWithoutExtension(Source.FileName) + ' in ''' + TPath.Combine(Folder(FWork, Example, pWrong), Source.FileName) + ''','#13#10;
  end;
  if pInCompany then
    for var Name: string in BYSTANDERS do Units:= Units + '  ' + Name + ' in ''' + TPath.Combine(FWork, Name + '.pas') + ''',' + #13#10;
  if Units <> '' then Units:= 'uses'#13#10 + Units.TrimRight([#13, #10, ',']) + ';'#13#10#13#10;
  var Library_: string:= if pExamples[0].UsesLibrary then FLibrary else 'none';
  var Home: string:= TPath.Combine(FWork, 'project ' + pName + ' ' + SideName(pWrong));
  TDirectory.CreateDirectory(Home);
  var Main: string:= TPath.Combine(Home, 'Company.dpr');
  var Db: string:= TPath.Combine(Home, 'company.sqlite');
  TFile.WriteAllText(Main, 'program Company;'#13#10#13#10 + Units + 'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  { a form file alone is no part of the program text }
  var Args: TArray<string>:= ['index', '--project', Main];
  if Units = '' then Args:= ['index', Folder(FWork, pExamples[0], pWrong)];
  Args:= Args + ['--db', Db, '--library-db', Library_];
  TDLProcess.Run(TDLPaths.EngineExe, Args, FWork, ENGINE_TIMEOUT_MS);
  var Found: TDLFindings:= TDLJson.Findings(TDLProcess.Run(TDLPaths.EngineExe, ['lint-all', '--db', Db, '--json', '--library-db', Library_,
    '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'), '--enable', Rules.Substring(1)], FWork, ENGINE_TIMEOUT_MS).StdOut);
  if not Found.Parsed then FErrors:= FErrors + 'no JSON from project ' + pName + ' ' + SideName(pWrong) + #13#10;
  for var Item: TDLFinding in Found.Items do
    FReported.AddOrSetValue((Item.Rule + '|' + Item.FilePath.Replace('/', '\')).ToLower, True);
end;

function TDLTV280CompanyTest.Reports(const pExample: TRuleExample; pWrong: Boolean): Boolean;
begin
  Result:= False;
  for var Source: TExampleSource in ExampleSources(pExample, pWrong) do
    Result:= Result or FReported.ContainsKey((pExample.Rule + '|' + TPath.Combine(Folder(FWork, pExample, pWrong), Source.FileName)).ToLower);
end;

{ True when the rule says something else about the example alone than in the project. Overwrites the answer of the project. }
function TDLTV280CompanyTest.DiffersAlone(const pExample: TRuleExample; pWrong: Boolean): Boolean;
begin
  var InCompany: Boolean:= Reports(pExample, pWrong);
  for var Source: TExampleSource in ExampleSources(pExample, pWrong) do
    FReported.Remove((pExample.Rule + '|' + TPath.Combine(Folder(FWork, pExample, pWrong), Source.FileName)).ToLower);
  Lint(pExample.Rule, [pExample], pWrong, {pInCompany=}False);
  Result:= Reports(pExample, pWrong) <> InCompany;
end;

function TDLTV280CompanyTest.Count: Integer;
begin
  Result:= 0;
  for var Group: TArray<TRuleExample> in FGroups do Inc(Result, Length(Group));
end;

procedure TDLTV280CompanyTest.SetupFixture;
begin
  FReported:= TDictionary<string, Boolean>.Create;
  ReadExempt;
  FWork:= TDLWorkDir.New('v280company28');
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  var Examples: TArray<TRuleExample>:= nil;
  for var Example: TRuleExample in LoadRuleExamples(TDLPaths.RepoRoot) do
    if Joins(Example) then Examples:= Examples + [Example];
  for var Example: TRuleExample in Examples do
    for var Wrong: Boolean:= False to True do
    begin
      TDirectory.CreateDirectory(Folder(FWork, Example, Wrong));
      for var Source: TExampleSource in ExampleSources(Example, Wrong) do
        TFile.WriteAllText(TPath.Combine(Folder(FWork, Example, Wrong), Source.FileName), Source.Text, TEncoding.ASCII);
    end;
  WriteBystanders(Examples);
  WriteNamesakes(Examples);
  FGroups:= GroupsOf(Examples);
  FLibrary:= TPath.Combine(FWork, 'library.sqlite');
  TDLProcess.Run(TDLPaths.EngineExe, ['index', TDLPaths.Repo(LIBRARY_SOURCE), '--db', FLibrary, '--library-db', 'none'], FWork, ENGINE_TIMEOUT_MS);
  for var Group: Integer:= 0 to High(FGroups) do
    for var Wrong: Boolean:= False to True do
      Lint(Group.ToString, FGroups[Group], Wrong, {pInCompany=}True);
end;

procedure TDLTV280CompanyTest.TearDownFixture;
begin
  FReported.Free;
  FExempt.Free;
end;

procedure TDLTV280CompanyTest.NoRuleFallsSilentInCompany;
begin
  var Silent: string:= '';
  for var Group: TArray<TRuleExample> in FGroups do
    for var Example: TRuleExample in Group do
      if not FExempt.ContainsKey(Example.Rule) and not Reports(Example, True) and DiffersAlone(Example, True) then Silent:= Silent + Example.Rule + #13#10;
  Assert.AreEqual('', FErrors + Silent, 'rules that report their wrong example alone but not in a large project');
end;

procedure TDLTV280CompanyTest.NoRightVersionIsReportedInCompany;
begin
  var Wrongly: string:= '';
  for var Group: TArray<TRuleExample> in FGroups do
    for var Example: TRuleExample in Group do
      if not FExempt.ContainsKey(Example.Rule) and Reports(Example, False) and DiffersAlone(Example, False) then Wrongly:= Wrongly + Example.Rule + #13#10;
  Assert.AreEqual('', FErrors + Wrongly, 'rules that report their right example in a large project');
end;

procedure TDLTV280CompanyTest.ControlTheListsAreUsed;
begin
  Assert.IsTrue(Count >= MIN_EXAMPLES, 'only ' + Count.ToString + ' examples were linted');
  var Needless: string:= string.Join(#13#10, FExempt.Keys.ToArray);
  for var Group: TArray<TRuleExample> in FGroups do
    for var Example: TRuleExample in Group do
      if FExempt.ContainsKey(Example.Rule) and (Reports(Example, False) or not Reports(Example, True)) then
        Needless:= TRegEx.Replace(Needless, '(?m)^' + TRegEx.Escape(Example.Rule) + '\r?$', '');
  Assert.AreEqual('', Needless.Trim, 'exempt rules that agree with the run alone, or have no example: take them off company-exempt.txt');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280CompanyTest);

end.
