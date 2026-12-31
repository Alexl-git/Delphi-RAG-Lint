unit DLT.V318ormfp.Bodies;

/// <summary>2.18 ORMFP318: the setting bodies of missing-begin-end, and unit-not-in-dpr for a unit without a path.</summary>
/// <remarks>Second mail of ORM3, points 1 and 3. Category v318ormfp.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>missing-begin-end reports all single statements, or only the compound ones.</summary>
  [TestFixture]
  [Category('v318ormfp')]
  TDLTV318BodiesTest = class
  strict private
    FWork: string;
    procedure Settings(const pJson: string);
    function Lines(const pArgs: TArray<string>): string;
    function Marked(const pMark: string): string;
  public
    /// <summary>Writes the unit and its index into a work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Without the setting, and with all, the rule reports what it reported before: every body but a try and a case.</summary>
    /// <param name="pJson">The settings of the project.</param>
    [Test]
    [TestCase('no setting', '{}', '|')]
    [TestCase('all', '{"params":{"missing-begin-end":{"bodies":"all"}}}', '|')]
    procedure AllBodies(const pJson: string);
    /// <summary>compound: only if, for, while, repeat, with, try and case as the single statement; no call, assignment or Exit.</summary>
    [Test] procedure CompoundBodies;
    /// <summary>Another value ends the run with a message that names the setting.</summary>
    [Test] procedure WrongValueIsRefused;
    /// <summary>The repair brackets the reported bodies and leaves the simple statements.</summary>
    [Test] procedure RepairFollowsTheSetting;
    /// <summary>rules --json and explain name the setting, its default and its values.</summary>
    [Test] procedure CatalogNamesTheSetting;
    /// <summary>The settings page writes the value beside the other settings of the rule and refuses an unknown one.</summary>
    [Test] procedure SettingsPageWritesIt;
    /// <summary>unit-not-in-dpr is silent on a unit the .dpr names without a path, and reports one with a path.</summary>
    [Test] procedure UnitWithoutPathIsNoGap;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON,
  DRagLint.Lint.Config, DRagLint.Lint.ConfigWriter,
  DLT.Engine, DLT.WorkDir;

const
  AREA = 'v318ormfp';
  RULE = 'missing-begin-end';
  CONFIG = 'drag-lint-lint.json';
  COMPOUND_JSON = '{"params":{"missing-begin-end":{"bodies":"compound"}}}';
  { s: simple; c: compound; t: try or case }
  SOURCE: array[0..46] of string = (
    'unit uBodies;',
    'interface',
    'implementation',
    'procedure P(A: Integer; const L: TArray<Integer>);',
    'var',
    '  I: Integer;',
    'begin',
    '  if A = 1 then',
    '    Inc(A);  // s',
    '  if A = 2 then Inc(A);  // s',
    '  if A = 3 then',
    '    Exit;  // s',
    '  if A = 4 then',
    '    TryIt := A;  // s',
    '  if A = 5 then',
    '    while A < 9 do begin Inc(A); end;  // c',
    '  if A = 6 then while A < 9 do begin Inc(A); end;  // c',
    '  if A = 7 then',
    '    for I := 1 to 2 do begin Inc(A); end;  // c',
    '  if A = 8 then',
    '    repeat Inc(A); until A > 9;  // c',
    '  if A = 9 then',
    '    with L do begin Inc(A); end;  // c',
    '  for I := 1 to 2 do',
    '    if A = 10 then begin Inc(A); end;  // c',
    '  while A < 20 do',
    '    if A = 10 then begin Inc(A); end else begin Inc(A, 2); end;  // c',
    '  if A = 11 then',
    '    try  // t',
    '      Inc(A);',
    '    finally',
    '      Dec(A);',
    '    end;',
    '  if A = 12 then',
    '    case A of  // t',
    '      1: Inc(A);',
    '    end;',
    '  if A = 13 then',
    '  begin',
    '    Inc(A);',
    '  end',
    '  else if A = 14 then',
    '  begin',
    '    Dec(A);',
    '  end;',
    'end;',
    'end.');

procedure TDLTV318BodiesTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  TFile.WriteAllText(TPath.Combine(FWork, 'uBodies.pas'), string.Join(#13#10, SOURCE) + #13#10, TEncoding.ASCII);
  TDLEngine.Run(['index', FWork, '--db', TPath.Combine(FWork, 'b.sqlite'), '--library-db', 'none'], FWork);
end;

procedure TDLTV318BodiesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV318BodiesTest.Settings(const pJson: string);
begin
  TFile.WriteAllText(TPath.Combine(FWork, CONFIG), pJson, TEncoding.ASCII);
end;

{ The lines the rule reports, `12 15 `. }
function TDLTV318BodiesTest.Lines(const pArgs: TArray<string>): string;
begin
  Result:= '';
  var Json: string:= TDLEngine.Run(pArgs + ['--db', TPath.Combine(FWork, 'b.sqlite'), '--library-db', 'none', '--rule', RULE, '--json'], FWork).StdOut;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Json);
  try
    Assert.IsTrue(Doc is TJSONArray, Json);
    for var Finding: TJSONValue in TJSONArray(Doc) do
      if Finding.GetValue<string>('rule') = RULE then Result:= Result + Finding.GetValue<string>('start_line') + ' ';
  finally
    Doc.Free;
  end;
end;

{ The lines that end with one of these marks. }
function TDLTV318BodiesTest.Marked(const pMark: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(SOURCE) do
    for var Mark: Char in pMark do
      if SOURCE[I].EndsWith('  // ' + Mark) then Result:= Result + (I + 1).ToString + ' ';
end;

// positive-control: simple and compound bodies are reported, as before the setting
procedure TDLTV318BodiesTest.AllBodies(const pJson: string);
begin
  Settings(pJson);
  Assert.AreEqual(Marked('sc'), Lines(['lint', TPath.Combine(FWork, 'uBodies.pas')]), 'lint');
  Assert.AreEqual(Marked('sc'), Lines(['lint-all', '--quiet']), 'lint-all');
end;

procedure TDLTV318BodiesTest.CompoundBodies;
begin
  Settings(COMPOUND_JSON);
  Assert.AreEqual(Marked('ct'), Lines(['lint', TPath.Combine(FWork, 'uBodies.pas')]), 'lint');
  Assert.AreEqual(Marked('ct'), Lines(['lint-all', '--quiet']), 'lint-all');
end;

procedure TDLTV318BodiesTest.WrongValueIsRefused;
begin
  Settings('{"params":{"missing-begin-end":{"bodies":"some"}}}');
  var Run: TDLRunResult:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'uBodies.pas'), '--rule', RULE], FWork, {pAllowCrash=}True);
  Assert.AreNotEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'params.missing-begin-end.bodies must be all or compound, not "some"');
