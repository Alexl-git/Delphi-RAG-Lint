unit DLT.T4e5.UsesFixJsonAndOnly;

/// <summary>Twin of run_uses_fix_json_and_only.ps1: `uses-fix --format json` and `--only`: the machine-readable candidate list (schema uses-fix/1, move / remove kinds, interface-used units not offered), --only deselects rather than hides, an unmatched selection is reported and deselects everything, "nothing to change" and --apply still emit JSON with applied=false and no .bak, the sweep names the flags that do not apply to it, text mode is unchanged.</summary>
/// <remarks>24 runner checks -> 24 tests, 1:1 (one test per Check of the runner, ids in the runner's order). Candidacy comes from the index; with no real project the compile verification skips every candidate, exactly as the runner states. uses-fix shadow-compiles, so EVERY uses-fix call goes through TT4eDcc.GatedRun (machine-wide gate, max 3 dcc) with TEMP / TMP pointed at a scratch folder (as the runner does) and restored after. Index runs as a spawned engine. Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_fix_json_and_only.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5UsesFixJsonAndOnlyTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UsesFixJsonAndOnlyCheck(const pId: string);
  end;

implementation

uses
  DLT.Temp,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e5.Common;

const
  KEYS: array[0..23] of string = (
  'F0',
  'A1',
  'A2',
  'A3',
  'A4',
  'B1',
  'B2',
  'B3',
  'C1',
  'C2',
  'C3',
  'C4',
  'C5',
  'D1',
  'D2',
  'E5',
  'G1',
  'G2',
  'G3',
  'H8',
  'S1',
  'S2',
  'T1',
  'T2');
  CHECKS: array[0..23] of string = (
  'fixture indexed',
  '1a --format json emits a parseable document',
  '1b it declares its schema',
  '1c it names the unit and the project',
  '1d it reports applied=false on a dry run',
  '2a uMoveMe is offered as a move',
  '2b uDropMe is offered as a remove',
  '2c uKeepMe is NOT offered (referenced from the interface)',
  '3a --only still LISTS the deselected candidate',
  '3b and marks it deselected rather than skipped',
  '3c the selected candidate is NOT deselected',
  '3d the selection is echoed back',
  '3e positive control: no --only means nothing is deselected',
  '4a an unmatched selection is listed under unmatched',
  '4b and every real candidate is deselected',
  '5 "nothing to change" still emits JSON',
  '7a --apply with nothing to change still emits JSON',
  '7b and reports applied=false, because nothing was written',
  '7c and no .bak was left behind (the claim matches the disk)',
  '8 the counts object carries deselected',
  '9a the sweep says --only does not apply to it',
  '9b and says the same of --format json',
  '6a text mode prints no JSON',
  '6b text mode still names the candidates');

function Eng(pFx: TC4Fx; const pTmp: string; const pArgs: array of string): TDLProcResult;
begin
  var OldTemp: string:= TPath.Combine(TDLTemp.Run.Root, 'tmp');  // the run's redirected TEMP = TMP
  var OldTmp: string:= OldTemp;
  SetEnvironmentVariable('TEMP', PChar(pTmp));
  SetEnvironmentVariable('TMP', PChar(pTmp));
  try
    Result:= TT4eDcc.GatedRun(TT3.Exe, pArgs, pFx.Work);
  finally
    SetEnvironmentVariable('TEMP', PChar(OldTemp));
    SetEnvironmentVariable('TMP', PChar(OldTmp));
  end;
end;

function JV(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if (V <> nil) and (V is not TJSONNull) then
    Result:= V.Value;
end;

function Units(pJ: TJSONValue): TArray<string>;
begin
  Result:= nil;
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('items'));
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      Result:= Result + [C4Str(E, 'unit')];
end;

function StatusOf(pJ: TJSONValue; const pUnit: string): string;
begin
  Result:= '';
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('items'));
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if SameText(C4Str(E, 'unit'), pUnit) then
        Exit(C4Str(E, 'status'));
end;

function CountWhere(pJ: TJSONValue; const pUnit, pKind: string; pAny: Boolean): Integer;  // dl:ok boolean-flag-parameter@29d3 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  Result:= 0;
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('items'));
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if (pAny or SameText(C4Str(E, 'unit'), pUnit)) and ((pKind = '') or SameText(C4Str(E, 'kind'), pKind)) then
        Inc(Result);
end;

