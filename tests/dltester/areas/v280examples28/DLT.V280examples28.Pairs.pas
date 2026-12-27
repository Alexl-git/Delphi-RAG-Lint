unit DLT.V280examples28.Pairs;

/// <summary>Proves the example collection docs\examples\rules: the wrong version of each rule is reported by that rule and by no
/// other, the right version by none, and both compile.</summary>
/// <remarks><para>A snippet becomes a unit (FeatureGen.RuleExamples.ExampleSources) and is linted alone, without an index. An
/// example with "scope: project" is indexed as a project, together with others where no file name occurs twice, and linted
/// with lint-all; one that is not clean there is linted again by itself. The rules of the default
/// set run, and for an example of an OFF rule that rule as well. A rule that rightly reports the wrong version too stands in
/// the header line "also", and must report it.</para>
/// <para>An example calls nothing and nobody calls it, so the two whole-program rules in WHOLE_PROGRAM are not counted in a
/// project run. The library index is a stand-in from tests\fixtures\v280examples28\library, and only for an example that asks for it.</para>
/// <para>missing.txt holds the rules without an example; a new rule needs an example, or this area turns red. Category
/// v280examples28.</para></remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  FeatureGen.RuleExamples;

type
  /// <summary>Lints and compiles every pair once and judges the results.</summary>
  [TestFixture]
  [Category('v280examples28')]
  TDLTV280ExamplesTest = class
  strict private
    FWork    : string;
    FPhaseStart: UInt64;
    FComplaints: string;  { what the compiler says about the examples that stand alone }
    FExamples: TArray<TRuleExample>;
    FGroups  : TArray<TArray<TRuleExample>>;  { the examples that share a project }
    FEnabled : TDictionary<string, Boolean>;         { rule id -> ON by default }
    FReports : TDictionary<string, TArray<string>>;  { side + rule id -> the rules that report it }
    FCompiler: string;
    class function Judge(const pExample: TRuleExample; pWrong: Boolean; const pReports: TArray<string>): string; static;
    function ReportsOf(const pExample: TRuleExample; pWrong: Boolean): TArray<string>;
    procedure ReadCatalogue;
    procedure KeepReports(const pExample: TRuleExample; pWrong: Boolean; const pRules: TArray<string>);
    procedure LintAlone(pExample: TRuleExample);
    class function SharesProject(const pExample: TRuleExample): Boolean; static;
    class function SharesProgram(const pExample: TRuleExample): Boolean; static;
    function Engine(const pArgs: TArray<string>): string;
    procedure Note(const pText: string);
    procedure LogTime(const pWhat: string);
    function UnitList(const pGroup: TArray<TRuleExample>; pWrong: Boolean): string;
    procedure LintTogether(pGroup: Integer; pWrong: Boolean);
    procedure LintFolder(pWrong: Boolean; const pExtraRules: string);
    procedure LintWithConfig(const pExample: TRuleExample; pWrong: Boolean);
    function ExtraRule(const pExample: TRuleExample): TArray<string>;
    function ConfigFile(const pExample: TRuleExample): string;
    function LibraryIndex: string;
    function CompileOne(const pFolder, pSource: string; pWithHints: Boolean): string;
    procedure LintProject(const pExample: TRuleExample; pWrong: Boolean);
    function CompileSnippets(pWrong: Boolean): string;
    procedure CompileAlone(pExample: TRuleExample);
    function CompileTogether(pGroup: Integer; const pExamples: TArray<TRuleExample>): Boolean;
    function Problems(pWrong: Boolean): string;
  public
    /// <summary>Writes the sources of all pairs and lints them.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>The wrong version is reported by its rule, by the rules of "also", and by no other rule.</summary>
    [Test]
    procedure WrongIsReportedByItsRuleOnly;
    /// <summary>No rule reports the right version.</summary>
    [Test]
    procedure RightIsNotReported;
    /// <summary>All pairs compile with dcc64 except the ones whose header says why not; the right versions without a hint.</summary>
    [Test]
    procedure PairsCompile;
    /// <summary>Every rule of the catalogue has an example or stands in missing.txt, never both; missing.txt names real rules.</summary>
    [Test]
    procedure EveryRuleHasAPairOrIsListed;
    /// <summary>The generated pages and rules\rule-examples.jsonl agree with the example files.</summary>
    [Test]
    procedure GeneratedFilesAreCurrent;
    /// <summary>explain prints both versions of a rule that has an example.</summary>
    [Test]
    procedure ExplainPrintsThePair;
    /// <summary>Control: a pair with its versions exchanged is refused on both sides.</summary>
    [Test]
    procedure ControlExchangedPairIsRefused;
    /// <summary>Control: a malformed file is refused, and the message names the rule.</summary>
    /// <param name="pBefore">Text of a correct file.</param>
    /// <param name="pAfter">What replaces it.</param>
    [Test]
    [TestCase('NoRight', '## Right|## Wright', '|')]
    [TestCase('OpenBlock', 'Two;~```|Two;', '|')]
    [TestCase('UnknownHeader', 'rule: a-rule|rule: a-rule~color: red', '|')]
    [TestCase('OtherRule', 'rule: a-rule|rule: b-rule', '|')]
    [TestCase('NoReason', 'It matters.|', '|')]
    [TestCase('TextBetween', '## Wrong~|## Wrong~Look:~', '|')]
    procedure ControlMalformedFileIsRefused(const pBefore, pAfter: string);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  System.Threading,
  FeatureGen.Output,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.RuleCounts,
  DLT.V280examples28.Repository,
  DLT.WorkDir;

