unit DLT.V318rules.Globals;

/// <summary>2.18 RULES318: unused-global judges the implementation part only, and the interface part too with sections = all.</summary>
/// <remarks>Category v318rules.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The setting sections of unused-global.</summary>
  [TestFixture]
  [Category('v318rules')]
  TDLTV318GlobalsTest = class
  strict private
    FWork: string;
    function Names(const pArgs: TArray<string>; const pSettings: string): string;
  public
    /// <summary>Writes and indexes a unit with one unused constant in each part, and one of each that is used.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Each verb reports the unused name of the implementation part always, that of the interface part only when asked.</summary>
    /// <param name="pVerb">The command.</param>
    /// <param name="pSections">The value of the setting, empty for none.</param>
    /// <param name="pNames">The names that are reported.</param>
    [Test]
    [TestCase('lint-all', 'lint-all,,OfUnit')]
    [TestCase('lint-all implementation', 'lint-all,implementation,OfUnit')]
    [TestCase('lint-all all', 'lint-all,all,OfAll OfUnit')]
    [TestCase('lint-project', 'lint-project,,OfUnit')]
    [TestCase('lint-project all', 'lint-project,all,OfAll OfUnit')]
    [TestCase('lint', 'lint,,OfUnit')]
    [TestCase('lint all', 'lint,all,OfAll OfUnit')]
    procedure Sections(const pVerb, pSections, pNames: string);
    /// <summary>A value that does not exist ends the run with a message that names the setting.</summary>
    [Test] procedure WrongValueIsRefused;
    /// <summary>rules --json and explain name the setting, its values and its default.</summary>
    [Test] procedure CatalogNamesTheSetting;
    /// <summary>The settings page shows the default and writes another value.</summary>
    [Test] procedure SettingsPageWritesIt;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON,
  DRagLint.Lint.Config, DRagLint.Lint.ConfigWriter,
  DLT.Engine, DLT.WorkDir;

const
  AREA = 'v318rules';
  RULE = 'unused-global';
  SETTING = 'sections';
  CONFIG = 'drag-lint-lint.json';
  UNIT_TEXT = 'unit uParts;'#13#10'interface'#13#10'const'#13#10'  OfAll = 1;'#13#10'  Shown = 2;'#13#10'function Sum: Integer;'#13#10'implementation'#13#10 +
    'const'#13#10'  OfUnit = 3;'#13#10'  Inner = 4;'#13#10'function Sum: Integer;'#13#10'begin'#13#10'  Result := Shown + Inner;'#13#10'end;'#13#10'end.'#13#10;

procedure TDLTV318GlobalsTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  TFile.WriteAllText(TPath.Combine(FWork, 'uParts.pas'), UNIT_TEXT, TEncoding.ASCII);
  TDLEngine.Run(['index', FWork, '--db', TPath.Combine(FWork, 'g.sqlite'), '--library-db', 'none'], FWork);
end;

procedure TDLTV318GlobalsTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The reported constants in the order of the alphabet. }
function TDLTV318GlobalsTest.Names(const pArgs: TArray<string>; const pSettings: string): string;
begin
  TFile.WriteAllText(TPath.Combine(FWork, CONFIG), pSettings, TEncoding.ASCII);
  Result:= '';
  var Json: string:= TDLEngine.Run(pArgs + ['--db', TPath.Combine(FWork, 'g.sqlite'), '--library-db', 'none', '--rule', RULE, '--json'], FWork).StdOut;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Json);
  try
    Assert.IsTrue(Doc is TJSONArray, Json);
    for var Name: string in ['Inner', 'OfAll', 'OfUnit', 'Shown'] do
      for var Finding: TJSONValue in TJSONArray(Doc) do
        if Finding.GetValue<string>('message').Contains(' ' + Name + ' (') then
          Result:= (Result + ' ' + Name).Trim;
  finally
    Doc.Free;
  end;
end;

// positive-control: the name of the implementation part is reported in every case
procedure TDLTV318GlobalsTest.Sections(const pVerb, pSections, pNames: string);
begin
  var Args: TArray<string>:= [pVerb];
  if pVerb = 'lint' then Args:= Args + [TPath.Combine(FWork, 'uParts.pas')];
  Assert.AreEqual(pNames, Names(Args, if pSections = '' then '{}' else '{"params":{"unused-global":{"sections":"' + pSections + '"}}}'));
end;

procedure TDLTV318GlobalsTest.WrongValueIsRefused;
begin
  TFile.WriteAllText(TPath.Combine(FWork, CONFIG), '{"params":{"unused-global":{"sections":"interface"}}}', TEncoding.ASCII);
  var Run: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', TPath.Combine(FWork, 'g.sqlite'), '--rule', RULE], FWork, {pAllowCrash=}True);
  Assert.AreNotEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'params.unused-global.sections must be implementation or all, not "interface"');
end;

procedure TDLTV318GlobalsTest.CatalogNamesTheSetting;
begin
  Assert.Contains(TDLEngine.Run(['rules', '--json', '--rule', RULE], FWork).StdOut,
    '{"name":"sections","type":"string","default":"implementation","values":"implementation,all"}');
  Assert.Contains(TDLEngine.Run(['explain', RULE], FWork).StdOut, 'sections (string) default implementation; one of implementation, all');
end;

procedure TDLTV318GlobalsTest.SettingsPageWritesIt;
begin
  var Path: string:= TPath.Combine(FWork, CONFIG);
  TFile.WriteAllText(Path, '{}', TEncoding.ASCII);
  var Config: TLintConfig:= TLintConfig.Load(Path, '');
  var Text: string;
  Assert.IsTrue(TLintConfigWriter.TryParamText(Config, SETTING, Text));
  Assert.AreEqual('implementation', Text, 'the default is shown');
  Assert.IsTrue(TLintConfigWriter.SetParamText(Config, SETTING, 'all'));
  TLintConfigWriter.SaveToFile(Path, Config);
  Assert.Contains(TFile.ReadAllText(Path).Replace(' ', ''), '"sections":"all"');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318GlobalsTest);

end.
