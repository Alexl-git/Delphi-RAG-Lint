unit DLT.V318false.Rules;

/// <summary>2.18 FALSE318B: wrong findings of four opt-in rules, on the units of tests\lint-project\genfalse.</summary>
/// <remarks>A line marked // HIT rule must be reported by that rule and no other line may be. The unmarked places are the findings that were
/// wrong, the marked ones the true findings beside them. Category v318false.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of speculative-generality, boolean-flag-parameter and unsafe-typecast-without-is; counts of own-class-member-count.</summary>
  [TestFixture]
  [Category('v318false')]
  TDLTV318FalseRulesTest = class
  strict private
    FWork: string;
    function LintAll(const pFolder, pRule: string): string;
  public
    /// <summary>Copies and indexes the units once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all reports the marked lines of the rule and no other.</summary>
    /// <param name="pRule">The rule; every unit of the folder counts.</param>
    [Test]
    [TestCase('flag', 'boolean-flag-parameter')]
    [TestCase('cast', 'unsafe-typecast-without-is')]
    [TestCase('heir', 'speculative-generality')]
    procedure MarkedLinesOnly(const pRule: string);
    /// <summary>own-class-member-count counts a property, its field and its accessors once, and no property that is only published again.</summary>
    [Test] procedure MembersCountedOnce;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Generics.Collections, System.RegularExpressions,
  DLT.Engine, DLT.Paths, DLT.WorkDir;

const
  AREA = 'v318false';
  FIXTURE = 'tests\lint-project\genfalse';

{ The marks of pRule in all units of the fixture as `unit:line`, sorted. }
function MarksOf(const pRule: string): string;
begin
  var Marks: TArray<string>:= nil;
  for var Path: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE), '*.pas') do
  begin
    var Text: TArray<string>:= TFile.ReadAllLines(Path);
    for var I: Integer:= 0 to High(Text) do
      if Text[I].EndsWith('// HIT ' + pRule) then Marks:= Marks + [Format('%s:%.4d', [TPath.GetFileNameWithoutExtension(Path), I + 1])];
  end;
  TArray.Sort<string>(Marks);
  Result:= string.Join(' ', Marks);
end;

{ The findings of a --json answer in the form of MarksOf. }
function FindingsIn(const pJson: string): string;
begin
  var Lines: TArray<string>:= nil;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson);
    for var Finding: TJSONValue in TJSONArray(Doc) do
      Lines:= Lines + [Format('%s:%.4d', [TPath.GetFileNameWithoutExtension(Finding.GetValue<string>('file_path', '')), Finding.GetValue<Integer>('start_line', 0)])];
  finally
    Doc.Free;
  end;
  TArray.Sort<string>(Lines);
  Result:= string.Join(' ', Lines);
end;

{ pCount lines, the text pLine with 1, 2 .. for %0:d. }
function Numbered(pCount: Integer; const pLine: string): string;
begin
  var Lines: TArray<string>:= nil;
  for var I: Integer:= 1 to pCount do Lines:= Lines + [Format(pLine, [I]) + sLineBreak];
  Result:= string.Join('', Lines);
end;

function TDLTV318FalseRulesTest.LintAll(const pFolder, pRule: string): string;
begin
  var Db: string:= TPath.Combine(FWork, pFolder + '.sqlite');
  TDLEngine.Run(['index', TPath.Combine(FWork, pFolder), '--db', Db], FWork);
  Result:= TDLEngine.Run(['lint-all', '--quiet', '--db', Db, '--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules'), '--rule', pRule], FWork).StdOut;
end;

procedure TDLTV318FalseRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
end;

procedure TDLTV318FalseRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

// positive-control: each rule has marked lines, true findings
procedure TDLTV318FalseRulesTest.MarkedLinesOnly(const pRule: string);
begin
  var Marks: string:= MarksOf(pRule);
  Assert.AreNotEqual('', Marks, 'the rule has marks');
  Assert.AreEqual(Marks, FindingsIn(LintAll('src', pRule)));
end;

// positive-control: TMany has 61 methods and is reported with this number
procedure TDLTV318FalseRulesTest.MembersCountedOnce;
const
  COLUMNS = 22;
  REPUBLISHED = 61;
  METHODS = 61;
begin
  var Row: string:= Numbered(COLUMNS, '    fCol%0:d: Integer;');
  var Getters: string:= Numbered(COLUMNS, '    function GetCol%0:d: Integer; virtual; abstract;'#13#10'    procedure SetCol%0:d(pValue: Integer); virtual; abstract;');
  var Props: string:= Numbered(COLUMNS, '    property Col%0:d: Integer read GetCol%0:d write SetCol%0:d;');
  var Base: string:= Numbered(REPUBLISHED, '    property P%0:d: Integer read FValue;');
  var Again: string:= Numbered(REPUBLISHED, '    property P%0:d;');
  var Many: string:= Numbered(METHODS, '    procedure Do%0:d; virtual; abstract;');
  var Folder: string:= TPath.Combine(FWork, 'members');
  TDirectory.CreateDirectory(Folder);
  TFile.WriteAllText(TPath.Combine(Folder, 'uMembers.pas'), 'unit uMembers;'#13#10'interface'#13#10'type'#13#10 +
    '  TRow = class'#13#10'  private'#13#10 + Row + '  protected'#13#10 + Getters + '  public'#13#10 + Props + '  end;'#13#10 +
    '  TBase = class'#13#10'  private'#13#10'    FValue: Integer;'#13#10'  protected'#13#10 + Base + '  end;'#13#10 +
    '  TAgain = class(TBase)'#13#10'  published'#13#10 + Again + '  end;'#13#10 +
    '  TMany = class'#13#10'  public'#13#10 + Many + '  end;'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  var Texts: TArray<string>:= nil;
  for var Found: TMatch in TRegEx.Matches(LintAll('members', 'own-class-member-count'), '\w+ has \d+ members') do Texts:= Texts + [Found.Value];
  Assert.AreEqual('TBase has 61 members; TMany has 61 members', string.Join('; ', Texts));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318FalseRulesTest);

end.