end;

procedure TDLTV318BodiesTest.RepairFollowsTheSetting;
begin
  Settings(COMPOUND_JSON);
  var UnitFile: string:= TPath.Combine(FWork, 'uBodies.pas');
  { the comments behind the bodies would stop the repair }
  var Clean: string:= string.Join(#13#10, SOURCE).Replace('  // s', '').Replace('  // c', '').Replace('  // t', '') + #13#10;
  TFile.WriteAllText(UnitFile, Clean, TEncoding.ASCII);
  var Run: TDLRunResult:= TDLEngine.Run(['lint', UnitFile, '--db', TPath.Combine(FWork, 'b.sqlite'), '--library-db', 'none', '--rule', RULE, '--fix', '--apply',
    '--no-compile-gate'], FWork);
  var Text: string:= TFile.ReadAllText(UnitFile);
  Assert.Contains(Text, '  if A = 1 then'#13#10'    Inc(A);'#13#10, Run.Both);
  Assert.Contains(Text, '  if A = 5 then'#13#10'  begin'#13#10'    while A < 9 do begin Inc(A); end;'#13#10'  end;'#13#10, Run.Both);
  Assert.Contains(Text, '  if A = 11 then'#13#10'  begin'#13#10'    try'#13#10, Run.Both);
  Assert.Contains(Text, '    end;'#13#10'  end;'#13#10'  if A = 12 then'#13#10'  begin'#13#10'    case A of'#13#10, Run.Both);
  Assert.Contains(Text, '  if A = 6 then'#13#10'  begin'#13#10'    while A < 9 do begin Inc(A); end;'#13#10'  end;'#13#10, Run.Both);
  Assert.Contains(Text, '  if A = 2 then Inc(A);'#13#10, Run.Both);
end;

procedure TDLTV318BodiesTest.CatalogNamesTheSetting;
begin
  var Json: string:= TDLEngine.Run(['rules', '--json', '--rule', RULE], FWork).StdOut;
  Assert.Contains(Json, '{"name":"bodies","type":"string","default":"all","values":"all,compound"}');
  Assert.Contains(Json, '{"name":"allow-same-line","type":"bool","default":"false"}');
  Assert.Contains(TDLEngine.Run(['explain', RULE], FWork).StdOut, 'bodies (string) default all; one of all, compound');
end;

procedure TDLTV318BodiesTest.SettingsPageWritesIt;
const
  BODIES = 'bodies';
begin
  Settings('{"params":{"missing-begin-end":{"allow-same-line":true,"later":7},"other":{"x":1}}}');
  var Path: string:= TPath.Combine(FWork, CONFIG);
  var Config: TLintConfig:= TLintConfig.Load(Path, '');
  var Text: string;
  Assert.IsTrue(TLintConfigWriter.TryParamText(Config, BODIES, Text));
  Assert.AreEqual('all', Text, 'the default is shown');
  Assert.Contains(TLintConfigWriter.ParamTextError(BODIES, 'some'), 'is not one of all, compound');
  Assert.IsFalse(TLintConfigWriter.SetParamText(Config, BODIES, 'some'));
  Assert.IsTrue(TLintConfigWriter.SetParamText(Config, BODIES, 'compound'));
  TLintConfigWriter.SaveToFile(Path, Config);
  Text:= TFile.ReadAllText(Path).Replace(' ', '').Replace(#13#10, '');
  Assert.Contains(Text, '"bodies":"compound"');
  Assert.Contains(Text, '"allow-same-line":true');
  Assert.Contains(Text, '"later":7');
  Assert.Contains(Text, '"other":{"x":1}');
  Assert.AreEqual('compound', TLintConfig.Load(Path, '').RuleParam(RULE, BODIES, ''));
end;

procedure TDLTV318BodiesTest.UnitWithoutPathIsNoGap;
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'uNamed.pas'), 'unit uNamed;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'Shop.dpr'), 'program Shop;'#13#10'uses'#13#10'  {$IFDEF EurekaLog}'#13#10'  uNamed,'#13#10'  {$ENDIF}'#13#10 +
    '  uBodies in ''uBodies.pas'';'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'Shop.dproj'), '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>Shop.dpr</MainSource><ProjectVersion>20.3</ProjectVersion></PropertyGroup></Project>', TEncoding.ASCII);
  var Found: string:= TDLEngine.Run(['lint', '--project', TPath.Combine(FWork, 'Shop.dproj'), '--rule', 'unit-not-in-dpr', '--no-reindex'], FWork).Both;
  Assert.Contains(Found, 'Unit "uBodies" is in Shop.dpr uses clause but missing from .dproj');
  Assert.IsFalse(Found.Contains('uNamed'), Found);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318BodiesTest);

end.
