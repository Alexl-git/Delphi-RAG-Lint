unit DLT.V280d5fix28.OldAdvice;

/// <summary>With --target-compiler 5 no message and no repair names what Delphi 5 does not have.</summary>
/// <remarks><para>The wrong version of every rule example is linted for Delphi 5 with all rules on; NEWER lists what came later. A
/// message may name such a thing only when the example itself uses it.</para>
/// <para>Category v280d5fix28. DLT_D5_MESSAGES=&lt;file&gt; writes every message the run saw.</para></remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>The rule examples, linted once for Delphi 5.</summary>
  [TestFixture]
  [Category('v280d5fix28')]
  TDLTV280OldAdviceTest = class
  strict private
    FWork    : string;
    FRules   : TDictionary<string, Boolean>; { rule id -> ON by default }
    FMessages: TDictionary<string, string>;  { rule + tab + message + tab + file -> the source of that file }
    function Engine(const pArgs: TArray<string>): string;
    procedure Collect(const pArgs: TArray<string>);
    procedure LintUnits;
    procedure LintProjects;
  public
    /// <summary>Writes the examples into two folders and lints them for Delphi 5.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every rule says in rules\compiler-needs.tsv what its advice needs, and the table names no other rule.</summary>
    [Test] procedure EveryRuleDeclaresItsCompiler;
    /// <summary>A rule file that carries needs_compiler and the table agree.</summary>
    [Test] procedure RuleFilesAgreeWithTheTable;
    /// <summary>No message advises a newer construct.</summary>
    [Test] procedure MessagesNameNothingNewer;
    /// <summary>No repair writes a newer construct.</summary>
    [Test] procedure RepairsWriteNothingNewer;
    /// <summary>Control: the same words are found in the messages for the present compiler.</summary>
    [Test] procedure ControlPresentCompilerNamesThem;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  FeatureGen.RuleExamples;

const
  TIMEOUT_MS = 900000;
  FOR_DELPHI_5: TArray<string> = ['--target-compiler', '5'];
  { language and library that came after Delphi 5 }
  NEWER = '\bfor\s+(\w+|\.\.\.)\s+in\b(?=[^;]*\bdo\b)|\bSystem\.[A-Z]\w+(?=\s*[,;])|\bT[A-Z]\w*<|\bI[A-Z]\w*<|TEncoding|TFormatSettings|TStringBuilder|TStringHelper|String\.\w+\(|' +
    '\.(Contains|IsEmpty|IsNullOrEmpty|StartsWith|EndsWith|ToLower|ToUpper|Split)\b|Exit\(\w|TPath\b|TFile\b|TDirectory\b|TRegEx|inline var|CharInSet|' +
    'TThread\.(Queue|ForceQueue|Synchronize|CreateAnonymous)|TInterlocked|Atomic(In|De)crement|TMonitor|StrictDelimiter|IncludeTrailingPathDelimiter|TryStrTo\w+|' +
    '\bInRange|SameValue|IsZero|EnsureRange|IfThen|(Starts|Ends|Contains|Match)(Text|Str)\b|\[weak\]|\bif[^\w/]+then[^\w/]+else\b|if.expression|\bis not (?-i:T[A-Z ])|digit separator|' +
    'TStopwatch|GetTickCount64|TTask|TParallel|System\.Hash|THash|strict private|class var|\bsealed|\bFireDAC|NativeU?Int|anonymous method|scoped enum|SCOPEDENUMS|IndexText|RaiseLastOSError|RoundTo|' +
    'Default\(|RawByteString|UTF8String|UTF8Encode|InnerException|TStringHelper|\.Start\b|Create\(True\) \(OwnsObjects|StartsStr/|TArray|\{\$IF |\bnameof';

function SourceOf(const pFile: string): string;
begin
  Result:= if TFile.Exists(pFile) then TFile.ReadAllText(pFile, TEncoding.ANSI) else '';
  { code that has an anonymous method does not call it so }
  if TRegEx.IsMatch(Result, '[(,]\s*(procedure|function)\b', [roIgnoreCase]) then Result:= Result + ' anonymous method';
end;

{ The newer things pText names and pSource does not use. }
function NewerIn(const pText, pSource: string): string;
begin
  Result:= '';
  for var Hit: TMatch in TRegEx.Matches(pText, NEWER, [roIgnoreCase]) do
    if not ContainsText(pSource, Hit.Value) then Result:= Result + ' <' + Hit.Value + '>';
end;

function TDLTV280OldAdviceTest.Engine(const pArgs: TArray<string>): string;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, FWork, TIMEOUT_MS).StdOut;
end;