function Strs(pJ: TJSONValue; const pKey: string): TArray<string>;
begin
  Result:= nil;
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pKey));
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      Result:= Result + [E.Value];
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5UsesFixJsonAndOnlyTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5UsesFixJsonAndOnlyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5usesfixjson');
  var J, Sel, Bad, CleanJ, ApplyJ: TJSONValue;
  J:= nil;
  Sel:= nil;
  Bad:= nil;
  CleanJ:= nil;
  ApplyJ:= nil;
  try
    for var N: string in ['uMoveMe:TMoveMe:Go', 'uDropMe:TDropMe:Nope', 'uKeepMe:TKeepMe:Stay'] do
    begin
      var P: TArray<string>:= N.Split([':']);
      Fx.Put('src\' + P[0] + '.pas', TT5.L(['unit ' + P[0] + ';', 'interface', 'type', '  ' + P[1] + ' = class', '    procedure ' + P[2] + ';', '  end;', 'implementation', 'procedure ' + P[1] + '.' + P[2] + ';', 'begin', 'end;', 'end.']));
    end;
    Fx.Put('src\uMain.pas', TT5.L(['unit uMain;', '', 'interface', '', 'uses', '  uMoveMe,', '  uDropMe,', '  uKeepMe;', '', 'type', '  TMain = class', '    FKeep: TKeepMe;', '    procedure Run;', '  end;', '', 'implementation', '',
      'procedure TMain.Run;', 'var', '  M: TMoveMe;', 'begin', '  M := TMoveMe.Create;', '  try', '    M.Go;', '  finally', '    M.Free;', '  end;', 'end;', '', 'end.']));
    Fx.Put('src\App.dproj', TT5.L(['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '  <ItemGroup>', '    <DCCReference Include="uMain.pas"/>', '    <DCCReference Include="uMoveMe.pas"/>',
      '    <DCCReference Include="uDropMe.pas"/>', '    <DCCReference Include="uKeepMe.pas"/>', '  </ItemGroup>', '</Project>']));
    var Tmp: string:= Fx.P('tmp');
    System.IOUtils.TDirectory.CreateDirectory(Tmp);
    var Db: string:= Fx.P('uf.sqlite');
    var UnitP: string:= Fx.P('src\uMain.pas');
    var Proj: string:= Fx.P('src\App.dproj');
    TT5.Both(Fx, ['index', Fx.P('src'), '--db', Db]);
    Chk('F0', FileExists(Db), Db);
    J:= TT5.Json(Eng(Fx, Tmp, ['uses-fix', UnitP, '--project', Proj, '--db', Db, '--remove-unused', '--format', 'json']).StdOut);
    Chk('A1', J <> nil, 'no JSON object on stdout');
    Chk('A2', JV(J, 'schema') = 'uses-fix/1', 'schema=' + JV(J, 'schema'));
    Chk('A3', C4Rx(JV(J, 'unit'), 'uMain\.pas') and C4Rx(JV(J, 'project'), 'App\.dproj'));
    Chk('A4', JV(J, 'applied') = 'false', 'applied=' + JV(J, 'applied'));
    var Names: TArray<string>:= Units(J);
    Chk('B1', CountWhere(J, 'uMoveMe', 'move', False) = 1, string.Join(', ', Names));
    Chk('B2', CountWhere(J, 'uDropMe', 'remove', False) = 1, string.Join(', ', Names));
    Chk('B3', not TT5.Has(Names, 'uKeepMe'));
    Sel:= TT5.Json(Eng(Fx, Tmp, ['uses-fix', UnitP, '--project', Proj, '--db', Db, '--remove-unused', '--format', 'json', '--only', 'uMoveMe']).StdOut);
    Chk('C1', TT5.Has(Units(Sel), 'uDropMe'));
    Chk('C2', StatusOf(Sel, 'uDropMe') = 'deselected', 'status=' + StatusOf(Sel, 'uDropMe'));
    Chk('C3', StatusOf(Sel, 'uMoveMe') <> 'deselected');
    Chk('C4', TT5.Has(Strs(Sel, 'selection'), 'uMoveMe'));
    var Des: Integer:= 0;
    for var U: string in Units(J) do
      if StatusOf(J, U) = 'deselected' then
        Inc(Des);
    Chk('C5', Des = 0);
    Bad:= TT5.Json(Eng(Fx, Tmp, ['uses-fix', UnitP, '--project', Proj, '--db', Db, '--remove-unused', '--format', 'json', '--only', 'uNoSuchUnit']).StdOut);
    Chk('D1', TT5.Has(Strs(Bad, 'unmatched'), 'uNoSuchUnit'));
    var NotDes: Integer:= 0;
    for var U: string in Units(Bad) do
      if StatusOf(Bad, U) <> 'deselected' then
        Inc(NotDes);
    Chk('D2', NotDes = 0);
    CleanJ:= TT5.Json(Eng(Fx, Tmp, ['uses-fix', Fx.P('src\uKeepMe.pas'), '--project', Proj, '--db', Db, '--format', 'json']).StdOut);
    Chk('E5', (CleanJ <> nil) and (JV(CleanJ, 'schema') = 'uses-fix/1'));
    ApplyJ:= TT5.Json(Eng(Fx, Tmp, ['uses-fix', Fx.P('src\uKeepMe.pas'), '--project', Proj, '--db', Db, '--apply', '--format', 'json']).StdOut);
    Chk('G1', ApplyJ <> nil);
    Chk('G2', JV(ApplyJ, 'applied') = 'false', 'applied=' + JV(ApplyJ, 'applied'));
    Chk('G3', not FileExists(Fx.P('src\uKeepMe.pas') + '.bak'));
    Chk('H8', JV(Sel, 'counts.deselected') <> '');
    var Sweep: TDLProcResult:= Eng(Fx, Tmp, ['uses-fix', '--project', Proj, '--db', Db, '--only', 'uMoveMe', '--format', 'json']);
    Chk('S1', C4Rx(Sweep.StdErr, '--only applies to'), Sweep.StdErr);
    Chk('S2', C4Rx(Sweep.StdErr, '--format json applies to'), Sweep.StdErr);
    var Txt: string:= Eng(Fx, Tmp, ['uses-fix', UnitP, '--project', Proj, '--db', Db, '--remove-unused']).StdOut;
    Chk('T1', not C4Rx(Txt, '"schema"'));
    Chk('T2', C4Rx(Txt, 'uMoveMe') and C4Rx(Txt, 'uDropMe'), Txt);
  finally
    J.Free;
    Sel.Free;
    Bad.Free;
    CleanJ.Free;
    ApplyJ.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e5UsesFixJsonAndOnlyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5UsesFixJsonAndOnlyTest.T1UsesFixJsonAndOnlyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1UsesFixJsonAndOnlyCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5UsesFixJsonAndOnlyTest);

end.
