unit DLT.V311chart.UnknownOption;

/// <summary>An option a verb does not take: every verb of the registry says "unknown option --x for verb" and lists its options, without FATAL. The exit
/// code is 3 (owner ruling A14), or 2 for the verbs that always answered 2.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v311chart')]
  TDLV311chartUnknownOptionTest = class
  public
    [SetupFixture] procedure SetupFixture;
    /// <summary>All verbs of features\entries, one run each.</summary>
    [Test] procedure EveryVerbNamesTheOptionAndListsItsOwn;
    /// <summary>An option another verb takes.</summary>
    [Test] procedure AnOptionOfAnotherVerb;
    /// <summary>An option the verb takes, without its value: at the end of the command line.</summary>
    [Test] procedure WithoutItsValue;
    /// <summary>With --json one object: error, message, flag, options.</summary>
    [Test] procedure AsJson;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.Temp;

const
  BOGUS = '--no-such-option';
  EXIT_UNKNOWN = 3;
  EXIT_USAGE = 2;
  { they read their own command line and answer 2 with their usage text }
  USAGE_VERBS: array[0..6] of string = ('ai-credential', 'ask', 'describe', 'init', 'mcp-config', 'migrate-reports', 'protocol');

var
  WorkFolder: string; // the current directory of the runs

procedure TDLV311chartUnknownOptionTest.SetupFixture;
begin
  WorkFolder:= TDLTemp.NewTestDir('v311chart', 'UnknownOption');
end;

{ verb -> its options }
function RegistryVerbs: TObjectDictionary<string, TList<string>>;
begin
  Result:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo('features\entries'), '*.json') do
  begin
    var Root: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(FileName, TEncoding.UTF8));
    try
      var Surfaces: TJSONArray;
      if not Root.TryGetValue<TJSONArray>('surfaces', Surfaces) then
        Continue;
      for var S: TJSONValue in Surfaces do
      begin
        if S.GetValue<string>('type', '') <> 'cli' then
          Continue;
        var Verb: string:= S.GetValue<string>('verb', '');
        var Options: TList<string>;
        if not Result.TryGetValue(Verb, Options) then
        begin
          Options:= TList<string>.Create;
          Result.Add(Verb, Options);
        end;
        var Flags: TJSONArray;
        if S.TryGetValue<TJSONArray>('flags', Flags) then
          for var F: TJSONValue in Flags do
            Options.Add(F.GetValue<string>('name', ''));
      end;
    finally
      Root.Free;
    end;
  end;
end;

{ what is wrong with the answer of one verb; '' = nothing }
function Fault(const pVerb: string; pOptions: TList<string>): string;
begin
  var Args: TArray<string>:= [pVerb, BOGUS];
  if pVerb = 'protocol' then
    Args:= [pVerb, 'status', BOGUS];
  var R: TDLRunResult:= TDLEngine.Run(Args, WorkFolder);
  var Own: Boolean:= TArray.IndexOf<string>(USAGE_VERBS, pVerb) >= 0;
  if R.ExitCode <> (if Own then EXIT_USAGE else EXIT_UNKNOWN) then
    Exit(Format('exit %d', [R.ExitCode]));
  if not R.StdErr.Contains(Format('unknown option %s for %s', [BOGUS, pVerb])) then { protocol: for protocol status }
    Exit('no sentence');
  if R.Both.Contains('FATAL') then
    Exit('FATAL');
  if not Own and not R.StdErr.StartsWith('error[unknown-flag]: ') then
    Exit('no reason token');
  for var O: string in pOptions do
    if not R.StdErr.Contains(O) then
      Exit('option ' + O + ' not listed');
  Result:= '';
end;

procedure TDLV311chartUnknownOptionTest.EveryVerbNamesTheOptionAndListsItsOwn;
const
  VERBS_AT_LEAST = 150;
begin
  var Verbs: TObjectDictionary<string, TList<string>>:= RegistryVerbs;
  try
    Assert.IsTrue(Verbs.Count >= VERBS_AT_LEAST, Format('only %d verbs read from the registry', [Verbs.Count]));
    var Faults: string:= '';
    for var V: TPair<string, TList<string>> in Verbs do
    begin
      var F: string:= Fault(V.Key, V.Value);
      if F <> '' then
        Faults:= Faults + sLineBreak + V.Key + ': ' + F;
    end;
    Assert.AreEqual('', Faults);
  finally
    Verbs.Free;
  end;
end;

procedure TDLV311chartUnknownOptionTest.AnOptionOfAnotherVerb;
begin
  var R: TDLRunResult:= TDLEngine.Run(['font-report', '--db', 'x.sqlite'], WorkFolder);
  Assert.AreEqual(EXIT_UNKNOWN, R.ExitCode);
  Assert.Contains(R.StdErr, 'error[unknown-flag]: unknown option --db for font-report' + sLineBreak +
    'options of font-report: --project, --root, --places, --json, --html, --output');
end;

procedure TDLV311chartUnknownOptionTest.WithoutItsValue;
const
  WANTED = 'error[unknown-flag]: option --db of query needs a value';
begin
  var R: TDLRunResult:= TDLEngine.Run(['query', '--name', 'X', '--db'], WorkFolder);
  Assert.AreEqual(EXIT_UNKNOWN, R.ExitCode);
  Assert.Contains(R.StdErr, WANTED);
  Assert.DoesNotContain(R.StdErr, 'unknown option');
end;

procedure TDLV311chartUnknownOptionTest.AsJson;
begin
  var R: TDLRunResult:= TDLEngine.Run(['font-report', '--json', BOGUS], WorkFolder);
  Assert.AreEqual(EXIT_UNKNOWN, R.ExitCode);
  Assert.AreEqual('', R.StdOut.Trim);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdErr);
  try
    Assert.IsNotNull(J, R.StdErr);
    Assert.AreEqual('unknown-flag', J.GetValue<string>('error', ''));
    Assert.AreEqual(BOGUS, J.GetValue<string>('flag', ''));
    Assert.AreEqual('--project', J.GetValue<string>('options[0]', ''));
  finally
    J.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311chartUnknownOptionTest);

end.