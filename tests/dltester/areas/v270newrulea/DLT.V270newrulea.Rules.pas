unit DLT.V270newrulea.Rules;

/// <summary>The three project rules of 2.7 NEWRULE27-A.</summary>
/// <remarks>Each fixture folder under tests\lint-project is indexed on its own, then lint-all runs with an empty config. A
/// line marked // HIT must carry the rule, every other line of the folder must not: the unmarked declarations are the
/// negative controls, named in the comments of the fixtures. Category v270newrulea.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines, messages, default state and the answer without a usable index.</summary>
  [TestFixture]
  [Category('v270newrulea')]
  TDLTV270NewRuleATest = class
  public
    /// <summary>field-written-never-read reports exactly the HIT lines.</summary>
    [Test]
    procedure FieldNeverReadHitLinesOnly;
    /// <summary>Five equal dead fields are one finding that counts the other four classes.</summary>
    [Test]
    procedure EqualFieldsAreOneFinding;
    /// <summary>reset-misses-field reports exactly the HIT lines.</summary>
    [Test]
    procedure ResetMissesHitLinesOnly;
    /// <summary>The message names the field left out.</summary>
    [Test]
    procedure ResetMessageNamesTheField;
    /// <summary>override-changes-default-param reports exactly the HIT lines, across units.</summary>
    [Test]
    procedure OverrideDefaultHitLinesOnly;
    /// <summary>A base method that only the platform library index declares is compared too; without a library there is
    /// no finding.</summary>
    [Test]
    procedure OverrideDefaultReadsTheLibrary;
    /// <summary>A lint-all without --rule reports a rule exactly when the catalog says it is ON.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFixture">Fixture folder with a finding of the rule.</param>
    /// <param name="pOn">True when the rule ships ON.</param>
    [Test]
    [TestCase('field', 'field-written-never-read,v270-field-never-read,True')]
    [TestCase('reset', 'reset-misses-field,v270-reset-misses,False')]
    [TestCase('override', 'override-changes-default-param,v270-override-default,False')]
    procedure DefaultState(const pRule, pFixture: string; pOn: Boolean);
    /// <summary>lint of one file without an index says that the project rules did not run.</summary>
    [Test]
    procedure WithoutIndexSaysSo;
    /// <summary>An index without access modes gives one NOT RUN finding, not an empty answer.</summary>
    /// <param name="pRule">Rule id.</param>
    [Test]
    [TestCase('field', 'field-written-never-read')]
    [TestCase('reset', 'reset-misses-field')]
    procedure OldIndexSaysSo(const pRule: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Def,
  FireDAC.DApt,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA          = 'v270newrulea';
  RULE_FIELD    = 'field-written-never-read';
  RULE_RESET    = 'reset-misses-field';
  RULE_OVERRIDE = 'override-changes-default-param';
  FIX_FIELD     = 'v270-field-never-read';
  FIX_RESET     = 'v270-reset-misses';
  FIX_OVERRIDE  = 'v270-override-default';
  UNIT_GROUP    = 'uFieldGroup.pas';
  UNIT_RESET    = 'uResetMisses.pas';
  HIT_MARK      = '// HIT';
  MARK_COMMENT  = 'HIT marks';
  SHOWN_CHARS   = 200;

type
  { place 'unit.pas:line' -> message }
  TFindings = TDictionary<string, string>;

function Sorted(const pPlaces: TArray<string>): string;
begin
  var Copied: TArray<string>:= Copy(pPlaces);
  TArray.Sort<string>(Copied);
  Result:= string.Join(' ', Copied);
end;

function FindingsOf(const pJson, pRule: string): TFindings;
begin
  Result:= TFindings.Create;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
      if F.GetValue<string>('rule', '') = pRule then
        Result.AddOrSetValue(ExtractFileName(F.GetValue<string>('file_path', '')) + ':' + IntToStr(F.GetValue<Integer>('start_line', 0)),
          F.GetValue<string>('message', ''));
  finally
    Doc.Free;
  end;
end;

{ The marked places of a fixture folder. }
function HitPlaces(const pFixture: string): string;
begin
  var Hits: TArray<string>:= nil;
  for var Path: string in TDirectory.GetFiles(TDLPaths.Repo('tests\lint-project\' + pFixture), '*.pas') do
  begin
    var Text: TArray<string>:= TFile.ReadAllLines(Path);
    for var I: Integer:= 0 to High(Text) do
      if Text[I].Contains(HIT_MARK) and not Text[I].Contains(MARK_COMMENT) then
        Hits:= Hits + [ExtractFileName(Path) + ':' + IntToStr(I + 1)];
  end;
  Result:= Sorted(Hits);
  Assert.IsTrue(Result <> '', 'fixture has HIT marks');
end;

{ Indexes a copy of a fixture folder; the answer is the index file. }
function IndexFixture(const pWork, pFixture: string): string;
begin
  var Src: string:= TPath.Combine(pWork, 'src');
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\' + pFixture), Src);
  TFile.WriteAllText(TPath.Combine(pWork, 'empty.json'), '{}', TEncoding.ASCII);
  Result:= TPath.Combine(pWork, 'm.sqlite');
  TDLEngine.Run(['index', Src, '--db', Result], pWork);
end;

{ lint-all over an index; pRule <> '' adds --rule. }
function LintIndex(const pWork, pDb, pRule: string; const pMore: TArray<string> = nil): string;
begin
  var Args: TArray<string>:= ['lint-all', '--db', pDb, '--json', '--quiet', '--config', TPath.Combine(pWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules')] + pMore;
  if pRule <> '' then Args:= Args + ['--rule', pRule];
  Result:= TDLEngine.Run(Args, pWork).StdOut;
end;

procedure CheckHits(const pFixture, pRule: string);
begin
  var Work: string:= TDLWorkDir.New(AREA);
  try
    var Found: TFindings:= FindingsOf(LintIndex(Work, IndexFixture(Work, pFixture), pRule), pRule);
    try
      Assert.AreEqual(HitPlaces(pFixture), Sorted(Found.Keys.ToArray), pRule + ': findings vs HIT marks');
    finally
      Found.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

{ The message of the only finding of pRule in pUnit whose message contains pText; '' when none. }
function MessageWith(const pFixture, pRule, pUnit, pText: string): string;
begin
  Result:= '';
  var Work: string:= TDLWorkDir.New(AREA);
  try
    var Found: TFindings:= FindingsOf(LintIndex(Work, IndexFixture(Work, pFixture), pRule), pRule);
    try
      for var Pair in Found do
        if Pair.Key.StartsWith(pUnit) and Pair.Value.Contains(pText) then Result:= Result + Pair.Value;  // dl:ok concat-in-loop@56e1 -- REVIEWED 2026-12-24 NEWRULE27-A: at most a few messages of one fixture
    finally
      Found.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

// positive-control: field-written-never-read
procedure TDLTV270NewRuleATest.FieldNeverReadHitLinesOnly;
begin
  CheckHits(FIX_FIELD, RULE_FIELD);
end;

procedure TDLTV270NewRuleATest.EqualFieldsAreOneFinding;
begin
  var Msg: string:= MessageWith(FIX_FIELD, RULE_FIELD, UNIT_GROUP, 'FTableName');
  Assert.Contains(Msg, 'Field TGen1.FTableName is assigned', 'anchored on the first class');
  Assert.Contains(Msg, 'in 4 more classes (TGen2, TGen3, TGen4, ..)', 'the others are counted and named');
end;

// positive-control: reset-misses-field
procedure TDLTV270NewRuleATest.ResetMissesHitLinesOnly;
begin
  CheckHits(FIX_RESET, RULE_RESET);
end;

procedure TDLTV270NewRuleATest.ResetMessageNamesTheField;
begin
  Assert.Contains(MessageWith(FIX_RESET, RULE_RESET, UNIT_RESET, 'TMissesOne'), 'TMissesOne.Initialize sets 3 of 4 fields but not FName', 'message');
end;

// positive-control: override-changes-default-param
procedure TDLTV270NewRuleATest.OverrideDefaultHitLinesOnly;
begin
  CheckHits(FIX_OVERRIDE, RULE_OVERRIDE);
end;

procedure TDLTV270NewRuleATest.OverrideDefaultReadsTheLibrary;
begin
  var Work: string:= TDLWorkDir.New(AREA);
  try
    { the base unit alone stands in for the platform library, the child unit alone for the project }
    var Fixture: string:= TDLPaths.Repo('tests\lint-project\' + FIX_OVERRIDE + '\');
    var LibDb: string:= TPath.Combine(Work, 'lib.sqlite');
    var Db   : string:= TPath.Combine(Work, 'm.sqlite');
    for var Part: string in TArray<string>.Create('Base', 'Child') do
    begin
      var Folder: string:= TPath.Combine(Work, Part);
      TDirectory.CreateDirectory(Folder);
      TFile.Copy(Fixture + 'uDefault' + Part + '.pas', TPath.Combine(Folder, 'uDefault' + Part + '.pas'));
      TDLEngine.Run(['index', Folder, '--db', if Part = 'Base' then LibDb else Db], Work);
    end;
    TFile.WriteAllText(TPath.Combine(Work, 'empty.json'), '{}', TEncoding.ASCII);
    var Found: TFindings:= FindingsOf(LintIndex(Work, Db, RULE_OVERRIDE, ['--library-db', LibDb]), RULE_OVERRIDE);
    try
      Assert.AreEqual(HitPlaces(FIX_OVERRIDE), Sorted(Found.Keys.ToArray), 'with the library');
    finally
      Found.Free;
    end;
    Found:= FindingsOf(LintIndex(Work, Db, RULE_OVERRIDE, ['--library-db', 'none']), RULE_OVERRIDE);
    try
      Assert.AreEqual<Integer>(0, Found.Count, 'without the library no base is known');
    finally
      Found.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV270NewRuleATest.DefaultState(const pRule, pFixture: string; pOn: Boolean);
begin
  var Work: string:= TDLWorkDir.New(AREA);
  try
    var Found: TFindings:= FindingsOf(LintIndex(Work, IndexFixture(Work, pFixture), ''), pRule);
    try
      Assert.AreEqual(pOn, Found.Count > 0, pRule + ' in a run that does not name it');
    finally
      Found.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV270NewRuleATest.WithoutIndexSaysSo;
begin
  var Work: string:= TDLWorkDir.New(AREA);
  try
    var Path: string:= TPath.Combine(Work, UNIT_GROUP);
    TFile.Copy(TDLPaths.Repo('tests\lint-project\' + FIX_FIELD + '\' + UNIT_GROUP), Path);
    for var Rule: string in TArray<string>.Create(RULE_FIELD, RULE_RESET, RULE_OVERRIDE) do
      Assert.Contains(TDLEngine.Run(['lint', Path, '--rule', Rule, '--rules-dir', TDLPaths.Repo('rules')], Work).Both, 'did NOT run', Rule);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV270NewRuleATest.OldIndexSaysSo(const pRule: string);
begin
  var Work: string:= TDLWorkDir.New(AREA);
  try
    var Db: string:= IndexFixture(Work, FIX_FIELD);
    var Conn: TFDConnection:= TFDConnection.Create(nil);
    try
      Conn.DriverName:= 'SQLite';
      Conn.Params.Database:= Db;
      Conn.Open;
      Conn.ExecSQL('ALTER TABLE refs RENAME COLUMN access_mode TO access_mode_gone');
    finally
      Conn.Free;
    end;
    var Found: TFindings:= FindingsOf(LintIndex(Work, Db, pRule), pRule);
    try
      Assert.AreEqual<Integer>(1, Found.Count, 'one finding');
      Assert.IsTrue(Found.Values.ToArray[0].StartsWith('NOT RUN'), Found.Values.ToArray[0]);
    finally
      Found.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270NewRuleATest);

end.
