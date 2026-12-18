unit DLT.V170console.Catalog;

/// <summary>The DL Console's command source and verb tree (Catalog) and the table of writing commands (Writes).</summary>
/// <remarks>White-box on DRagLint.Console.Catalog and DRagLint.Console.Writes; the last Writes test reads the help of
/// the real engine (TDLPaths.EngineExe): every verb that has an --apply flag must ask. Category v170console.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>console-commands.json, the --help fallback, the groups.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV170ConsoleCatalogTest = class
  strict private
    FWork: string;
  public
    /// <summary>Makes a scratch folder that plays the engine folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>A verb of the JSON gets words, group, usage, help and typed parameters.</summary>
    [Test] procedure Json_FillsTheForm;
    /// <summary>Text that is not the JSON, or names no verb, gives nil and never raises.</summary>
    [Test] procedure Json_InvalidGivesNil;
    /// <summary>The file beside the engine wins over the help.</summary>
    [Test] procedure Load_PrefersJsonBesideEngine;
    /// <summary>No file, or a bad one: the help is parsed.</summary>
    [Test] procedure Load_FallsBackToHelp;
    /// <summary>The first word groups when two forms share it; singles go to Other, last; a form's Group wins.</summary>
    [Test] procedure Groups_ByFirstWordAndOther;
    /// <summary>The filter keeps matching forms only and drops empty groups.</summary>
    [Test] procedure Groups_Filter;
  end;

  /// <summary>Which commands ask before they run.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV170ConsoleWritesTest = class
  public
    /// <summary>--apply writes, unless --dry-run says otherwise.</summary>
    [Test] procedure Apply_Writes_DryRunDoesNot;
    /// <summary>Verb rules: format rewrites; --dry-run does not; a plain query reads.</summary>
    [Test] procedure Verbs_FormatAndReads;
    /// <summary>A quoted word is a value: it is never a flag.</summary>
    [Test] procedure QuotedWordIsNoFlag;
    /// <summary>The table is data: every row has a reason; the reason comes back.</summary>
    [Test] procedure Table_RowsHaveReasons;
    /// <summary>On the real engine: every usage line with --apply asks once --apply is given and not before.</summary>
    [Test] procedure RealHelp_EveryApplyAsks;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Console.Model,
  DRagLint.Console.Catalog,
  DRagLint.Console.Writes,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  JSON_ONE = '{"verbs":[{"verb":"query find-callers","group":"Query","usage":"query find-callers --name <Bar> '
    + '[--db <file.sqlite>] [--kind a|b] [--json] <file>...","summary":"Who calls Bar.","params":['
    + '{"name":"--name","arg":"<Bar>","kind":"value","required":true},'
    + '{"name":"--db","arg":"<file.sqlite>","kind":"db"},'
    + '{"name":"--kind","arg":"a|b","kind":"enum","values":["a","b"]},'
    + '{"name":"--json","kind":"switch"},'
    + '{"name":"","arg":"<file>","kind":"path-file","required":true,"repeatable":true}]}]}';
  JSON_TWO = '{"verbs":[{"verb":"zzz json-verb","group":"Json","usage":"zzz json-verb","summary":"","params":[]}]}';
  HELP_TEXT = 'Usage:'#13#10'  drag-lint helpverb --x <v>'#13#10;
  ENGINE_FILE = 'drag-lint.exe';

procedure TDLTV170ConsoleCatalogTest.SetupFixture;
begin
  FWork := TDLTemp.NewTestDir('V170ConsoleCatalog', 'fixture');
end;

procedure TDLTV170ConsoleCatalogTest.Json_FillsTheForm;
var
  Forms: TArray<TDLCommandForm>;
  F: TDLCommandForm;
