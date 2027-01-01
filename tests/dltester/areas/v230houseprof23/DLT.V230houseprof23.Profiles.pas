unit DLT.V230houseprof23.Profiles;

/// <summary>2.3 house-style profiles (lane HOUSEPROF23): --profile dl-house / compact-house and the rule params
/// missing-begin-end allow-same-line and nil-comparison prefer=equals.</summary>
/// <remarks>Category v230houseprof23. Each case writes its fixture into its own folder, indexes it and removes it.
/// Fixture lines carry a trailing `// tag`; the assertions find the line by tag, not by number.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>House-style profiles stop the style-rule flood without markers; each keeps a positive control.</summary>
  [TestFixture]
  [Category('v230houseprof23')]
  TDLV230HouseProf23Test = class
  public
    /// <summary>Without a profile a same-line body fires (control); under --profile dl-house it is silent, while a
    /// next-line body still fires and nil-comparison is silent (prefer=equals).</summary>
    [Test] procedure DlHouseSameLine;
    /// <summary>The params work from a project config too (no profile); a malformed value is refused.</summary>
    [Test] procedure ConfigParams;
    /// <summary>A profile's disabled list beats --enable (hardcoded-string); compact-house keeps grouped-declaration,
    /// dl-house drops it.</summary>
    [Test] procedure ProfileDisabledLists;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Engine;

const
  FIXTURE: array[0..25] of string = (
    'unit House;',
    '',
    'interface',
    '',
    'implementation',
    'uses Vcl.Forms;  // a UI unit: HARDSTR23 silences hardcoded-string in a unit with no UI unit',
    'procedure P(A: Integer; O: TObject);',
    'var',
    '  I, J: Integer;  // g-grouped',
    '  S: string;',
    'begin',
    '  if A > 4 then Inc(A);  // s-then',
    '  if A > 5 then',
    '    Inc(A);  // p-next-line',
    '  for I := 1 to 2 do Inc(A);  // s-do',
    '  if A > 6 then begin Inc(A); end else Inc(J);  // s-else',
    '  if A > 7 then',
    '    Inc(J)',
    '  else',
    '    Inc(A);  // p-else-next',
    '  if O <> nil then Exit;  // n-nil',
    '  S := ''Please choose a folder first'';  // h-str',
    '  J := I + Length(S);',
    'end;',
    '',
    'end.');

  { the fixture has simple bodies }
  EVERY_BODY = '{"params":{"missing-begin-end":{"bodies":"all"}}}';
  ALL_RULES = 'missing-begin-end,nil-comparison,hardcoded-string,grouped-declaration';

