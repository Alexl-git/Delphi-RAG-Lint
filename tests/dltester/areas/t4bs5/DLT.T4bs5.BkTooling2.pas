unit DLT.T4bs5.BkTooling2;

/// <summary>Twin of run_v152_BK-TOOLING2.ps1 (1.52 BK-TOOLING2, B25 + B26): the generated verb reference prints ONE line for each of five formerly duplicated pairs and the docs-sync guard no longer lists them; sub-verbs dispatched through a routine parameter (repo, rules disable / enable) are registered as per-sub cli surfaces; FeatureGenTests runs the sub-parameter harvest test.</summary>
/// <remarks>Same checks as the runner without its -Engine arm (the runner skips that arm without -Engine; it runs featuregen.exe). Pure repo-file reads, no engine. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-TOOLING2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5BkTooling2Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1BkTooling2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4bs5.Common;

const
  Keys: array[0..4] of string = ('document --qname', 'extract-method --in', 'format <file>', 'reverse-calltree --qname', 'rules [--json]');

/// <summary>Sub values of the cli surfaces of one verb over features\entries\*.json.</summary>
/// <param name="pVerb">The verb.</param>
/// <returns>The distinct subs.</returns>
function CliSubs(const pVerb: string): TArray<string>;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Sorted:= True;
    L.Duplicates:= dupIgnore;
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('features\entries'), '*.json') do
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(F));
      try
        var Sf: TJSONValue:= (if J = nil then nil else J.FindValue('surfaces'));
        if Sf is TJSONArray then
          for var S: TJSONValue in TJSONArray(Sf) do
            if (S.GetValue<string>('type', '') = 'cli') and (S.GetValue<string>('verb', '') = pVerb) and (S.GetValue<string>('sub', '') <> '') then
              L.Add(S.GetValue<string>('sub', ''));
      finally
        J.Free;
      end;
    end;
    Result:= L.ToStringArray;
  finally
    L.Free;
  end;
end;

function Has(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= TArray.IndexOf<string>(pList, pItem) >= 0;
end;

procedure TDLT4bs5BkTooling2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Unit1: string:= TT5.Text('src\cli\DRagLint.CLI.HelpText.pas');
  var M: TMatch:= TRegEx.Match(Unit1, '^procedure WriteVerbReference;.*?^end;', [roMultiLine, roSingleLine, roIgnoreCase]);
  FRec.Add('B26 WriteVerbReference found in the generated unit', M.Success);
  for var K: string in Keys do
  begin
    var N: Integer:= TRegEx.Matches(M.Value, 'Writeln\(''  drag-lint ' + TRegEx.Escape(K), [roIgnoreCase]).Count;
    FRec.Add('B26 one verb-reference line for ''' + K + '''', N = 1, '(found ' + IntToStr(N) + ')');
  end;
  var Guard: string:= TT5.Text('tests\dltester\parity\docs-sync-exemptions.tsv');
  for var K: string in Keys do
    FRec.Add('B26 ''' + K + ''' no longer in DuplicateHelpOnPurpose', not Guard.Contains(#9 + K + #9));
  FRec.Add('B26 control: the exemptions TSV is read (fails when its verb rows are missing)', Guard.Contains(#10 + 'verb' + #9 + 'selftest' + #9));
  var RepoSrc: string:= TT5.Text('src\cli\DRagLint.CLI.Repo.pas');
  var Im: TMatch:= TRegEx.Match(RepoSrc, 'function IsImplementedSub\(.*?MatchText\(pSub, \[(.*?)\]\)', [roSingleLine, roIgnoreCase]);
  var Want: TArray<string>:= nil;
  for var G: TMatch in TRegEx.Matches((if Im.Success then Im.Groups[1].Value else ''), '''([a-z0-9-]+)''', [roIgnoreCase]) do
    Want:= Want + [G.Groups[1].Value];
  Want:= Want + ['gen-param-array'];
  FRec.Add('B25 control: IsImplementedSub lists the repo sub-verbs', Length(Want) >= 10, '(' + IntToStr(Length(Want)) + ')');  // dl:ok magic-literal@cbab -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
  var Have: TArray<string>:= CliSubs('repo');
  var Missing: string:= '';
  for var W: string in Want do
    if not Has(Have, W) then
      Missing:= Missing + (if Missing = '' then '' else ', ') + W;
  FRec.Add('B25 every repo sub-verb has a cli surface with sub', Missing = '', (if Missing <> '' then 'missing: ' + Missing else '(' + IntToStr(Length(Have)) + ')'));
  var Rl: TArray<string>:= CliSubs('rules');
  FRec.Add('B25 rules disable + enable have cli surfaces with sub', Has(Rl, 'disable') and Has(Rl, 'enable'), '(' + string.Join(', ', Rl) + ')');
  var T: string:= TT5.Text('src\tools\featuregen\tests\FeatureGenTests.dpr');
  FRec.Add('B25 FeatureGenTests runs the sub-parameter harvest test', TRegEx.IsMatch(T, '(?m)^\s+TestHarvestSubParamRoutines;', [roIgnoreCase]));
end;

procedure TDLT4bs5BkTooling2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5BkTooling2Test.T1BkTooling2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BkTooling2Check', ['B26 WriteVerbReference found in the generated unit',
    'B26 one verb-reference line for ''document --qname''', 'B26 one verb-reference line for ''extract-method --in''',
    'B26 one verb-reference line for ''format <file>''', 'B26 one verb-reference line for ''reverse-calltree --qname''',
    'B26 one verb-reference line for ''rules [--json]''',
    'B26 ''document --qname'' no longer in DuplicateHelpOnPurpose', 'B26 ''extract-method --in'' no longer in DuplicateHelpOnPurpose',
    'B26 ''format <file>'' no longer in DuplicateHelpOnPurpose', 'B26 ''reverse-calltree --qname'' no longer in DuplicateHelpOnPurpose',
    'B26 ''rules [--json]'' no longer in DuplicateHelpOnPurpose',
    'B26 control: the exemptions TSV is read (fails when its verb rows are missing)',
    'B25 control: IsImplementedSub lists the repo sub-verbs', 'B25 every repo sub-verb has a cli surface with sub',
    'B25 rules disable + enable have cli surfaces with sub', 'B25 FeatureGenTests runs the sub-parameter harvest test']);
  TDUnitX.RegisterTestFixture(TDLT4bs5BkTooling2Test);

end.