begin
  Forms := ParseCommandsJson(JSON_ONE);
  Assert.AreEqual<Integer>(1, Length(Forms));
  F := Forms[0];
  Assert.AreEqual('query find-callers', F.Words);
  Assert.AreEqual('Query', F.Group);
  Assert.AreEqual('Who calls Bar.', F.Help);
  Assert.Contains(F.Usage, '--name <Bar>');
  Assert.AreEqual<Integer>(5, Length(F.Params));
  Assert.AreEqual('--name', F.Params[0].Flag);
  Assert.IsTrue(F.Params[0].Kind = pkText, 'value is text');
  Assert.IsFalse(F.Params[0].Optional, 'required');
  Assert.IsTrue(F.Params[1].Kind = pkDb, 'db');
  Assert.IsTrue(F.Params[1].Optional, 'db is optional');
  Assert.IsTrue(F.Params[2].Kind = pkEnum, 'enum');
  Assert.AreEqual('a,b', string.Join(',', F.Params[2].Choices));
  Assert.IsTrue(F.Params[3].Kind = pkSwitch, 'switch');
  Assert.AreEqual('', F.Params[4].Flag);
  Assert.IsTrue(F.Params[4].Kind = pkFile, 'positional file');
  Assert.IsTrue(F.Params[4].Repeatable, 'repeatable');
  Assert.AreEqual('query find-callers --name Bar', BuildArgs(F, ['Bar', '', '', '', '']));
end;

procedure TDLTV170ConsoleCatalogTest.Json_InvalidGivesNil;
begin
  Assert.AreEqual<Integer>(0, Length(ParseCommandsJson('')));
  Assert.AreEqual<Integer>(0, Length(ParseCommandsJson('{ not json')));
  Assert.AreEqual<Integer>(0, Length(ParseCommandsJson('[1,2]')));
  Assert.AreEqual<Integer>(0, Length(ParseCommandsJson('{"verbs":[]}')));
  Assert.AreEqual<Integer>(0, Length(ParseCommandsJson('{"verbs":[{"usage":"x"}]}')));
end;

procedure TDLTV170ConsoleCatalogTest.Load_PrefersJsonBesideEngine;
var
  Dir, Engine: string;
  Forms: TArray<TDLCommandForm>;
begin
  Dir := TPath.Combine(FWork, 'withjson');
  TDirectory.CreateDirectory(Dir);
  Engine := TPath.Combine(Dir, ENGINE_FILE);
  Assert.AreEqual(TPath.Combine(Dir, 'console-commands.json'), CommandsFileFor(Engine));
  TFile.WriteAllText(CommandsFileFor(Engine), JSON_TWO);
  Forms := LoadForms(Engine, HELP_TEXT);
  Assert.AreEqual<Integer>(1, Length(Forms));
  Assert.AreEqual('zzz json-verb', Forms[0].Words);
end;

procedure TDLTV170ConsoleCatalogTest.Load_FallsBackToHelp;
var
  Dir, Engine: string;
  Forms: TArray<TDLCommandForm>;
begin
  Dir := TPath.Combine(FWork, 'nojson');
  TDirectory.CreateDirectory(Dir);
  Engine := TPath.Combine(Dir, ENGINE_FILE);
  Forms := LoadForms(Engine, HELP_TEXT);
  Assert.AreEqual<Integer>(1, Length(Forms));
  Assert.AreEqual('helpverb', Forms[0].Words);
  TFile.WriteAllText(CommandsFileFor(Engine), '{ broken');
  Forms := LoadForms(Engine, HELP_TEXT);
  Assert.AreEqual('helpverb', Forms[0].Words, 'a bad file falls back');
  Assert.AreEqual<Integer>(0, Length(LoadForms(Engine, '')), 'no file, no help');
end;

function Pair(const pWords, pGroup: string): TDLCommandForm;
begin
  Result := Default(TDLCommandForm);
  Result.Words := pWords;
  Result.Usage := pWords;
  Result.Group := pGroup;
end;

procedure TDLTV170ConsoleCatalogTest.Groups_ByFirstWordAndOther;
var
  G: TArray<TDLGroup>;