const
  { reports on a small project without a library index: about the frame, not about the example }
  WHOLE_PROGRAM: array[0..2] of string = ('unit-used-by-no-unit', 'unused-public-symbol', 'used-unit-not-resolvable');
  STUDIO = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';  { the installed Delphi, as in DLT.Fix.Common }
  COMPILE_TIMEOUT_MS = 240000;
  PROJECT_TEXT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>%s</MainSource></PropertyGroup><ItemGroup>'
    + '<DelphiCompile Include="%s"><MainSource>MainSource</MainSource></DelphiCompile>%s</ItemGroup></Project>';
  ENGINE_TIMEOUT_MS = 600000;
  WORKERS = 2;  { compilers or engines at a time; more would starve the other test shards }
  DB_NAME = 'example.sqlite';
  EXPLAINED = 'double-free';
  GOOD_FILE = '---~rule: a-rule~---~~# a-rule~~It matters.~~## Wrong~~```pascal~One;~```~~## Right~~```pascal~Two;~```~';

function SideName(pWrong: Boolean): string;
begin
  Result:= if pWrong then 'wrong' else 'right';
end;

function Compiles(const pExample: TRuleExample; pWrong: Boolean): Boolean;
begin
  Result:= (pExample.NoCompile = '') and not (pWrong and (pExample.WrongNoCompile <> ''));
end;

{ True: a unit name that another example can have too, or a form: two form classes of one name clash in one program. }
function CompilesAlone(const pExample: TRuleExample): Boolean;
begin
  Result:= False;
  for var Source: TExampleSource in ExampleSources(pExample, True) + ExampleSources(pExample, False) do
    Result:= Result or not (Source.FileName.StartsWith('Ex_') and Source.FileName.EndsWith('.pas'));
end;

type
  TShares = reference to function(const pExample: TRuleExample): Boolean;

  { What examples in one project must not have in common. }
  TCompany = record
    Names: string;  { the names of the units and of the form classes, for a regular expression }
    Text: string;   { all sources }
    Declared: string;  { types, constants, routines and interface ids, each between '|', lower case }
    procedure Add(const pOther: TCompany);
    function Meets(const pOther: TCompany): Boolean;
    class function OfExample(const pExample: TRuleExample): TCompany; static;
  end;

procedure TCompany.Add(const pOther: TCompany);
begin
  Names:= Names + '|' + pOther.Names;
  Text:= Text + pOther.Text;
  Declared:= Declared + pOther.Declared;
end;

{ True: one of them names a unit or a form class of the other. Two units or forms of one name would clash, and a unit that is
  missing in one example would be found in the other. True too when both declare a name: duplicate-global-decl would report it. }
function TCompany.Meets(const pOther: TCompany): Boolean;
const
  AS_NAME = '(?i)(?<![\w.])(?:%s)(?![\w.]*\w)';
begin
  for var Name: string in pOther.Declared.Split(['|'], TStringSplitOptions.ExcludeEmpty) do
    if Declared.Contains('|' + Name + '|') then Exit(True);
  Result:= TRegEx.IsMatch(Text, Format(AS_NAME, [pOther.Names])) or TRegEx.IsMatch(pOther.Text, Format(AS_NAME, [Names]));
end;

class function TCompany.OfExample(const pExample: TRuleExample): TCompany;
const
  DECLARES = '(?m)^(?:  (\w+)(?:<[^>]*>)? *=|(?:procedure|function) (\w+)\b(?!\.)| *\[''(\{[^'']+\})'')';