procedure TDLTV280OldAdviceTest.Collect(const pArgs: TArray<string>);
begin
  var Found: TDLFindings:= TDLJson.Findings(Engine(pArgs + ['--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'all.json'),
    '--rules-dir', TDLPaths.Repo('rules')]));
  Assert.IsTrue(Found.Parsed, 'no JSON from ' + pArgs[0]);
  for var Item: TDLFinding in Found.Items do FMessages.AddOrSetValue(Item.Rule + #9 + Item.Message + #9 + TPath.GetFileName(Item.FilePath), SourceOf(Item.FilePath));
end;

procedure TDLTV280OldAdviceTest.LintUnits;
begin
  Collect(['lint', TPath.Combine(FWork, 'units')] + FOR_DELPHI_5);
end;

{ The project examples in as few projects as their unit names allow. }
procedure TDLTV280OldAdviceTest.LintProjects;
begin
  for var Folder: string in TDirectory.GetDirectories(TPath.Combine(FWork, 'projects')) do
  begin
    var Units: TArray<string>:= nil;
    for var Source: string in TDirectory.GetFiles(Folder, '*.pas') do
      Units:= Units + [TPath.GetFileNameWithoutExtension(Source) + ' in ''' + TPath.GetFileName(Source) + ''''];
    var Main: string:= TPath.Combine(Folder, 'Together.dpr');
    TFile.WriteAllText(Main, 'program Together;'#13#10'uses '#13#10'  ' + string.Join(','#13#10'  ', Units) + ';'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
    var Db: string:= TPath.Combine(Folder, 'x.sqlite');
    Engine(['index', '--project', Main, '--db', Db, '--library-db', 'none'] + FOR_DELPHI_5);
    Collect(['lint-all', '--db', Db] + FOR_DELPHI_5);
  end;
end;

procedure TDLTV280OldAdviceTest.SetupFixture;
begin
  FMessages:= TDictionary<string, string>.Create;
  FRules:= TDictionary<string, Boolean>.Create;
  FWork:= TDLWorkDir.New('v280d5fix28');
  var Ids: TArray<string>:= nil;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Engine(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')]));
  try
    for var Rule: TJSONValue in Root.GetValue<TJSONArray>('rules') do
    begin
      FRules.Add(Rule.GetValue<string>('id'), Rule.GetValue<Boolean>('default_enabled'));
      { a compat rule is for code of another compiler and turns itself on }
      if Rule.GetValue<Integer>('compat_since') = 0 then Ids:= Ids + ['"' + Rule.GetValue<string>('id') + '"'];
    end;
  finally
    Root.Free;
  end;
  TFile.WriteAllText(TPath.Combine(FWork, 'all.json'), '{"enabled": [' + string.Join(',', Ids) + ']}', TEncoding.ASCII);
  for var Example: TRuleExample in LoadRuleExamples(TDLPaths.RepoRoot) do
  begin
    if Example.NoProof <> '' then Continue;
    var Folder: string:= TPath.Combine(FWork, 'units');
    if Example.ProjectScope then
    begin
      var Number: Integer:= 0;
      var Taken: Boolean:= True;
      while Taken do
      begin
        Inc(Number);
        Folder:= TPath.Combine(FWork, 'projects\' + Number.ToString);
        Taken:= False;
        for var Source: TExampleSource in ExampleSources(Example, True) do
          Taken:= Taken or TFile.Exists(TPath.Combine(Folder, Source.FileName)) or TFile.Exists(TPath.Combine(Folder, TPath.ChangeExtension(Source.FileName, '.pas')));
      end;
    end
    else if ExampleStandsAlone(Example) then Folder:= TPath.Combine(Folder, Example.Rule);
    TDirectory.CreateDirectory(Folder);
    for var Source: TExampleSource in ExampleSources(Example, True) do
      if not MatchText(TPath.GetExtension(Source.FileName), ['.dpr', '.dproj']) then
        TFile.WriteAllText(TPath.Combine(Folder, Source.FileName), Source.Text, TEncoding.ASCII);
  end;
  LintUnits;
  LintProjects;
  var Dump: string:= GetEnvironmentVariable('DLT_D5_MESSAGES');
  if Dump <> '' then TFile.WriteAllLines(Dump, FMessages.Keys.ToArray, TEncoding.ASCII);
end;

procedure TDLTV280OldAdviceTest.TearDownFixture;
begin
  FMessages.Free;
  FRules.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV280OldAdviceTest.EveryRuleDeclaresItsCompiler;
const
  FORMS: TArray<string> = ['any', 'silent', 'text', 'fix'];
begin
  var Declared: TStringList:= TStringList.Create(dupIgnore, True, False);
  try
    for var Line: string in TFile.ReadAllLines(TDLPaths.Repo('rules\compiler-needs.tsv')) do
    begin
      if Line.StartsWith('#') then Continue;
      var Cells: TArray<string>:= Line.Split([#9]);
      Assert.IsTrue((Length(Cells) >= 3) and MatchStr(Cells[2], FORMS), 'form of ' + Line);
      Assert.AreEqual(Cells[2] = 'any', Cells[1] = '0', 'version of ' + Line);
      Assert.AreEqual(Cells[2] = 'text', Length(Cells) = 5, 'cells of ' + Line);
      Assert.IsTrue(FRules.ContainsKey(Cells[0]), 'no such rule: ' + Cells[0]);
      Declared.Add(Cells[0]);
    end;
    var Missing: string:= '';
    for var Rule: string in FRules.Keys do
      if Declared.IndexOf(Rule) < 0 then Missing:= Missing + Rule + ' ';
    Assert.AreEqual('', Missing, 'rules\compiler-needs.tsv: add a row (0 = any compiler) for');
  finally
    Declared.Free;
  end;
end;

procedure TDLTV280OldAdviceTest.RuleFilesAgreeWithTheTable;
begin
  var Table: string:= #10 + TFile.ReadAllText(TDLPaths.Repo('rules\compiler-needs.tsv'));
  var Read: Integer:= 0;
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo('rules'), '*.json') do
  begin
    var Root: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(FileName));
    try
      var Needs: Integer;
      if (Root = nil) or not Root.TryGetValue<Integer>('needs_compiler', Needs) then Continue;
      Inc(Read);
      Assert.Contains(Table, Format(#10'%s'#9'%d'#9'silent', [Root.GetValue<string>('id'), Needs]));
    finally
      Root.Free;
    end;
  end;
  Assert.IsTrue(Read >= 4, 'control: rule files with needs_compiler were read');
end;

procedure TDLTV280OldAdviceTest.MessagesNameNothingNewer;
const
  MIN_RULES = 500;
begin
  var Bad: TStringList:= TStringList.Create;
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    Bad.Sorted:= True;
    for var Pair: TPair<string, string> in FMessages do
    begin
      Seen.AddOrSetValue(Pair.Key.Split([#9])[0], True);
      var Newer: string:= NewerIn(Pair.Key.Split([#9])[1], Pair.Value);
      if Newer <> '' then Bad.Add(Pair.Key.Replace(#9, ': ') + Newer);
    end;
    Assert.IsTrue(Seen.Count >= MIN_RULES, Format('only %d rules reported anything', [Seen.Count]));
    Assert.AreEqual('', Bad.Text);
  finally
    Seen.Free;
    Bad.Free;
  end;
end;

procedure TDLTV280OldAdviceTest.RepairsWriteNothingNewer;
begin
  var Folder: string:= TPath.Combine(FWork, 'repaired');
  TDirectory.Copy(TPath.Combine(FWork, 'units'), Folder);
  Engine(['lint', Folder, '--fix', '--apply', '--no-compile-gate', '--library-db', 'none', '--config', TPath.Combine(FWork, 'all.json'), '--rules-dir', TDLPaths.Repo('rules')] + FOR_DELPHI_5);
  var Changed: Integer:= 0;
  var Bad: string:= '';
  for var FileName: string in TDirectory.GetFiles(Folder, '*.pas', TSearchOption.soAllDirectories) do
  begin
    var Before: string:= SourceOf(FileName.Replace(Folder, TPath.Combine(FWork, 'units')));
    var After: string:= SourceOf(FileName);
    if After = Before then Continue;
    Inc(Changed);
    var Newer: string:= NewerIn(After, Before);
    if Newer <> '' then Bad:= Bad + TPath.GetFileName(FileName) + Newer + #13#10;
  end;
  Assert.IsTrue(Changed > 20, Format('only %d files were repaired', [Changed]));
  Assert.AreEqual('', Bad);
end;

procedure TDLTV280OldAdviceTest.ControlPresentCompilerNamesThem;
begin
  var Found: TDLFindings:= TDLJson.Findings(Engine(['lint', TPath.Combine(FWork, 'units'), '--json', '--library-db', 'none',
    '--config', TPath.Combine(FWork, 'all.json'), '--rules-dir', TDLPaths.Repo('rules')]));
  var Named: string:= '';
  for var Item: TDLFinding in Found.Items do
    if NewerIn(Item.Message, SourceOf(Item.FilePath)) <> '' then Named:= Named + Item.Rule + ' ';
  for var Rule: string in ['legacy-tlist', 'default-encoding-io', 'locale-sensitive-conversion', 'is-not-operator'] do
    Assert.Contains(Named, Rule + ' ');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280OldAdviceTest);

end.
