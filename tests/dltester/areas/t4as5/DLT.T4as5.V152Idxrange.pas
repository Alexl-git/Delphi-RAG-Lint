unit DLT.T4as5.V152Idxrange;

/// <summary>Twin of run_v152_IDXRANGE.ps1 (1.52 lane IDXRANGE): the index-possibly-out-of-range fixture (18 must-fire lines, the must-not lines, severities, messages), default ON, the rule catalogue entry, the manual-only autofix on a scratch copy (guard line, uses clause, unanchorable access, idempotence), an exported routine keeping its parameter hint and the exception_class config error.</summary>
/// <remarks>Same checks as the runner, one test per Check line in the runner's order; the runner's duplicated "exported routine" block (it runs twice) is twinned as two tests, "first copy" and "second copy". The fixture is linted in place in the repo (read-only) with the repo root as cwd, as the runner does; the autofix part runs on a scratch copy. Every engine call is spawned. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_IDXRANGE.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V152IdxrangeTest = class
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
    procedure T5IdxrangeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4as5.Common;

const
  RULE = 'index-possibly-out-of-range';
  FIRES: array[0..17] of Integer = (26, 38, 50, 60, 66, 161, 209, 242, 262, 284, 324, 358, 382, 412, 425, 468, 491, 517);
  SILENT: array[0..50] of Integer = (74, 75, 83, 84, 91, 95, 96, 105, 107, 115, 118, 125, 128, 136, 137, 146, 147, 152, 154, 169, 174, 183, 184, 185, 193, 199, 200, 218, 219, 221, 222,
    234, 235, 252, 253, 273, 274, 294, 297, 306, 309, 344, 368, 401, 403, 424, 433, 440, 461, 502, 507);
  NSILENT = 51;
  NEXPECTED = 18;

function CheckIds: TArray<string>;
begin
  Result:= nil;
  for var L: Integer in FIRES do
    Result:= Result + ['fires at line ' + IntToStr(L)];
  for var I: Integer:= 0 to NSILENT - 1 do
    Result:= Result + ['silent at line ' + IntToStr(SILENT[I])];
  Result:= Result + ['exactly 18 findings', 'unproven parallel array is a warning on the for line', 'parallel message names the other bound',
    'index from a map lookup is a hint (ORM3 uJobList:997)', 'bad local caller keeps the parameter hint', 'parameter case is a hint', 'write case is a warning',
    'message names the access line', 'positive control: config enables it without --rule', 'default OFF from 2.4 (IDXEVID24): silent without a config',
    'rules --json lists the rule', 'default_enabled false from 2.4 (owner O-FP8)', 'fixable true', 'fix_manual_only true', 'param exception_class default EArgumentOutOfRangeException',
    'fix fixture: 2 findings before the fix', 'batch --fix leaves the manual-only guard out', 'batch --fix names the manual-only rule', 'guard line inserted with the configured class',
    'guard line sits right before the access', 'System.Math added to uses', 'System.SysUtils added to uses', 'unanchorable access untouched',
    'after the fix only the unanchorable finding is left', 'second --fix has nothing to fix', 'exported routine keeps the parameter hint (first copy)',
    'exported routine keeps the parameter hint (second copy)', 'invalid exception_class is a config error'];
end;

// A text member of a JSON object; empty when absent.
function Txt(pJ: TJSONValue; const pName: string): string;
begin
  Result:= '';
  var V: TJSONValue:= nil;
  if pJ <> nil then
    V:= pJ.FindValue(pName);
  if V <> nil then
    Result:= V.Value;
end;

// The findings of the rule in an engine answer (a JSON array of findings); the caller frees pRoot.
function RuleFindings(pRoot: TJSONValue): TArray<TJSONValue>;
begin
  Result:= nil;
  if pRoot is TJSONArray then
    for var E: TJSONValue in TJSONArray(pRoot) do
      if Txt(E, 'rule') = RULE then
        Result:= Result + [E];
end;

