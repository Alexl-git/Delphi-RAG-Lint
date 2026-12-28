unit DLT.V311rules.SystemCalls;

/// <summary>The seven rules of 2.11 about calls of Windows and the RTL, on the project tests\lint-project\systemcalls.</summary>
/// <remarks>A line marked // HIT must carry the rule of its unit in lint-all; every other line must not. The unmarked routines are the
/// counter-cases. Category v311rules.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the rules.</summary>
  [TestFixture]
  [Category('v311rules')]
  TDLTV311SystemCallsTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    function Run(const pMore: TArray<string>): string;
    procedure CheckUnit(const pRule, pUnit: string);
  public
    /// <summary>Copies and indexes the project once and runs lint-all with the rules named.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>file-read-locks-others reports both stream classes and FileOpen; silent with a share mode, for writing, for a file the routine wrote
    /// itself, in test code, and for a routine of the project that is called FileOpen.</summary>
    [Test]
    procedure ReadLocksFile;
    /// <summary>registry-read-needs-admin reports a variable, a with block and only the machine key of two; silent for a key of the user, KEY_READ,
    /// OpenKeyReadOnly, a set Access, a write, and an object handed on.</summary>
    [Test]
    procedure RegistryRead;
    /// <summary>process-handles-not-closed reports none closed, one closed, and a handle only waited for; silent when both are closed, also in a with block,
    /// when the record or a handle is handed on, and for a record of the caller.</summary>
    [Test]
    procedure ProcessHandles;
    /// <summary>handle-tested-wrongly reports a variable and a direct call, both kinds of failure value; silent for the right value, for both tested, for a
    /// value turned into 0 first, and for > 0 of an Integer.</summary>
    [Test]
    procedure HandleTests;
    /// <summary>count-never-negative reports a field, Length and a turned comparison; silent for bounds that can fail and for a class of the project.</summary>
    [Test]
    procedure CountTests;
    /// <summary>indexof-skips-first reports three lists; silent for the right bounds and for a text.</summary>
    [Test]
    procedure IndexTests;
    /// <summary>key-state-tested-wrongly reports 0 and 1; silent for the sign, for a mask and for the lamp of Caps Lock.</summary>
    [Test]
    procedure KeyStates;
    /// <summary>The messages name the call, the open handles and the root key.</summary>
    [Test]
    procedure Messages;
    /// <summary>The registry and process rules find the same lines in one file without an index: they read the types from the source.</summary>
    [Test]
    procedure WithoutIndex;
    /// <summary>A lint-all without --enable reports the two rules that are on and none of the five that are off.</summary>
    [Test]
    procedure DefaultsOfTheRules;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA          = 'v311rules';
  FIXTURE       = 'tests\lint-project\systemcalls';
  RULE_FILE     = 'file-read-locks-others';
  RULE_REGISTRY = 'registry-read-needs-admin';
  RULE_PROCESS  = 'process-handles-not-closed';
  RULE_HANDLE   = 'handle-tested-wrongly';
  RULE_COUNT    = 'count-never-negative';
  RULE_INDEX    = 'indexof-skips-first';
  RULE_KEY      = 'key-state-tested-wrongly';
  ON_RULES : array[0..1] of string = (RULE_FILE, RULE_REGISTRY);
  OFF_RULES: array[0..4] of string = (RULE_PROCESS, RULE_HANDLE, RULE_COUNT, RULE_INDEX, RULE_KEY);
  MARK_HIT      = '// HIT';
  SHOWN_CHARS   = 200;

/// <summary>The findings of pRule as `unit:line`, sorted, each once; pMessages gets their messages, one per line.</summary>
function FindingLines(const pJson, pRule: string; out pMessages: string): string;
begin
  pMessages:= '';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Lines: TList<string>:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
    begin
      if F.GetValue<string>('rule', '') <> pRule then Continue;
      pMessages:= pMessages + F.GetValue<string>('message', '') + sLineBreak;
      var Line: string:= Format('%s:%.4d', [TPath.GetFileNameWithoutExtension(F.GetValue<string>('file_path', '')), F.GetValue<Integer>('start_line', 0)]);
      if not Lines.Contains(Line) then Lines.Add(Line);
    end;
    Lines.Sort;
    Result:= string.Join(' ', Lines.ToArray);
  finally
    Lines.Free;
    Doc.Free;
  end;
end;

