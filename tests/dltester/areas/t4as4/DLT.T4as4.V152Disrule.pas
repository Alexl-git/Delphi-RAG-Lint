unit DLT.T4as4.V152Disrule;

/// <summary>Twin of run_v152_DISRULE.ps1: `rules disable` / `rules enable` at line scope (dl:ok marker), unit scope (rule_overrides exclude_units) and project scope (rule_overrides enabled=false), each with its undo, the config keys kept, the exit-code contract (1 = nothing to undo, 2 = usage) and the 7-bit ASCII + CRLF guarantee.</summary>
/// <remarks>Same 47 checks as the runner, in the runner's order (every step mutates the fixture); every engine call is spawned with the scratch folder as cwd. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_DISRULE.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4V152DisruleTest = class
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
    procedure T4DisruleCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T4as1.Common;

const
  R = 'empty-except';
  OTHER = 'try-except-swallowed';

function UnitText(const pName: string): string;
begin
  Result:= TT4.Ln(['unit ' + pName + ';', '', 'interface', '', 'procedure DoIt(A: Integer);', 'procedure DoTwo(A: Integer);', '', 'implementation', '', 'uses SysUtils;', '',
    'procedure DoIt(A: Integer);', 'var', '  X: Integer;', 'begin', '  try', '    X:= A div 2;', '  except', '  end;', 'end;', '',
    'procedure DoTwo(A: Integer);', 'var', '  X: Integer;', 'begin', '  try', '    X:= A div 3;', '  except', '  end;', 'end;', '', 'end.']);
end;

function Lines(pFx: TC4Fx; const pFile, pCfg, pRule: string): TArray<Integer>;
begin
  Result:= nil;
  for var F: TTwinFind in TT4.Finds(pFx, ['lint', pFile, '--config', pCfg]) do
    if F.Rule = pRule then
      Result:= Result + [F.Line];
end;