/// <summary>Indexes the fixture in a fresh folder (with pConfig as drag-lint-lint.json when not empty) and lints it.</summary>
function LintFixture(const pExtra: array of string; const pConfig: string; out pExit: Integer): string;
begin
  var LDir: string:= TDLWorkDir.New('v230houseprof23');
  try
    var LFile: string:= TPath.Combine(LDir, 'House.pas');
    var LDb: string:= TPath.Combine(LDir, 'hp.sqlite');
    TFile.WriteAllText(LFile, string.Join(#13#10, FIXTURE) + #13#10, TEncoding.ASCII);
    if pConfig <> '' then TFile.WriteAllText(TPath.Combine(LDir, 'drag-lint-lint.json'), pConfig, TEncoding.ASCII);
    var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
    Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
    var LArgs: TArray<string>:= ['lint', LFile, '--db', LDb, '--enable', ALL_RULES];
    for var LArg: string in pExtra do LArgs:= LArgs + [LArg];
    var LRun: TDLRunResult:= TDLEngine.Run(LArgs, LDir, True); { pAllowCrash: ConfigParams asserts the config-error FATAL on purpose }
    pExit:= LRun.ExitCode;
    Result:= LRun.Both;
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

/// <summary>True when pOut holds a pRule finding on the fixture line tagged pTag.</summary>
function Hit(const pOut, pRule, pTag: string): Boolean;
begin
  Result:= False;
  var LLine: Integer:= 0;
  for var LIdx: Integer:= 0 to High(FIXTURE) do
    if FIXTURE[LIdx].EndsWith('// ' + pTag) then LLine:= LIdx + 1;
  Assert.IsTrue(LLine > 0, 'fixture tag ' + pTag);
  for var LRow: string in pOut.Split([#10]) do
    if LRow.Contains('House.pas:' + IntToStr(LLine) + ':') and LRow.Contains(' ' + pRule + ':') then Exit(True);
end;

procedure TDLV230HouseProf23Test.DlHouseSameLine;
var
  LExit: Integer;
begin
  var LBase: string:= LintFixture([], EVERY_BODY, LExit);
  for var LTag: string in ['s-then', 's-do', 's-else', 'p-next-line', 'p-else-next'] do
    Assert.IsTrue(Hit(LBase, 'missing-begin-end', LTag), 'control without a profile (' + LTag + '): ' + LBase);
  Assert.IsTrue(Hit(LBase, 'nil-comparison', 'n-nil'), 'control without a profile, nil-comparison: ' + LBase);

  var LHouse: string:= LintFixture(['--profile', 'dl-house'], EVERY_BODY, LExit);
  for var LTag: string in ['s-then', 's-do', 's-else'] do
    Assert.IsFalse(Hit(LHouse, 'missing-begin-end', LTag), 'dl-house: same-line body silent (' + LTag + '): ' + LHouse);
  for var LTag: string in ['p-next-line', 'p-else-next'] do
    Assert.IsTrue(Hit(LHouse, 'missing-begin-end', LTag), 'dl-house: next-line body still fires (' + LTag + '): ' + LHouse);
  Assert.IsFalse(Hit(LHouse, 'nil-comparison', 'n-nil'), 'dl-house: prefer=equals silences nil-comparison: ' + LHouse);
end;

procedure TDLV230HouseProf23Test.ConfigParams;
var
  LExit: Integer;
begin
  var LOut: string:= LintFixture([], '{ "params": { "missing-begin-end": { "allow-same-line": true, "bodies": "all" } } }', LExit);
  Assert.IsFalse(Hit(LOut, 'missing-begin-end', 's-then'), 'config param: same-line body silent: ' + LOut);
  Assert.IsTrue(Hit(LOut, 'missing-begin-end', 'p-next-line'), 'config param: next-line body fires: ' + LOut);
  Assert.IsTrue(Hit(LOut, 'nil-comparison', 'n-nil'), 'config param: nil-comparison untouched: ' + LOut);

  LOut:= LintFixture([], '{ "params": { "nil-comparison": { "prefer": "sometimes" } } }', LExit);
  Assert.AreNotEqual(0, LExit, 'malformed prefer refused (exit): ' + LOut);
  Assert.IsTrue(LOut.Contains('params.nil-comparison.prefer'), 'malformed prefer refused (message): ' + LOut);
end;

procedure TDLV230HouseProf23Test.ProfileDisabledLists;
var
  LExit: Integer;
begin
  var LBase: string:= LintFixture([], '', LExit);
  Assert.IsTrue(Hit(LBase, 'hardcoded-string', 'h-str'), 'control: hardcoded-string fires: ' + LBase);
  Assert.IsTrue(Hit(LBase, 'grouped-declaration', 'g-grouped'), 'control: grouped-declaration fires: ' + LBase);

  var LDl: string:= LintFixture(['--profile', 'dl-house'], '', LExit);
  Assert.IsFalse(Hit(LDl, 'hardcoded-string', 'h-str'), 'dl-house: hardcoded-string off despite --enable: ' + LDl);
  Assert.IsFalse(Hit(LDl, 'grouped-declaration', 'g-grouped'), 'dl-house: grouped-declaration off: ' + LDl);

  var LOrm: string:= LintFixture(['--profile', 'compact-house'], '', LExit);
  Assert.IsFalse(Hit(LOrm, 'hardcoded-string', 'h-str'), 'compact-house: hardcoded-string off: ' + LOrm);
  Assert.IsTrue(Hit(LOrm, 'grouped-declaration', 'g-grouped'), 'compact-house: grouped-declaration kept: ' + LOrm);
  Assert.IsFalse(Hit(LOrm, 'missing-begin-end', 's-then'), 'compact-house: same-line body silent: ' + LOrm);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230HouseProf23Test);

end.