/// <summary>The marked lines of pUnit, in the form of FindingLines.</summary>
function MarkedLines(const pUnit: string): string;
begin
  Result:= '';
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].EndsWith(MARK_HIT) then Result:= Trim(Format('%s %s:%.4d', [Result, pUnit, I + 1]));
  Assert.IsTrue(Result <> '', pUnit + ' has marks');
end;

function TDLTV311SystemCallsTest.Run(const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--library-db', 'none', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
  Result:= TDLEngine.Run(Arguments + pMore, FWork).StdOut;
end;

procedure TDLTV311SystemCallsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
  FAll:= Run(['--enable', string.Join(',', ON_RULES) + ',' + string.Join(',', OFF_RULES)]);
end;

procedure TDLTV311SystemCallsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV311SystemCallsTest.CheckUnit(const pRule, pUnit: string);
begin
  var Texts: string;
  Assert.AreEqual(MarkedLines(pUnit), FindingLines(FAll, pRule, Texts), pRule + ': lint-all');
end;

procedure TDLTV311SystemCallsTest.ReadLocksFile;
begin
  // positive-control: file-read-locks-others
  CheckUnit(RULE_FILE, 'uFiles');
end;

procedure TDLTV311SystemCallsTest.RegistryRead;
begin
  // positive-control: registry-read-needs-admin
  CheckUnit(RULE_REGISTRY, 'uRegistry');
end;

procedure TDLTV311SystemCallsTest.ProcessHandles;
begin
  // positive-control: process-handles-not-closed
  CheckUnit(RULE_PROCESS, 'uProcess');
end;

procedure TDLTV311SystemCallsTest.HandleTests;
begin
  // positive-control: handle-tested-wrongly
  CheckUnit(RULE_HANDLE, 'uHandles');
end;

procedure TDLTV311SystemCallsTest.CountTests;
begin
  // positive-control: count-never-negative
  CheckUnit(RULE_COUNT, 'uCounts');
end;

procedure TDLTV311SystemCallsTest.IndexTests;
begin
  // positive-control: indexof-skips-first
  CheckUnit(RULE_INDEX, 'uIndexes');
end;

procedure TDLTV311SystemCallsTest.KeyStates;
begin
  // positive-control: key-state-tested-wrongly
  CheckUnit(RULE_KEY, 'uKeys');
end;

procedure TDLTV311SystemCallsTest.Messages;
begin
  var Texts: string;
  FindingLines(FAll, RULE_PROCESS, Texts);
  Assert.Contains(Texts, 'CreateProcess: nobody closes hProcess and hThread of Proc.');
  Assert.Contains(Texts, 'CreateProcess: nobody closes hThread of Proc.');
  FindingLines(FAll, RULE_REGISTRY, Texts);
  Assert.Contains(Texts, 'asks for write access to HKEY_CLASSES_ROOT');
  FindingLines(FAll, RULE_HANDLE, Texts);
  Assert.Contains(Texts, 'CreateMutex returns 0 when it fails');
  Assert.Contains(Texts, 'FileOpen returns INVALID_HANDLE_VALUE (-1) when it fails');
  FindingLines(FAll, RULE_COUNT, Texts);
  Assert.Contains(Texts, 'FNames.Count is never below 0, so this comparison is always True.');
  Assert.Contains(Texts, 'Length(S) is never below 0, so this comparison is always False.');
end;

procedure TDLTV311SystemCallsTest.WithoutIndex;
const
  RULES: array[0..1] of string = (RULE_REGISTRY, RULE_PROCESS);
  UNITS: array[0..1] of string = ('uRegistry', 'uProcess');
begin
  for var I: Integer:= 0 to High(RULES) do
  begin
    var Texts: string;
    var Found: string:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'src\' + UNITS[I] + '.pas'), '--rule', RULES[I], '--json', '--library-db', 'none', '--config',
      TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
    Assert.AreEqual(MarkedLines(UNITS[I]), FindingLines(Found, RULES[I], Texts), RULES[I]);
  end;
end;

// positive-control: the other tests see the findings of the same project with the rules named
procedure TDLTV311SystemCallsTest.DefaultsOfTheRules;
begin
  var Texts: string;
  var Plain: string:= Run([]);
  for var R: string in OFF_RULES do Assert.AreEqual('', FindingLines(Plain, R, Texts), R);
  for var R: string in ON_RULES do Assert.AreEqual(FindingLines(FAll, R, Texts), FindingLines(Plain, R, Texts), R);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311SystemCallsTest);

end.