function Has(const pList: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pList do
    if L = pLine then
      Exit(True);
end;

function Show(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pList do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

function IsAsciiCrlf(const pPath: string): Boolean;
begin
  Result:= True;
  var B: TBytes:= TFile.ReadAllBytes(pPath);
  for var I: Integer:= 0 to High(B) do
  begin
    if B[I] > 127 then  // dl:ok large-magic-number@5097, magic-literal@5097 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
      Exit(False);
    if (B[I] = 10) and ((I = 0) or (B[I - 1] <> 13)) then  // dl:ok magic-literal@1515 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
      Exit(False);
  end;
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function LoadJson(const pPath: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath, TEncoding.ASCII));
end;

function Str(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  var V: TJSONValue:= nil;
  if pJ <> nil then
    V:= pJ.FindValue(pPath);
  if V <> nil then
    Result:= V.Value;
end;

function ArrHas(pJ: TJSONValue; const pPath, pItem: string): Boolean;
begin
  Result:= False;
  var V: TJSONValue:= nil;
  if pJ <> nil then
    V:= pJ.FindValue(pPath);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if SameText(E.Value, pItem) then
        Exit(True);
end;

function Absent(pJ: TJSONValue; const pPath: string): Boolean;
begin
  Result:= (pJ = nil) or (pJ.FindValue(pPath) = nil);
end;

procedure TDLT4as4V152DisruleTest.SetupFixture;
var
  Out: string;
  Dproj, FxA, FxB, FxC, CfgA, CfgB: string;
  FxAOriginal: TBytes;
  Today: string;

  function Dl(pFx: TC4Fx; const pArgs: array of string): Integer;
  begin
    var Res: TDLProcResult:= TT4.Go(pFx, pArgs);
    Out:= Res.Both;
    Result:= Res.ExitCode;
  end;

  function J(const pPath: string): TJSONValue;
  begin
    Result:= LoadJson(pPath);
  end;

begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4disrule');
  try
    Today:= FormatDateTime('yyyy-mm-dd', Now);
    Fx.Put('projA\FxA.pas', UnitText('FxA'));
    Fx.Put('projA\FxB.pas', UnitText('FxB'));
    Fx.Put('projB\FxC.pas', UnitText('FxC'));
    Fx.Put('projA\App.dproj', '<Project/>'#13#10);
    Fx.Put('projA\drag-lint-lint.json', '{'#13#10'  "disabled": ["magic-literal"]'#13#10'}'#13#10);
    Fx.Put('projB\drag-lint-lint.json', '{}'#13#10);
    FxA:= Fx.P('projA\FxA.pas');
    FxB:= Fx.P('projA\FxB.pas');
    FxC:= Fx.P('projB\FxC.pas');
    CfgA:= Fx.P('projA\drag-lint-lint.json');
    CfgB:= Fx.P('projB\drag-lint-lint.json');
    Dproj:= Fx.P('projA\App.dproj');
    FxAOriginal:= TFile.ReadAllBytes(FxA);
    // baseline
    var BaseA: TArray<Integer>:= Lines(Fx, FxA, CfgA, R);
    FRec.Add('baseline: R fires on FxA:18 and FxA:28', Has(BaseA, 18) and Has(BaseA, 28), 'got ' + Show(BaseA));  // dl:ok large-magic-number@0062, magic-literal@0062 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('baseline: R fires on FxB', Length(Lines(Fx, FxB, CfgA, R)) = 2, '');
    FRec.Add('baseline: the other rule fires on FxA', Length(Lines(Fx, FxA, CfgA, OTHER)) > 0, '');
    // line scope
    var C: Integer:= Dl(Fx, ['rules', 'disable', '--rule', R, '--scope', 'line', '--file', FxA, '--line', '18', '--reason', 'probe reviewed']);
    FRec.Add('line: disable exits 0', C = 0, 'exit ' + IntToStr(C) + ' out: ' + Out);
    var Line18: string:= TFile.ReadAllText(FxA, TEncoding.ASCII).Split([#13#10])[17];
    FRec.Add('line: marker written on line 18 with the v2 hash', TRegEx.IsMatch(Line18, 'dl:ok ' + TRegEx.Escape(R) + '@[0-9a-f]{4}', [roIgnoreCase]), 'line: ' + Line18);
    FRec.Add('line: marker carries REVIEWED <today> and the reason', TRegEx.IsMatch(Line18, 'REVIEWED ' + Today + '.*probe reviewed', [roIgnoreCase]), 'line: ' + Line18);
    FRec.Add('line: file stays 7-bit ASCII + CRLF', IsAsciiCrlf(FxA), '');
    var AfterA: TArray<Integer>:= Lines(Fx, FxA, CfgA, R);
    FRec.Add('line: R on FxA:18 gone', not Has(AfterA, 18), 'got ' + Show(AfterA));  // dl:ok large-magic-number@1cae, magic-literal@1cae -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('line: twin R on FxA:28 still fires', Has(AfterA, 28), 'got ' + Show(AfterA));  // dl:ok large-magic-number@21be, magic-literal@21be -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('line: config untouched by a line-scope disable', not TFile.ReadAllText(CfgA, TEncoding.ASCII).Contains('rule_overrides'), '');
    C:= Dl(Fx, ['rules', 'enable', '--rule', R, '--scope', 'line', '--in', FxA, '--line', '18']);
    FRec.Add('line: enable exits 0', C = 0, 'exit ' + IntToStr(C) + ' out: ' + Out);
    FRec.Add('line: enable restores FxA byte-identical', SameBytes(TFile.ReadAllBytes(FxA), FxAOriginal), '');
    FRec.Add('line: R on FxA:18 fires again', Has(Lines(Fx, FxA, CfgA, R), 18), '');  // dl:ok large-magic-number@9302, magic-literal@9302 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    C:= Dl(Fx, ['rules', 'enable', '--rule', R, '--scope', 'line', '--in', FxA, '--line', '18']);
    FRec.Add('line: enable with no marker -> exit 1 (nothing to undo)', C = 1, 'exit ' + IntToStr(C));
    // unit scope
    C:= Dl(Fx, ['rules', 'disable', '--rule', R, '--scope', 'unit', '--in', FxA, '--reason', 'unit probe']);
    FRec.Add('unit: disable exits 0', C = 0, 'exit ' + IntToStr(C) + ' out: ' + Out);
    FRec.Add('unit: config stays 7-bit ASCII + CRLF', IsAsciiCrlf(CfgA), '');
    var Ju: TJSONValue:= J(CfgA);
    try
      var E: string:= 'rule_overrides.' + R;
      FRec.Add('unit: entry lists FxA in exclude_units', ArrHas(Ju, E + '.exclude_units', 'FxA'), TFile.ReadAllText(CfgA, TEncoding.ASCII));
      FRec.Add('unit: entry stores reason and date', SameText(Str(Ju, E + '.reason'), 'unit probe') and (Str(Ju, E + '.date') = Today), '');
      FRec.Add('unit: entry has no enabled key', Absent(Ju, E + '.enabled'), '');
      FRec.Add('unit: existing "disabled" key preserved', ArrHas(Ju, 'disabled', 'magic-literal'), '');
    finally
      Ju.Free;
    end;
    FRec.Add('unit: source not touched', SameBytes(TFile.ReadAllBytes(FxA), FxAOriginal), '');
    FRec.Add('unit: R gone in FxA', Length(Lines(Fx, FxA, CfgA, R)) = 0, '');
    FRec.Add('unit: twin R in FxB still fires', Length(Lines(Fx, FxB, CfgA, R)) = 2, '');
    C:= Dl(Fx, ['rules', 'enable', '--rule', R, '--scope', 'unit', '--in', FxA]);
    FRec.Add('unit: enable exits 0', C = 0, 'exit ' + IntToStr(C) + ' out: ' + Out);
    Ju:= J(CfgA);
    try
      FRec.Add('unit: enable removes the emptied entry', Absent(Ju, 'rule_overrides'), TFile.ReadAllText(CfgA, TEncoding.ASCII));
      FRec.Add('unit: "disabled" still preserved', ArrHas(Ju, 'disabled', 'magic-literal'), '');
    finally
      Ju.Free;
    end;
    FRec.Add('unit: R in FxA fires again', Length(Lines(Fx, FxA, CfgA, R)) = 2, '');
    // project scope
    C:= Dl(Fx, ['rules', 'disable', '--rule', R, '--scope', 'project', '--project', Dproj, '--reason', 'project probe', '--json']);
    FRec.Add('project: disable exits 0', C = 0, 'exit ' + IntToStr(C) + ' out: ' + Out);
    var Jo: TJSONValue:= TJSONObject.ParseJSONValue(Out);
    try
      FRec.Add('project: --json answer names rule, scope and config', (Jo <> nil) and SameText(Str(Jo, 'rule'), R) and SameText(Str(Jo, 'scope'), 'project') and
        Str(Jo, 'config').EndsWith('drag-lint-lint.json', True), 'out: ' + Out);
    finally
      Jo.Free;
    end;
    FRec.Add('project: config stays 7-bit ASCII + CRLF', IsAsciiCrlf(CfgA), '');
    var Jp: TJSONValue:= J(CfgA);
    try
      var E: string:= 'rule_overrides.' + R;
      var En: TJSONValue:= Jp.FindValue(E + '.enabled');
      FRec.Add('project: entry says enabled=false with reason and date', (En is TJSONFalse) and SameText(Str(Jp, E + '.reason'), 'project probe') and (Str(Jp, E + '.date') = Today), '');
    finally
      Jp.Free;
    end;
    FRec.Add('project: R gone in FxA', Length(Lines(Fx, FxA, CfgA, R)) = 0, '');
    FRec.Add('project: R gone in FxB', Length(Lines(Fx, FxB, CfgA, R)) = 0, '');
    FRec.Add('project: the other rule still fires in FxA', Length(Lines(Fx, FxA, CfgA, OTHER)) > 0, '');
    FRec.Add('project: twin R in another project still fires', Length(Lines(Fx, FxC, CfgB, R)) = 2, '');
    C:= Dl(Fx, ['rules', 'enable', '--rule', R, '--scope', 'project', '--project', Dproj]);
    FRec.Add('project: enable exits 0', C = 0, 'exit ' + IntToStr(C) + ' out: ' + Out);
    FRec.Add('project: R fires again in FxA and FxB', (Length(Lines(Fx, FxA, CfgA, R)) = 2) and (Length(Lines(Fx, FxB, CfgA, R)) = 2), '');
    Jp:= J(CfgA);
    try
      FRec.Add('project: enable leaves no override behind', Absent(Jp, 'rule_overrides'), '');
      FRec.Add('project: "disabled" still preserved', ArrHas(Jp, 'disabled', 'magic-literal'), '');
    finally
      Jp.Free;
    end;
    C:= Dl(Fx, ['rules', 'enable', '--rule', 'magic-literal', '--scope', 'project', '--project', Dproj]);
    Jp:= J(CfgA);
    try
      FRec.Add('project: enable clears the rule from "disabled"', (C = 0) and not ArrHas(Jp, 'disabled', 'magic-literal'), 'exit ' + IntToStr(C));
    finally
      Jp.Free;
    end;
    C:= Dl(Fx, ['rules', 'enable', '--rule', R, '--scope', 'project', '--project', Dproj]);
    FRec.Add('project: enable with nothing to undo -> exit 1', C = 1, 'exit ' + IntToStr(C));
    // usage
    FRec.Add('usage: no --rule -> 2', Dl(Fx, ['rules', 'disable', '--scope', 'project', '--project', Dproj, '--reason', 'x']) = 2, '');
    FRec.Add('usage: bad --scope -> 2', Dl(Fx, ['rules', 'disable', '--rule', R, '--scope', 'world', '--project', Dproj, '--reason', 'x']) = 2, '');
    FRec.Add('usage: line scope without --line -> 2', Dl(Fx, ['rules', 'disable', '--rule', R, '--scope', 'line', '--in', FxA, '--reason', 'x']) = 2, '');
    FRec.Add('usage: unknown rule -> 2', Dl(Fx, ['rules', 'disable', '--rule', 'no-such-rule-xyz', '--scope', 'project', '--project', Dproj, '--reason', 'x']) = 2, '');
    FRec.Add('usage: disable without --reason -> 2', Dl(Fx, ['rules', 'disable', '--rule', R, '--scope', 'project', '--project', Dproj]) = 2, '');
    Jp:= J(CfgA);
    try
      FRec.Add('usage: refused calls wrote nothing', Absent(Jp, 'rule_overrides'), '');
    finally
      Jp.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4V152DisruleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4V152DisruleTest.T4DisruleCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4DisruleCheck', ['baseline: R fires on FxA:18 and FxA:28', 'baseline: R fires on FxB', 'baseline: the other rule fires on FxA',
    'line: disable exits 0', 'line: marker written on line 18 with the v2 hash', 'line: marker carries REVIEWED <today> and the reason', 'line: file stays 7-bit ASCII + CRLF',
    'line: R on FxA:18 gone', 'line: twin R on FxA:28 still fires', 'line: config untouched by a line-scope disable', 'line: enable exits 0', 'line: enable restores FxA byte-identical',
    'line: R on FxA:18 fires again', 'line: enable with no marker -> exit 1 (nothing to undo)',
    'unit: disable exits 0', 'unit: config stays 7-bit ASCII + CRLF', 'unit: entry lists FxA in exclude_units', 'unit: entry stores reason and date', 'unit: entry has no enabled key',
    'unit: existing "disabled" key preserved', 'unit: source not touched', 'unit: R gone in FxA', 'unit: twin R in FxB still fires', 'unit: enable exits 0',
    'unit: enable removes the emptied entry', 'unit: "disabled" still preserved', 'unit: R in FxA fires again',
    'project: disable exits 0', 'project: --json answer names rule, scope and config', 'project: config stays 7-bit ASCII + CRLF', 'project: entry says enabled=false with reason and date',
    'project: R gone in FxA', 'project: R gone in FxB', 'project: the other rule still fires in FxA', 'project: twin R in another project still fires', 'project: enable exits 0',
    'project: R fires again in FxA and FxB', 'project: enable leaves no override behind', 'project: "disabled" still preserved', 'project: enable clears the rule from "disabled"',
    'project: enable with nothing to undo -> exit 1',
    'usage: no --rule -> 2', 'usage: bad --scope -> 2', 'usage: line scope without --line -> 2', 'usage: unknown rule -> 2', 'usage: disable without --reason -> 2',
    'usage: refused calls wrote nothing']);
  TDUnitX.RegisterTestFixture(TDLT4as4V152DisruleTest);

end.