begin
  G := BuildGroups([Pair('query find-callers', ''), Pair('lint', ''), Pair('query --name', ''), Pair('repo backup', ''),
    Pair('repo check', ''), Pair('solo', ''), Pair('custom', 'Mine')], '');
  Assert.AreEqual<Integer>(4, Length(G));
  Assert.AreEqual('query', G[0].Name);
  Assert.AreEqual('0,2', string.Join(',', [G[0].Items[0].ToString, G[0].Items[1].ToString]));
  Assert.AreEqual('repo', G[1].Name);
  Assert.AreEqual('Mine', G[2].Name);
  Assert.AreEqual<Integer>(1, Length(G[2].Items));
  Assert.AreEqual('Other', G[3].Name, 'Other last');
  Assert.AreEqual<Integer>(2, Length(G[3].Items), 'lint and solo');
end;

procedure TDLTV170ConsoleCatalogTest.Groups_Filter;
var
  G: TArray<TDLGroup>;
begin
  G := BuildGroups([Pair('query find-callers', ''), Pair('query --name', ''), Pair('repo backup', ''),
    Pair('repo check', '')], 'CHECK');
  Assert.AreEqual<Integer>(1, Length(G));
  Assert.AreEqual('repo', G[0].Name);
  Assert.AreEqual<Integer>(1, Length(G[0].Items));
  Assert.AreEqual<Integer>(3, G[0].Items[0], 'index into the whole array');
end;

procedure TDLTV170ConsoleWritesTest.Apply_Writes_DryRunDoesNot;
begin
  Assert.IsTrue(WriteReason('lint --in "C:\a b\u.pas" --fix --apply') <> '', 'apply');
  Assert.AreEqual('', WriteReason('lint --in u.pas --fix'), 'dry run by default');
  Assert.AreEqual('', WriteReason('rename --kind symbol --name A --to B --apply --dry-run'), 'dry-run wins');
end;

procedure TDLTV170ConsoleWritesTest.Verbs_FormatAndReads;
begin
  Assert.IsTrue(WriteReason('format u.pas') <> '', 'format rewrites');
  Assert.AreEqual('', WriteReason('format u.pas --dry-run'));
  Assert.IsTrue(WriteReason('repo backup purge --keep 3 --apply') <> '');
  Assert.AreEqual('', WriteReason('query --name SmallHello --db x.sqlite --json'));
  Assert.AreEqual('', WriteReason('index --project a.dproj --db x.sqlite'), 'index is the everyday work');
  Assert.AreEqual('', WriteReason(''));
end;

procedure TDLTV170ConsoleWritesTest.QuotedWordIsNoFlag;
begin
  Assert.AreEqual('', WriteReason('query --text "--apply" --db x.sqlite'));
end;

procedure TDLTV170ConsoleWritesTest.Table_RowsHaveReasons;
var
  Rules: TArray<TDLWriteRule>;
begin
  Rules := WriteRules;
  Assert.IsTrue(Length(Rules) >= 5, 'the table has rows');
  for var R: TDLWriteRule in Rules do
    Assert.IsTrue(R.Reason <> '', 'reason of ' + R.Words + ' ' + R.Flag);
  Assert.Contains(WriteReason('x --apply'), '--apply');
end;

procedure TDLTV170ConsoleWritesTest.RealHelp_EveryApplyAsks;
var
  R: TDLProcResult;
  Forms: TArray<TDLCommandForm>;
  Seen, I: Integer;
  Values: TArray<string>;
begin
  R := TDLProcess.Run(TDLPaths.EngineExe, ['--help']);
  Forms := ParseEngineHelp(R.StdOut);
  Seen := 0;
  for var F: TDLCommandForm in Forms do
  begin
    I := F.IndexOf('--apply');
    if I < 0 then
      Continue;
    Inc(Seen);
    Values := nil;  { a fresh array: SetLength alone keeps the values of the form before }
    SetLength(Values, Length(F.Params));
    Assert.AreEqual('', WriteReason(BuildArgs(F, Values)), 'no --apply: ' + F.Words);
    Values[I] := '1';
    Assert.IsTrue(WriteReason(BuildArgs(F, Values)) <> '', 'with --apply: ' + F.Words);
  end;
  Assert.IsTrue(Seen >= 20, 'the real help has many --apply verbs; seen ' + Seen.ToString);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV170ConsoleCatalogTest);
  TDUnitX.RegisterTestFixture(TDLTV170ConsoleWritesTest);

end.