begin
  Result:= Default(TCompany);
  var Found: TArray<string>:= nil;
  for var Source: TExampleSource in ExampleSources(pExample, True) + ExampleSources(pExample, False) do
  begin
    var Name: string:= TRegEx.Escape(TPath.GetFileNameWithoutExtension(Source.FileName));
    if Source.FileName.EndsWith('.dfm') then Name:= Source.Text.Split([#13, #10])[0].Split([' '])[2];  { object Form: TForm }
    if not MatchStr(Name, Found) then Found:= Found + [Name];
    Result.Text:= Result.Text + Source.Text + #13#10;
  end;
  Result.Names:= string.Join('|', Found);
  Result.Declared:= '|';
  for var Declaration: TMatch in TRegEx.Matches(Result.Text, DECLARES) do
    Result.Declared:= Result.Declared + Declaration.Groups[Declaration.Groups.Count - 1].Value.ToLower + '|';
end;

{ Sorts the examples that can share a project into groups whose members know nothing of each other. }
function GroupsOf(const pExamples: TArray<TRuleExample>; const pShares: TShares): TArray<TArray<TRuleExample>>;
begin
  Result:= nil;
  var Companies: TArray<TCompany>:= nil;
  for var Example: TRuleExample in pExamples do
  begin
    if not pShares(Example) then Continue;
    var Own: TCompany:= TCompany.OfExample(Example);
    var Group: Integer:= 0;
    while (Group < Length(Result)) and ((Result[Group][0].UsesLibrary <> Example.UsesLibrary) or Companies[Group].Meets(Own)) do
      Inc(Group);
    if Group = Length(Result) then
    begin
      Companies:= Companies + [Own];
      Result:= Result + [[Example]];
    end
    else
    begin
      Companies[Group].Add(Own);
      Result[Group]:= Result[Group] + [Example];
    end;
  end;
end;

{ True: only files that a program with other units can take in. }
function HasUnitsOnly(const pExample: TRuleExample): Boolean;
begin
  Result:= True;
  for var Source: TExampleSource in ExampleSources(pExample, True) + ExampleSources(pExample, False) do
    Result:= Result and MatchStr(TPath.GetExtension(Source.FileName), ['.pas', '.dfm', '.inc']);
end;

{ An exception of one item fails the test with its class, its text and the number of the item: TParallel says only "One or more errors occurred". }
procedure InPool(pCount: Integer; const pWork: TProc<Integer>);
begin
  var Pool: TThreadPool:= TThreadPool.Create;
  try
    var Raised: TArray<string>;
    SetLength(Raised, pCount);
    Pool.SetMaxWorkerThreads(WORKERS);
    TParallel.For(0, pCount - 1,
      procedure(pIndex: Integer)
      begin
        try
          pWork(pIndex);
        except
          on E: Exception do Raised[pIndex]:= Format('item %d: %s: %s'#13#10, [pIndex, E.ClassName, E.Message]);
        end;
      end, Pool);
    Assert.AreEqual('', string.Join('', Raised));
  finally
    Pool.Free;
  end;
end;

{ The name of the form of a unit, from the form file beside it; '' = no form file. The IDE writes it behind the unit in the program
  and into the project file; form-unit-not-marked, on since 2.9, reports a program without it. }
function FormOf(const pUnitFile: string): string;
begin
  var FormFile: string:= TPath.ChangeExtension(pUnitFile, '.dfm');
  if not TFile.Exists(FormFile) then Exit('');
  Result:= TRegEx.Match(TFile.ReadAllText(FormFile), '(?:object|inherited|inline) (\w+)').Groups[1].Value;
end;

{ The entry of a unit in the uses clause of a program. }
function UsesEntry(const pUnitFile, pWritten: string): string;
begin
  Result:= #13#10'  ' + TPath.GetFileNameWithoutExtension(pUnitFile) + ' in ''' + pWritten + '''';
  if FormOf(pUnitFile) <> '' then Result:= Result + ' {' + FormOf(pUnitFile) + '}';
end;

{ The entry of a unit in a project file. }
function MemberEntry(const pUnitFile, pWritten: string): string;
begin
  var Form: string:= FormOf(pUnitFile);
  Result:= '<DCCReference Include="' + pWritten + '"' + (if Form = '' then '/>' else '><Form>' + Form + '</Form></DCCReference>');
end;

{ The member entries of the units that a program names with their file. }
function MembersOf(const pFolder, pProgram: string): string;
begin
  var Members: TArray<string>:= nil;
  for var Member: TMatch in TRegEx.Matches(pProgram, ' in ''([^'']+)''') do
    Members:= Members + [MemberEntry(TPath.Combine(pFolder, Member.Groups[1].Value), Member.Groups[1].Value)];
  Result:= string.Join('', Members);
end;

{ A folder of its own, outside the two common folders: the example is not linted together with the others. }
function ProjectFolder(const pWork: string; const pExample: TRuleExample; pWrong: Boolean): string;
begin
  Result:= TPath.Combine(pWork, 'project\' + pExample.Rule + '\' + SideName(pWrong));
end;

{ True: the example is linted by itself, as a project or with a lint configuration. }
function NeedsOwnRun(const pExample: TRuleExample): Boolean;
begin
  Result:= pExample.ProjectScope or (pExample.Config <> '');
end;

function FolderOf(const pWork: string; const pExample: TRuleExample; pWrong: Boolean): string;
begin
  if NeedsOwnRun(pExample) then Exit(ProjectFolder(pWork, pExample, pWrong));
  Result:= TPath.Combine(pWork, SideName(pWrong));
  if ExampleStandsAlone(pExample) then Result:= TPath.Combine(Result, pExample.Rule);
end;

procedure TDLTV280ExamplesTest.SetupFixture;
begin
  TDLProcess.PlainDefaults:= True;   { an example is judged by the id its rule has now; rules that are off are switched on one by one here }
  FEnabled:= TDictionary<string, Boolean>.Create;
  FReports:= TDictionary<string, TArray<string>>.Create;
  FCompiler:= TPath.Combine(STUDIO, 'bin\dcc64.exe');
  FWork:= TDLWorkDir.New('v280examples28');
  { the rules that 2.9 switched off stay on here: a wrong version names them in "also", a right version has none of their findings }
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{"enabled": ["' + string.Join('", "', RULES_OFF_SINCE_29) + '"]}', TEncoding.ASCII);
  FExamples:= LoadRuleExamples(TDLPaths.RepoRoot);
  ReadCatalogue;
  FGroups:= GroupsOf(FExamples, SharesProject);
  FPhaseStart:= TThread.GetTickCount64;

  for var Wrong: Boolean:= False to True do
  begin
    var OffRules: string:= '';
    for var Example: TRuleExample in FExamples do
    begin
      TDirectory.CreateDirectory(FolderOf(FWork, Example, Wrong));
      for var Source: TExampleSource in ExampleSources(Example, Wrong) do
        TFile.WriteAllText(TPath.Combine(FolderOf(FWork, Example, Wrong), Source.FileName), Source.Text, TEncoding.ASCII);
      if (Example.NoProof = '') and not NeedsOwnRun(Example) and FEnabled.ContainsKey(Example.Rule) and not FEnabled[Example.Rule] then
        OffRules:= OffRules + ',' + Example.Rule;
    end;
    LintFolder(Wrong, OffRules.TrimLeft([',']));
    LogTime('single units, ' + SideName(Wrong));
  end;
  LibraryIndex;  { before the workers need it }
  InPool(2 * Length(FGroups),
    procedure(pIndex: Integer)
    begin
      LintTogether(pIndex div 2, Odd(pIndex));
    end);
  LogTime(Length(FGroups).ToString + ' shared projects, both sides');
  InPool(Length(FExamples),
    procedure(pIndex: Integer)
    begin
      LintAlone(FExamples[pIndex]);
    end);
  LogTime('examples linted alone');
end;

/// <summary>True: a project-scope example without a configuration, a program or a repository; it is indexed together with others.</summary>
class function TDLTV280ExamplesTest.SharesProject(const pExample: TRuleExample): Boolean;
begin
  Result:= pExample.ProjectScope and (pExample.NoProof = '') and (pExample.Config = '') and HasUnitsOnly(pExample);
end;

/// <summary>True: an example with file names of its own that can be compiled in one program with others.</summary>
class function TDLTV280ExamplesTest.SharesProgram(const pExample: TRuleExample): Boolean;
begin
  Result:= CompilesAlone(pExample) and Compiles(pExample, True) and Compiles(pExample, False) and HasUnitsOnly(pExample);
end;

/// <summary>Runs the engine program of this tree, so that two runs can go side by side; TDLEngine.Run allows one at a time.</summary>
/// <returns>What it wrote to stdout.</returns>
function TDLTV280ExamplesTest.Engine(const pArgs: TArray<string>): string;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, FWork, ENGINE_TIMEOUT_MS).StdOut;
end;

/// <summary>Adds a line to phases.txt in the work folder, to be read while the area runs.</summary>
procedure TDLTV280ExamplesTest.Note(const pText: string);
begin
  TMonitor.Enter(FReports);
  try
    TFile.AppendAllText(TPath.Combine(FWork, 'phases.txt'), pText + #13#10, TEncoding.ASCII);
  finally
    TMonitor.Exit(FReports);
  end;
end;

/// <summary>Notes the time since the last call, and starts anew.</summary>
procedure TDLTV280ExamplesTest.LogTime(const pWhat: string);
begin
  var Now: UInt64:= TThread.GetTickCount64;
  Note(UIntToStr((Now - FPhaseStart) div 1000) + ' s: ' + pWhat);
  FPhaseStart:= Now;
end;

/// <summary>The uses clause for the units of one side of some examples.</summary>
function TDLTV280ExamplesTest.UnitList(const pGroup: TArray<TRuleExample>; pWrong: Boolean): string;
begin
  var Units: TArray<string>:= nil;
  for var Example: TRuleExample in pGroup do
    for var Source: TExampleSource in ExampleSources(Example, pWrong) do
      if Source.FileName.EndsWith('.pas') then
      begin
        var UnitFile: string:= TPath.Combine(FolderOf(FWork, Example, pWrong), Source.FileName);
        Units:= Units + [UsesEntry(UnitFile, UnitFile)];
      end;
  Result:= string.Join(',', Units);
end;
/// <summary>Indexes one side of a group of examples as one project, and lints it once.</summary>
/// <remarks>Saves most of the time: the start of an index run costs far more than one small unit. An example that is not
/// clean in the company of the others is linted again by itself, and only that run counts.</remarks>
procedure TDLTV280ExamplesTest.LintTogether(pGroup: Integer; pWrong: Boolean);
begin
  var OffRules: string:= '';
  for var Example: TRuleExample in FGroups[pGroup] do
    if ExtraRule(Example) <> nil then OffRules:= OffRules + ',' + Example.Rule;
  var Folder: string:= TPath.Combine(FWork, 'together ' + pGroup.ToString + ' ' + SideName(pWrong));
  TDirectory.CreateDirectory(Folder);
  var Main: string:= TPath.Combine(Folder, 'Together.dpr');
  var Db: string:= TPath.Combine(Folder, DB_NAME);
  TFile.WriteAllText(Main, 'program Together;'#13#10#13#10'uses' + UnitList(FGroups[pGroup], pWrong) + ';'#13#10#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  var LibDb: string:= 'none';
  if FGroups[pGroup][0].UsesLibrary then LibDb:= LibraryIndex;
  { the library binds the calls while the project is indexed; without it here a library rule sees none }
  Engine(['index', '--project', Main, '--db', Db, '--library-db', LibDb]);
  var Args: TArray<string>:= ['lint-all', '--db', Db, '--json', '--library-db', LibDb,
    '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
  if OffRules <> '' then Args:= Args + ['--enable', OffRules.Substring(1)];
  var Found: TDLFindings:= TDLJson.Findings(Engine(Args));
  Assert.IsTrue(Found.Parsed, 'lint-all of the shared project gave no JSON');
  for var Example: TRuleExample in FGroups[pGroup] do
  begin
    var Path: string:= FolderOf(FWork, Example, pWrong) + '\';
    var Rules: TArray<string>:= nil;
    for var Item: TDLFinding in Found.Items do
      if StartsText(Path, Item.FilePath.Replace('/', '\')) and ((Item.Rule = Example.Rule) or not MatchStr(Item.Rule, WHOLE_PROGRAM)) then
        Rules:= Rules + [Item.Rule];
    KeepReports(Example, pWrong, Rules);
  end;
end;
/// <summary>Lints both sides of an example that needs a run of its own; the others were linted together.</summary>
procedure TDLTV280ExamplesTest.LintAlone(pExample: TRuleExample);
begin
  if (pExample.NoProof <> '') or not NeedsOwnRun(pExample) then Exit;
  for var Wrong: Boolean:= False to True do
    if not pExample.ProjectScope then
      LintWithConfig(pExample, Wrong)
    else if not SharesProject(pExample) or (Judge(pExample, Wrong, ReportsOf(pExample, Wrong)) <> '') then
    begin
      if SharesProject(pExample) then Note('linted again alone: ' + Judge(pExample, Wrong, ReportsOf(pExample, Wrong)).Trim.Replace(#13#10, '; '));
      LintProject(pExample, Wrong);
    end;
end;

/// <summary>Keeps the rules that reported one side of an example.</summary>
procedure TDLTV280ExamplesTest.KeepReports(const pExample: TRuleExample; pWrong: Boolean; const pRules: TArray<string>);
begin
  TMonitor.Enter(FReports);
  try
    FReports.AddOrSetValue(SideName(pWrong) + ' ' + pExample.Rule, pRules);
  finally
    TMonitor.Exit(FReports);
  end;
end;

procedure TDLTV280ExamplesTest.TearDownFixture;
begin
  TDLProcess.PlainDefaults:= False;
  FEnabled.Free;
  FReports.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV280ExamplesTest.ReadCatalogue;
begin
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  try
    Assert.IsNotNull(Root, 'rules --json is no JSON');
    for var Rule: TJSONValue in Root.GetValue<TJSONArray>('rules') do
      FEnabled.Add(Rule.GetValue<string>('id'), Rule.GetValue<Boolean>('default_enabled'));
  finally
    Root.Free;
  end;
end;

/// <summary>Lints all file-scope units of one side in one run and sorts the findings by unit.</summary>
procedure TDLTV280ExamplesTest.LintFolder(pWrong: Boolean; const pExtraRules: string);
begin
  var Args: TArray<string>:= ['lint', TPath.Combine(FWork, SideName(pWrong)), '--json', '--library-db', 'none', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
  if pExtraRules <> '' then Args:= Args + ['--enable', pExtraRules];
  var Found: TDLFindings:= TDLJson.Findings(Engine(Args));
  Assert.IsTrue(Found.Parsed, 'lint ' + SideName(pWrong) + ' gave no JSON');
  var ByFile: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  try
    for var Item: TDLFinding in Found.Items do
    begin
      var Name: string:= Item.FilePath.Replace('/', '\').ToLower;
      Name:= Name.Substring(Name.IndexOf('\' + SideName(pWrong) + '\'));
      var Rules: TArray<string>;
      if not ByFile.TryGetValue(Name, Rules) then Rules:= nil;
      ByFile.AddOrSetValue(Name, Rules + [Item.Rule]);
    end;
    for var Example: TRuleExample in FExamples do
      if (Example.NoProof = '') and not NeedsOwnRun(Example) then
      begin
        var All: TArray<string>:= nil;
        for var Source: TExampleSource in ExampleSources(Example, pWrong) do
        begin
          var Rules: TArray<string>;
          var Path: string:= TPath.Combine(FolderOf('', Example, pWrong), Source.FileName);
          if ByFile.TryGetValue('\' + Path.ToLower, Rules) then All:= All + Rules;
        end;
        KeepReports(Example, pWrong, All);
      end;
  finally
    ByFile.Free;
  end;
end;

/// <summary>Lints one side of a file-scope example with the lint configuration of its header.</summary>
procedure TDLTV280ExamplesTest.LintWithConfig(const pExample: TRuleExample; pWrong: Boolean);
begin
  var Args: TArray<string>:= ['lint', FolderOf(FWork, pExample, pWrong), '--json', '--library-db', 'none', '--config', ConfigFile(pExample),
    '--rules-dir', TDLPaths.Repo('rules')];
  var Found: TDLFindings:= TDLJson.Findings(Engine(Args + ExtraRule(pExample)));
  Assert.IsTrue(Found.Parsed, 'lint gave no JSON for ' + pExample.Rule);
  var Rules: TArray<string>:= nil;
  for var Item: TDLFinding in Found.Items do
    Rules:= Rules + [Item.Rule];
  KeepReports(pExample, pWrong, Rules);
end;

/// <summary>The --enable option for a rule that is off by default; empty for the others.</summary>
function TDLTV280ExamplesTest.ExtraRule(const pExample: TRuleExample): TArray<string>;
begin
  Result:= nil;
  if FEnabled.ContainsKey(pExample.Rule) and not FEnabled[pExample.Rule] then Result:= ['--enable', pExample.Rule];
end;

/// <summary>The index of the stand-in library: a few declarations of the RTL, the VCL and FireDAC; built at the first call.</summary>
function TDLTV280ExamplesTest.LibraryIndex: string;
begin
  Result:= TPath.Combine(FWork, 'library.sqlite');
  if not TFile.Exists(Result) then
    Engine(['index', TDLPaths.Repo('tests\fixtures\v280examples28\library'), '--db', Result]);
end;

/// <summary>The configuration file of the example; the empty one when its header names none.</summary>
function TDLTV280ExamplesTest.ConfigFile(const pExample: TRuleExample): string;
begin
  if pExample.Config = '' then Exit(TPath.Combine(FWork, 'empty.json'));
  Result:= TPath.Combine(FWork, 'project\' + pExample.Rule + '\lint.json');
  TFile.WriteAllText(Result, pExample.Config, TEncoding.ASCII);
end;

/// <summary>Indexes one side of an example as a project of its own and runs lint-all on it.</summary>
procedure TDLTV280ExamplesTest.LintProject(const pExample: TRuleExample; pWrong: Boolean);
begin
  var Folder: string:= ProjectFolder(FWork, pExample, pWrong);
  var Units: string:= '';
  var Members: string:= '';
  var Main: string:= '';
  var Project: string:= '';
  for var Source: TExampleSource in ExampleSources(pExample, pWrong) do
    if Source.FileName.EndsWith('.dpr') then
      Main:= Source.FileName
    else if Source.FileName.EndsWith('.dproj') then
      Project:= Source.FileName
    else if Source.FileName.EndsWith('.pas') then
    begin
      Units:= Units + (if Units = '' then '' else ',') + UsesEntry(TPath.Combine(Folder, Source.FileName), Source.FileName);
      Members:= Members + MemberEntry(TPath.Combine(Folder, Source.FileName), Source.FileName);
    end;
  if Main = '' then
  begin
    Main:= 'Example.dpr';
    TFile.WriteAllText(TPath.Combine(Folder, Main), 'program Example;'#13#10#13#10'uses' + Units + ';'#13#10#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  end;
  if Project = '' then
  begin
    if Main <> 'Example.dpr' then Members:= MembersOf(Folder, TFile.ReadAllText(TPath.Combine(Folder, Main), TEncoding.ASCII));
    Project:= TPath.ChangeExtension(Main, '.dproj');
    TFile.WriteAllText(TPath.Combine(Folder, Project), Format(PROJECT_TEXT, [Main, Main, Members]), TEncoding.ASCII);
  end;
  BuildExampleRepository(Folder);
  { the index is where the engine looks for it, so that it finds the settings file of the project next to it }
  var Db: string:= TPath.Combine(TPath.Combine(Folder, '_D-RAG'), TPath.ChangeExtension(Project, '.sqlite'));
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Db));
  var LibDb: string:= if pExample.UsesLibrary then LibraryIndex else 'none';
  Engine(['index', '--project', TPath.Combine(Folder, Project), '--db', Db, '--library-db', LibDb]);
  var Args: TArray<string>:= ['lint-all', '--db', Db, '--json', '--library-db', LibDb, '--config', ConfigFile(pExample), '--rules-dir',
    TDLPaths.Repo('rules')];
  { only an example that is about the program }
  if Main <> 'Example.dpr' then Args:= Args + ['--project', TPath.Combine(Folder, Project)];
  var Found: TDLFindings:= TDLJson.Findings(Engine(Args + ExtraRule(pExample)));
  var Rules: TArray<string>:= nil;
  if not Found.Parsed then Rules:= ['lint-all without a result'];
  for var Item: TDLFinding in Found.Items do
    if (Item.Rule = pExample.Rule) or not MatchStr(Item.Rule, WHOLE_PROGRAM) then Rules:= Rules + [Item.Rule];
  KeepReports(pExample, pWrong, Rules);
end;

/// <summary>The reports of one side, without those of OFF rules that ran for another example.</summary>
function TDLTV280ExamplesTest.ReportsOf(const pExample: TRuleExample; pWrong: Boolean): TArray<string>;
begin
  Result:= nil;
  var Reports: TArray<string>;
  TMonitor.Enter(FReports);
  try
    if not FReports.TryGetValue(SideName(pWrong) + ' ' + pExample.Rule, Reports) then Reports:= ['nothing: it was not linted'];
  finally
    TMonitor.Exit(FReports);
  end;
  for var Rule: string in Reports do
    if (Rule = pExample.Rule) or not FEnabled.ContainsKey(Rule) or FEnabled[Rule] or MatchStr(Rule, RULES_OFF_SINCE_29) then Result:= Result + [Rule];
end;

/// <summary>What is wrong with the reports of one side; '' = nothing.</summary>
class function TDLTV280ExamplesTest.Judge(const pExample: TRuleExample; pWrong: Boolean; const pReports: TArray<string>): string;
begin
  Result:= '';
  var Expected: TArray<string>:= nil;
  if pWrong then Expected:= [pExample.Rule] + pExample.Also;
  for var Rule: string in Expected do
    if not MatchStr(Rule, pReports) then Result:= Result + Format('%s (%s): %s is silent'#13#10, [pExample.Rule, SideName(pWrong), Rule]);
  for var Rule: string in pReports do
    if not MatchStr(Rule, Expected) then Result:= Result + Format('%s (%s): reported by %s'#13#10, [pExample.Rule, SideName(pWrong), Rule]);
end;

function TDLTV280ExamplesTest.Problems(pWrong: Boolean): string;
begin
  var Texts: TArray<string>:= nil;
  for var Example: TRuleExample in FExamples do
    if Example.NoProof = '' then
      Texts:= Texts + [Judge(Example, pWrong, ReportsOf(Example, pWrong))];
  Result:= string.Join('', Texts);
end;

procedure TDLTV280ExamplesTest.WrongIsReportedByItsRuleOnly;
begin
  Assert.IsTrue(Length(FExamples) > 0, 'no example found');
  Assert.AreEqual('', Problems(True));
end;

procedure TDLTV280ExamplesTest.RightIsNotReported;
begin
  Assert.IsTrue(Length(FExamples) > 0, 'no example found');
  Assert.AreEqual('', Problems(False));
end;

/// <summary>Compiles one program or unit in its folder; the lines the compiler complains with, '' = none.</summary>
function TDLTV280ExamplesTest.CompileOne(const pFolder, pSource: string; pWithHints: Boolean): string;
begin
  var OutFolder: string:= TPath.Combine(pFolder, 'dcu');
  TDirectory.CreateDirectory(OutFolder);
  var Run: TDLProcResult:= TDLProcess.Run(FCompiler, ['-Q', '-B', '-NSSystem;Winapi;System.Win;Vcl;Data', '-LUrtl', '-LUdesignide',
    '-U' + STUDIO + '\lib\win64\release;' + STUDIO + '\source\ToolsAPI', '-NU' + OutFolder, '-E' + OutFolder, pSource], pFolder, COMPILE_TIMEOUT_MS);
  Result:= '';
  for var Line: string in Run.StdOut.Split([#13, #10], TStringSplitOptions.ExcludeEmpty) do
    if ContainsText(Line, ' Error: ') or ContainsText(Line, ' Fatal: ')
      or (pWithHints and (ContainsText(Line, ' Hint: ') or ContainsText(Line, ' Warning: '))) then
      Result:= Result + Line + #13#10;
  if (Result = '') and (Run.ExitCode <> 0) then Result:= Run.StdOut;
end;

/// <summary>Compiles the snippets of one side in one program.</summary>
function TDLTV280ExamplesTest.CompileSnippets(pWrong: Boolean): string;
begin
  var Units: string:= '';
  for var Example: TRuleExample in FExamples do
    if Compiles(Example, pWrong) and not CompilesAlone(Example) then
      for var Source: TExampleSource in ExampleSources(Example, pWrong) do
        if Source.FileName.EndsWith('.pas') then
          Units:= Units + (if Units = '' then '' else ',') + #13#10'  ' + TPath.GetFileNameWithoutExtension(Source.FileName) + ' in '''
            + TPath.Combine(FolderOf(FWork, Example, pWrong), Source.FileName) + '''';
  var Folder: string:= TPath.Combine(FWork, 'compile ' + SideName(pWrong));
  TDirectory.CreateDirectory(Folder);
  TFile.WriteAllText(TPath.Combine(Folder, 'AllPairs.dpr'), 'program AllPairs;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses' + Units + ';'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  Result:= CompileOne(Folder, 'AllPairs.dpr', not pWrong);
end;

/// <summary>Compiles both sides of an example with unit names of its own, and keeps the complaints in FComplaints.</summary>
procedure TDLTV280ExamplesTest.CompileAlone(pExample: TRuleExample);
begin
  var Said: string:= '';
  for var Wrong: Boolean:= False to True do
    if Compiles(pExample, Wrong) then
      for var Source: TExampleSource in ExampleSources(pExample, Wrong) do
        if Source.FileName.EndsWith('.pas') or Source.FileName.EndsWith('.dpr') then
          Said:= Said + CompileOne(FolderOf(FWork, pExample, Wrong), Source.FileName, not Wrong);
  if Said = '' then Exit;
  TMonitor.Enter(FReports);
  try
    FComplaints:= FComplaints + pExample.Rule + ': ' + Said;
  finally
    TMonitor.Exit(FReports);
  end;
end;

/// <summary>Compiles both sides of a group of examples, each side as one program.</summary>
/// <returns>False when the compiler complains; then each example of the group is compiled alone, and only that counts.</returns>
function TDLTV280ExamplesTest.CompileTogether(pGroup: Integer; const pExamples: TArray<TRuleExample>): Boolean;
begin
  Result:= True;
  for var Wrong: Boolean:= False to True do
  begin
    var Folder: string:= TPath.Combine(FWork, 'compile group ' + pGroup.ToString + ' ' + SideName(Wrong));
    TDirectory.CreateDirectory(Folder);
    TFile.WriteAllText(TPath.Combine(Folder, 'Group.dpr'), 'program Group;'#13#10'uses' + UnitList(pExamples, Wrong) + ';'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
    Result:= Result and (CompileOne(Folder, 'Group.dpr', not Wrong) = '');
  end;
end;

procedure TDLTV280ExamplesTest.PairsCompile;
begin
  if not TFile.Exists(FCompiler) then
  begin
    Assert.Pass('SKIPPED: no dcc64');
    Exit;
  end;
  FComplaints:= '';
  FPhaseStart:= TThread.GetTickCount64;
  var Groups: TArray<TArray<TRuleExample>>:= GroupsOf(FExamples, SharesProgram);
  var Good: TArray<Boolean>;
  SetLength(Good, Length(Groups));
  InPool(Length(Groups),
    procedure(pIndex: Integer)
    begin
      Good[pIndex]:= CompileTogether(pIndex, Groups[pIndex]);
    end);
  LogTime(Length(Groups).ToString + ' shared programs compiled');
  var Rest: TArray<TRuleExample>:= nil;
  for var Example: TRuleExample in FExamples do
    if CompilesAlone(Example) and not SharesProgram(Example) then Rest:= Rest + [Example];
  for var Group: Integer:= 0 to High(Groups) do
    if not Good[Group] then Rest:= Rest + Groups[Group];
  InPool(Length(Rest),
    procedure(pIndex: Integer)
    begin
      CompileAlone(Rest[pIndex]);
    end);
  LogTime(Length(Rest).ToString + ' examples compiled alone');
  Assert.AreEqual('', CompileSnippets(True) + CompileSnippets(False) + FComplaints);
  LogTime('single units compiled');
end;

procedure TDLTV280ExamplesTest.EveryRuleHasAPairOrIsListed;
begin
  var Bad: string:= '';
  var HasPair: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Listed: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Example: TRuleExample in FExamples do
    begin
      HasPair.Add(Example.Rule, True);
      if not FEnabled.ContainsKey(Example.Rule) then Bad:= Bad + Example.Rule + ': the catalogue has no such rule'#13#10;
    end;
    for var Line: string in TFile.ReadAllLines(TDLPaths.Repo(EXAMPLES_MISSING)) do
    begin
      if Line.StartsWith('#') or (Line = '') then Continue;
      Listed.AddOrSetValue(Line, True);
      if not FEnabled.ContainsKey(Line) then Bad:= Bad + Line + ': in missing.txt, but the catalogue has no such rule'#13#10
      else if HasPair.ContainsKey(Line) then Bad:= Bad + Line + ': has an example, take it out of missing.txt'#13#10;
    end;
    for var Rule: string in FEnabled.Keys do
      if not HasPair.ContainsKey(Rule) and not Listed.ContainsKey(Rule) then
        Bad:= Bad + Rule + ': no example; write docs\examples\rules\' + Rule + '.md (see FORMAT.md)'#13#10;
  finally
    Listed.Free;
    HasPair.Free;
  end;
  Assert.AreEqual('', Bad);
end;

procedure TDLTV280ExamplesTest.GeneratedFilesAreCurrent;
begin
  var Rules: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  var Writer: TOutputWriter:= TOutputWriter.Create(TDLPaths.RepoRoot, True, False);
  try
    BuildRuleExamples(TDLPaths.RepoRoot, Rules, Writer);
    Assert.IsTrue(Length(Writer.ProducedFiles) > 0, 'nothing was rendered');
    Assert.AreEqual('', string.Join(#13#10, Writer.Finish.Changed), 'run featuregen build --all');
  finally
    Writer.Free;
    Rules.Free;
  end;
end;

procedure TDLTV280ExamplesTest.ExplainPrintsThePair;
begin
  var Text: string:= TDLEngine.Run(['explain', EXPLAINED, '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  Assert.IsFalse(Text.Contains('no example recorded'), Text);
  for var Example: TRuleExample in FExamples do
    if Example.Rule = EXPLAINED then
    begin
      Assert.Contains(Text, Example.Why);
      for var Line: string in Example.Wrong[0].Text.Split([#10]) + Example.Right[0].Text.Split([#10]) do
        Assert.Contains(Text, '    ' + Line);
      Exit;
    end;
  Assert.Fail('no example for ' + EXPLAINED);
end;

procedure TDLTV280ExamplesTest.ControlExchangedPairIsRefused;
begin
  for var Example: TRuleExample in FExamples do
  begin
    if Example.NoProof <> '' then Continue;
    Assert.Contains(Judge(Example, True, ReportsOf(Example, False)), Example.Rule + ' is silent');
    Assert.Contains(Judge(Example, False, ReportsOf(Example, True)), 'reported by ' + Example.Rule);
  end;
end;

procedure TDLTV280ExamplesTest.ControlMalformedFileIsRefused(const pBefore, pAfter: string);
begin
  Assert.AreEqual('One;', ParseRuleExample(GOOD_FILE.Replace('~', #13#10), 'a-rule').Wrong[0].Text, 'the correct file');
  Assert.Contains(GOOD_FILE, pBefore);
  var Bad: string:= GOOD_FILE.Replace(pBefore, pAfter).Replace('~', #13#10);
  var Said: string:= '';
  try
    ParseRuleExample(Bad, 'a-rule');
  except
    on E: EFeatureGen do Said:= E.Message;
  end;
  Assert.IsTrue(Said.StartsWith('a-rule: '), 'accepted, or the message names no rule: ' + Said);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280ExamplesTest);

end.