// The finding on a start line; nil when none.
function OnLine(const pF: TArray<TJSONValue>; pLine: Integer): TJSONValue;
begin
  Result:= nil;
  for var E: TJSONValue in pF do
    if Txt(E, 'start_line') = IntToStr(pLine) then
      Exit(E);
end;

// True when some line of the array equals a text (case-insensitive, as -contains).
function HasLine(const pLines: TArray<string>; const pText: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if SameText(L, pText) then
      Exit(True);
end;

// Number of lines of the array that match a pattern (the runners' `$out -match`).
function CountLines(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TT45.Rx(L, pPattern) then
      Inc(Result);
end;

procedure TDLT4as5V152IdxrangeTest.SetupFixture;
var
  Fx: TC4Fx;
  Root: string;

  procedure Lint(const pPath, pCfg: string; pNarrow: Boolean; out pRoot: TJSONValue; out pF: TArray<TJSONValue>);  // dl:ok boolean-flag-parameter@2550 -- REVIEWED 2026-12-07 DTEST4A: private fixture-text builder of this one twin, called twice with literal flags; splitting it would duplicate the builder
  begin
    var A: TArray<string>:= ['lint', pPath];
    if pNarrow then
      A:= A + ['--rule', RULE];
    A:= A + ['--json'];
    if pCfg <> '' then
      A:= A + ['--config', pCfg];
    pRoot:= TT45.Json(TT45.Go(Fx, A).StdOut);
    pF:= RuleFindings(pRoot);
  end;

var
  R1, R2, R3, R4: TJSONValue;
  F, F2, F3: TArray<TJSONValue>;
begin
  FRec:= TC4Rec.Create;
  Fx:= TC4Fx.Create('t4as5idxrange');
  R1:= nil;
  R2:= nil;
  R3:= nil;
  R4:= nil;
  try
    Root:= TDLPaths.RepoRoot;
    Fx.Cwd:= Root;
    var Fixture: string:= TDLPaths.Repo('tests\lint\index-possibly-out-of-range.pas');
    var CfgOn: string:= TDLPaths.Repo('tests\lint\index-possibly-out-of-range.config.json');
    // 1 + 2: fixture expectations
    Lint(Fixture, CfgOn, True, R1, F);
    for var L: Integer in FIRES do
      FRec.Add('fires at line ' + IntToStr(L), OnLine(F, L) <> nil, '');
    for var I: Integer:= 0 to NSILENT - 1 do
      FRec.Add('silent at line ' + IntToStr(SILENT[I]), OnLine(F, SILENT[I]) = nil, '');
    FRec.Add('exactly 18 findings', Length(F) = NEXPECTED, 'got ' + IntToStr(Length(F)));
    FRec.Add('unproven parallel array is a warning on the for line', Txt(OnLine(F, 242), 'severity') = 'warning', '');  // dl:ok large-magic-number@d904, magic-literal@d904 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('parallel message names the other bound', TT45.Rx(Txt(OnLine(F, 242), 'message'), 'Names\.Count'), '');  // dl:ok large-magic-number@9e38, magic-literal@9e38 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('index from a map lookup is a hint (ORM3 uJobList:997)', Txt(OnLine(F, 491), 'severity') = 'hint', '');  // dl:ok large-magic-number@351f, magic-literal@351f -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('bad local caller keeps the parameter hint', Txt(OnLine(F, 358), 'severity') = 'hint', '');  // dl:ok large-magic-number@a02e, magic-literal@a02e -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('parameter case is a hint', Txt(OnLine(F, 66), 'severity') = 'hint', '');  // dl:ok large-magic-number@78ba, magic-literal@78ba -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('write case is a warning', Txt(OnLine(F, 26), 'severity') = 'warning', '');  // dl:ok large-magic-number@fdd1, magic-literal@fdd1 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('message names the access line', TT45.Rx(Txt(OnLine(F, 26), 'message'), 'reaches A\[i\] at line 27'), '');  // dl:ok large-magic-number@da2f, magic-literal@da2f -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    // 3: default ON
    Lint(Fixture, '', False, R2, F2);
    Lint(Fixture, CfgOn, False, R3, F3);
    FRec.Add('positive control: config enables it without --rule', Length(F3) = NEXPECTED, 'got ' + IntToStr(Length(F3)));
    FRec.Add('default OFF from 2.4 (IDXEVID24): silent without a config', Length(F2) = 0, 'got ' + IntToStr(Length(F2)));
    // 4: catalogue
    var Cat: TJSONValue:= nil;
    var Cj: TJSONValue:= TT45.Json(TT45.Go(Fx, ['rules', '--json']).StdOut);
    try
      var Rs: TJSONValue:= nil;
      if Cj <> nil then
        Rs:= Cj.FindValue('rules');
      if Rs is TJSONArray then
        for var E: TJSONValue in TJSONArray(Rs) do
          if Txt(E, 'id') = RULE then
            Cat:= E;
      FRec.Add('rules --json lists the rule', Cat <> nil, '');
      FRec.Add('default_enabled false from 2.4 (owner O-FP8)', (Cat <> nil) and (Cat.FindValue('default_enabled') is TJSONFalse), '');
      FRec.Add('fixable true', (Cat <> nil) and (Cat.FindValue('fixable') is TJSONTrue), '');
      FRec.Add('fix_manual_only true', (Cat <> nil) and (Cat.FindValue('fix_manual_only') is TJSONTrue), '');
      var Def: string:= '';
      if (Cat <> nil) and (Cat.FindValue('params') is TJSONArray) then
        for var P: TJSONValue in TJSONArray(Cat.FindValue('params')) do
          if Txt(P, 'name') = 'exception_class' then
          begin
            Def:= Txt(P, 'default');
            Break;
          end;
      FRec.Add('param exception_class default EArgumentOutOfRangeException', Def = 'EArgumentOutOfRangeException', Def);
    finally
      Cj.Free;
    end;
    // 5 + 6: autofix on a scratch copy
    Fx.Put('FixIdx.pas', TT45.Ln(['unit FixIdx;', '', 'interface', '', 'implementation', '', 'uses', '  System.Classes;', '', 'function Calc: Integer;', 'begin', '  Result:= 42;', 'end;', '',
      'procedure PlainCalc;', 'var', '  A: array[0..9] of Integer;', '  i: Integer;', 'begin', '  i:= Calc;', '  A[i]:= 1;', 'end;', '',
      'procedure NoAnchor(const D: TArray<Integer>; X: Boolean);', 'var', '  i: Integer;', 'begin', '  i:= Calc;', '  if X then D[i]:= 1;', 'end;', '', 'end.']));
    var Pas: string:= Fx.P('FixIdx.pas');
    Fx.Put('cfg.json', '{ "enabled": ["' + RULE + '"], "params": { "' + RULE + '": { "exception_class": "EMyIndexError" } } }');
    var Cfg: string:= Fx.P('cfg.json');
    var R5: TJSONValue;
    var Before: TArray<TJSONValue>;
    Lint(Pas, Cfg, True, R4, Before);
    FRec.Add('fix fixture: 2 findings before the fix', Length(Before) = 2, 'got ' + IntToStr(Length(Before)));
    var BatchErr: string:= TT45.Go(Fx, ['lint', '--in', Pas, '--fix', '--config', Cfg, '--apply', '--no-compile-gate', '--no-backup']).Both;
    FRec.Add('batch --fix leaves the manual-only guard out', not TT45.Rx(TFile.ReadAllText(Pas, TEncoding.ASCII), 'InRange'), '');
    FRec.Add('batch --fix names the manual-only rule', TT45.Rx(BatchErr, 'manual only.*' + RULE), BatchErr);
    TT45.Go(Fx, ['lint', '--in', Pas, '--fix', '--config', Cfg, '--fix-rule', RULE, '--apply', '--no-compile-gate', '--no-backup']);
    var Outp: TArray<string>:= TFile.ReadAllLines(Pas);
    var Guard: string:= '  if not InRange(i, Low(A), High(A)) then raise EMyIndexError.CreateFmt(''A index %d outside %d..%d in PlainCalc'', [i, Low(A), High(A)]);';
    var Gi: Integer:= -1;
    for var I: Integer:= 0 to High(Outp) do
      if SameText(Outp[I], Guard) then
      begin
        Gi:= I;
        Break;
      end;
    FRec.Add('guard line inserted with the configured class', Gi >= 0, '');
    FRec.Add('guard line sits right before the access', (Gi >= 0) and (Gi < High(Outp)) and SameText(Outp[Gi + 1], '  A[i]:= 1;'), '');
    FRec.Add('System.Math added to uses', CountLines(Outp, '^\s*System\.Math,') = 1, '');
    FRec.Add('System.SysUtils added to uses', CountLines(Outp, '^\s*System\.SysUtils,') = 1, '');
    FRec.Add('unanchorable access untouched', HasLine(Outp, '  if X then D[i]:= 1;') and (CountLines(Outp, 'D index') = 0), '');
    var After: TArray<TJSONValue>;
    Lint(Pas, Cfg, True, R5, After);
    try
      FRec.Add('after the fix only the unanchorable finding is left', (Length(After) = 1) and TT45.Rx(Txt(After[0], 'message'), 'no autofix'), 'got ' + IntToStr(Length(After)));
    finally
      R5.Free;
    end;
    var Again: string:= TT45.Go(Fx, ['lint', '--in', Pas, '--fix', '--config', Cfg, '--fix-rule', RULE]).StdOut;
    FRec.Add('second --fix has nothing to fix', TT45.Rx(Again, 'no fixable findings'), Again);
    // 1b: an exported routine keeps its parameter hint (the runner runs this block twice)
    Fx.Put('ExpIdx.pas', TT45.Ln(['unit ExpIdx;', '', 'interface', '', 'function PubAt(const D: TArray<Integer>; Idx: Integer): Integer;', '', 'implementation', '',
      'function PubAt(const D: TArray<Integer>; Idx: Integer): Integer;', 'begin', '  Result:= D[Idx];', 'end;', '', 'function SumPub(const D: TArray<Integer>): Integer;', 'var', '  k: Integer;',
      'begin', '  Result:= 0;', '  for k:= 0 to High(D) do', '    Result:= Result + PubAt(D, k);', 'end;', '', 'end.']));
    for var Copy: string in ['first copy', 'second copy'] do
    begin
      var R6: TJSONValue;
      var Ef: TArray<TJSONValue>;
      Lint(Fx.P('ExpIdx.pas'), '', True, R6, Ef);
      try
        FRec.Add('exported routine keeps the parameter hint (' + Copy + ')', (Length(Ef) = 1) and (Txt(Ef[0], 'start_line') = '11') and (Txt(Ef[0], 'severity') = 'hint'), 'got ' + IntToStr(Length(Ef)));
      finally
        R6.Free;
      end;
    end;
    Fx.Put('bad.json', '{ "enabled": ["' + RULE + '"], "params": { "' + RULE + '": { "exception_class": "E Bad; x" } } }');
    var ErrText: string:= TDLProcess.Run(TDLPaths.EngineExe, ['lint', Pas, '--config', Fx.P('bad.json'), '--json'], Fx.Work, DLT_DEFAULT_TIMEOUT_MS, True).Both;
    { pAllowCrash: the config-error FATAL is what this check asserts }
    FRec.Add('invalid exception_class is a config error', TT45.Rx(ErrText, 'exception_class must be a Pascal class name'), ErrText);
  finally
    R4.Free;
    R3.Free;
    R2.Free;
    R1.Free;
    Fx.Free;
  end;
end;

procedure TDLT4as5V152IdxrangeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V152IdxrangeTest.T5IdxrangeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5IdxrangeCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT4as5V152IdxrangeTest);

end.
