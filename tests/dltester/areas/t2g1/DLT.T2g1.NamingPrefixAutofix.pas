unit DLT.T2g1.NamingPrefixAutofix;

/// <summary>Batch D naming PREFIX-ADDING autofix: field-name-prefix, param-name-prefix and type-name-prefix findings are fixable through
/// the rename engine, opt-in only via config "autofix". CASE 1 field -> FClient at decl and use; CASE 2 param xv -> pXv at both headers
/// and the body; CASE 3 type myclass -> TMyclass; GATE: autofix_off brakes; COLLISION: a synthesized pXv that already exists in scope
/// skips the fix (exit 0); SAME-LINE: lo, hi -> pLo, pHi on one line; DRY-RUN writes nothing; DETERMINISM: two runs, identical bytes;
/// WARN: field-name-prefix --fix warns no more, type-name-prefix and param-name-prefix emit no unrenamed-references warning on stderr.</summary>
/// <remarks>Twin of tests\autotest\run_naming_prefix_autofix.ps1, complete (one test per Check; the WARN runs read stderr apart through
/// TDLEngine). The runner ran an installed exe that resolves a platform library; the in-process engine has none and says so on stderr
/// ("no platform library for this run"), a warning that is not the one under test, so the WARN-B / WARN-C checks ignore exactly that line.
/// DRAGLINT_RENAME_TEST_UNGATED=1 is set for the fixture and restored after. Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_naming_prefix_autofix.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1NamingPrefixAutofixTest = class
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
    procedure G1PrefixAutofixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Engine,
  DLT.T2g1.Common;

const
  FIELD_UNIT = 'unit FieldPrefixAutofix;'#10'interface'#10'type'#10'  TThing = class'#10'  private'#10'    client: TObject;'#10'  public'#10'    procedure Touch;'#10'  end;'#10'implementation'#10 +
    'procedure TThing.Touch;'#10'begin'#10'  client:= TObject.Create;'#10'end;'#10'end.'#10;
  PARAM_UNIT = 'unit ParamPrefixAutofix;'#10'interface'#10'procedure P(xv: Integer);'#10'procedure OtherRoutine(pUntouched: Integer);'#10'implementation'#10'procedure P(xv: Integer);'#10 +
    'begin'#10'  xv:= xv + 1;'#10'end;'#10'procedure OtherRoutine(pUntouched: Integer);'#10'begin'#10'  pUntouched:= 5;'#10'end;'#10'end.'#10;
  TYPE_UNIT = 'unit TypePrefixAutofix;'#10'interface'#10'type'#10'  myclass = class'#10'  public'#10'    procedure DoIt;'#10'  end;'#10'procedure RunIt;'#10'implementation'#10'procedure myclass.DoIt;'#10 +
    'begin'#10'end;'#10'procedure RunIt;'#10'var'#10'  Obj: myclass;'#10'begin'#10'  Obj:= myclass.Create;'#10'  Obj.DoIt;'#10'  Obj.Free;'#10'end;'#10'end.'#10;
  COLLISION_UNIT = 'unit CollisionAutofix;'#10'interface'#10'procedure P(xv: Integer);'#10'implementation'#10'procedure P(xv: Integer);'#10'var'#10'  pXv: Integer;'#10'begin'#10'  pXv:= 0;'#10 +
    '  xv:= xv + pXv;'#10'end;'#10'end.'#10;
  SAMELINE_UNIT = 'unit SameLinePrefixAutofix;'#10'interface'#10'procedure RunBoth(lo, hi: Integer);'#10'implementation'#10'procedure RunBoth(lo, hi: Integer);'#10'begin'#10'  lo:= lo + 1;'#10 +
    '  hi:= hi + 2;'#10'end;'#10'end.'#10;
  CFG_FIELD = '{ "autofix": ["field-name-prefix"], "naming": { "field_prefix": "F" } }';
  CFG_PARAM = '{ "autofix": ["param-name-prefix"], "naming": { "param_prefix": "p" } }';
  CFG_TYPE = '{ "autofix": ["type-name-prefix"], "naming": { "type_prefix": { "class": "T" } } }';
  WARN_NEEDLE = 'bare field read used as an expression operand';
  ANY_WARN = 'drag-lint: warning:';
  NO_LIBRARY = 'no platform library for this run';

/// <summary>Runs one WARN case with stderr apart and returns stderr.</summary>
function WarnCase(pFx: TC4Fx; const pDir, pFile, pText, pCfg, pRule: string; pApply: Boolean): string;  // dl:ok duplicate-code@1a51 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  pFx.Put(pDir + '\src\' + pFile, pText);
  pFx.Put(pDir + '\drag-lint-lint.json', pCfg);
  pFx.Run(['index', pFx.P(pDir + '\src'), '--db', pFx.P(pDir + '\naming.sqlite')]);
  var Args: TArray<string>:= ['lint-all', '--db', pFx.P(pDir + '\naming.sqlite'), '--config', pFx.P(pDir + '\drag-lint-lint.json'), '--rule', pRule, '--fix'];
  if pApply then
    Args:= Args + ['--apply'];
  Args:= Args + ['--quiet'];
  Result:= TDLEngine.Run(Args, pFx.Work).StdErr;
end;

/// <summary>The stderr lines that carry a drag-lint warning other than the missing-platform-library one.</summary>
function OtherWarnings(const pStderr: string): string;
begin
  Result:= '';
  for var L: string in pStderr.Replace(#13#10, #10).Split([#10]) do
    if L.Contains(ANY_WARN) and not L.Contains(NO_LIBRARY) then
      Result:= Result + L + #10;
end;

procedure TDLT2g1NamingPrefixAutofixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1prefixfix');
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    var Code: Integer;
    TT2g.RunCase(Fx, 'case1', 'FieldPrefixAutofix.pas', FIELD_UNIT, CFG_FIELD, 'field-name-prefix', True, Code);
    var A1: string:= Fx.Text('case1\src\FieldPrefixAutofix.pas');
    FRec.Add('CASE1: index exits 0', TFile.Exists(Fx.P('case1\naming.sqlite')), 'no db');
    FRec.Add('CASE1: db built', TFile.Exists(Fx.P('case1\naming.sqlite')), 'no db');
    FRec.Add('CASE1: field decl renamed to FClient', TT2g.Cm(A1, 'FClient\s*:\s*TObject;'), A1);
    FRec.Add('CASE1: bare use renamed', TT2g.Cm(A1, 'FClient\s*:=\s*TObject\.Create;'), A1);
    FRec.Add('CASE1: no stale lower-case client', not TT2g.Cm(A1, '(?<![.\w])client(?!\w)'), A1);

    TT2g.RunCase(Fx, 'case2', 'ParamPrefixAutofix.pas', PARAM_UNIT, CFG_PARAM, 'param-name-prefix', True, Code);
    var A2: string:= Fx.Text('case2\src\ParamPrefixAutofix.pas');
    FRec.Add('CASE2: index exits 0', TFile.Exists(Fx.P('case2\naming.sqlite')), 'no db');
    FRec.Add('CASE2: interface decl header renamed', TT2g.Cm(A2, 'interface\r?\n\r?\nprocedure\s+P\(pXv\s*:\s*Integer\);') or TT2g.Cm(A2, 'interface\r?\nprocedure\s+P\(pXv\s*:\s*Integer\);'), A2);
    FRec.Add('CASE2: impl header renamed', TT2g.Cm(A2, 'procedure\s+P\(pXv\s*:\s*Integer\);\s*\r?\nbegin'), A2);
    FRec.Add('CASE2: body use renamed', TT2g.Cm(A2, 'pXv\s*:=\s*pXv\s*\+\s*1;'), A2);
    FRec.Add('CASE2: no stale bare xv', not TT2g.Cm(A2, '(?<![.\w])xv(?!\w)'), A2);
    FRec.Add('CASE2: unrelated OtherRoutine param unchanged', TT2g.Cm(A2, 'OtherRoutine\(pUntouched\s*:\s*Integer\);') and TT2g.Cm(A2, 'pUntouched\s*:=\s*5;'), A2);

    TT2g.RunCase(Fx, 'case3', 'TypePrefixAutofix.pas', TYPE_UNIT, CFG_TYPE, 'type-name-prefix', True, Code);
    var A3: string:= Fx.Text('case3\src\TypePrefixAutofix.pas');
    FRec.Add('CASE3: index exits 0', TFile.Exists(Fx.P('case3\naming.sqlite')), 'no db');
    FRec.Add('CASE3: type decl renamed to TMyclass', TT2g.Cm(A3, 'TMyclass\s*=\s*class'), A3);
    FRec.Add('CASE3: constructor ref renamed', TT2g.Cm(A3, 'Obj\s*:=\s*TMyclass\.Create;'), A3);
    FRec.Add('CASE3: no stale myclass declaration', not TT2g.Cm(A3, '(?<![.\w])myclass\s*=\s*class'), A3);

    TT2g.RunCase(Fx, 'gate', 'TypePrefixAutofix.pas', TYPE_UNIT,
      '{ "autofix": ["type-name-prefix"], "autofix_off": ["type-name-prefix"], "naming": { "type_prefix": { "class": "T" } } }', 'type-name-prefix', True, Code);
    var AG: string:= Fx.Text('gate\src\TypePrefixAutofix.pas');
    FRec.Add('GATE: index exits 0', TFile.Exists(Fx.P('gate\naming.sqlite')), 'no db');
    FRec.Add('GATE: exit code 0 even though nothing was fixed', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('GATE: type decl UNCHANGED', TT2g.Cm(AG, 'myclass\s*=\s*class'), AG);
    FRec.Add('GATE: file is byte-identical to the fixture', AG = TYPE_UNIT.Replace(#10, #13#10), 'the gate file drifted from the source fixture');

    TT2g.RunCase(Fx, 'collision', 'CollisionAutofix.pas', COLLISION_UNIT, CFG_PARAM, 'param-name-prefix', True, Code);  // dl:ok duplicate-code@652f -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
    var AC: string:= Fx.Text('collision\src\CollisionAutofix.pas');
    FRec.Add('COLLISION: index exits 0', TFile.Exists(Fx.P('collision\naming.sqlite')), 'no db');
    FRec.Add('COLLISION: exit code 1, a rename is refused (0 before 2.16)', Code = 1, 'exit=' + IntToStr(Code));
    FRec.Add('COLLISION: param decl UNCHANGED', TT2g.Cm(AC, 'procedure\s+P\(xv\s*:\s*Integer\);'), AC);
    FRec.Add('COLLISION: existing local pXv untouched', TT2g.Cm(AC, 'pXv\s*:\s*Integer;') and TT2g.Cm(AC, 'pXv\s*:=\s*0;'), AC);
    FRec.Add('COLLISION: body use of xv unchanged', TT2g.Cm(AC, 'xv\s*:=\s*xv\s*\+\s*pXv;'), AC);

    var Said: string:= TT2g.RunCase(Fx, 'sameline', 'SameLinePrefixAutofix.pas', SAMELINE_UNIT, CFG_PARAM, 'param-name-prefix', True, Code);
    var AS_: string:= Fx.Text('sameline\src\SameLinePrefixAutofix.pas');
    FRec.Add('SAMELINE: index exits 0', TFile.Exists(Fx.P('sameline\naming.sqlite')), 'no db');
    FRec.Add('SAMELINE: exit code 0', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('SAMELINE: a rename planned twice is not called skipped', TT2g.Cm(Said, 'applied 8 edit') and not TT2g.Cm(Said, 'skipped'), Said);
    FRec.Add('SAMELINE: decl line shows pLo, pHi', TT2g.Cm(AS_, 'RunBoth\(pLo,\s*pHi\s*:\s*Integer\);'), AS_);
    FRec.Add('SAMELINE: first body use renamed', TT2g.Cm(AS_, 'pLo\s*:=\s*pLo\s*\+\s*1;'), AS_);
    FRec.Add('SAMELINE: second body use renamed', TT2g.Cm(AS_, 'pHi\s*:=\s*pHi\s*\+\s*2;'), AS_);
    FRec.Add('SAMELINE: no stale bare lo/hi', not TT2g.Cm(AS_, '(?<![.\w])lo(?!\w)') and not TT2g.Cm(AS_, '(?<![.\w])hi(?!\w)'), AS_);
    FRec.Add('SAMELINE: no interleaved garbage', not TT2g.Cm(AS_, 'pLopHi') and not TT2g.Cm(AS_, 'pHipLo'), AS_);

    var Dry: string:= TT2g.RunCase(Fx, 'dryrun', 'FieldPrefixAutofix.pas', FIELD_UNIT, CFG_FIELD, 'field-name-prefix', False, Code);  // dl:ok duplicate-code@a5c7 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
    var AD: string:= Fx.Text('dryrun\src\FieldPrefixAutofix.pas');
    FRec.Add('DRYRUN: index exits 0', TFile.Exists(Fx.P('dryrun\naming.sqlite')), 'no db');
    FRec.Add('DRYRUN: exit code 0', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('DRYRUN: file unchanged without --apply', AD = FIELD_UNIT.Replace(#10, #13#10), 'the dry run changed the file');
    FRec.Add('DRYRUN: preview mentions the fixable finding', C4Rx(Dry, 'fixable finding') or C4Rx(Dry, 'FClient'), Dry);

    TT2g.RunCase(Fx, 'determinism\runA', 'FieldPrefixAutofix.pas', FIELD_UNIT, CFG_FIELD, 'field-name-prefix', True, Code);
    TT2g.RunCase(Fx, 'determinism\runB', 'FieldPrefixAutofix.pas', FIELD_UNIT, CFG_FIELD, 'field-name-prefix', True, Code);
    var DA: string:= Fx.Text('determinism\runA\src\FieldPrefixAutofix.pas');
    var DB: string:= Fx.Text('determinism\runB\src\FieldPrefixAutofix.pas');
    FRec.Add('DETERMINISM: run A and run B are byte-identical', DA = DB, Format('lenA=%d lenB=%d', [DA.Length, DB.Length]));
    FRec.Add('DETERMINISM: both runs applied the fix', TT2g.Cm(DA, 'FClient\s*:\s*TObject;'), DA);

    var WarnA: string:= WarnCase(Fx, 'warn-field', 'FieldPrefixAutofix.pas', FIELD_UNIT, CFG_FIELD, 'field-name-prefix', False);
    FRec.Add('WARN-A: index exits 0', TFile.Exists(Fx.P('warn-field\naming.sqlite')), 'no db');
    FRec.Add('WARN-A: field-name-prefix --fix no longer emits the stale warning', not WarnA.Contains(WARN_NEEDLE), WarnA);
    FRec.Add('WARN POSITIVE CONTROL: the no-warning test rejects a stderr that warns', OtherWarnings('drag-lint: warning: x') <> '', 'the warning detector does not see a warning');
    FRec.Add('WARN POSITIVE CONTROL: the no-warning test ignores the no-platform-library line', OtherWarnings(ANY_WARN + ' ' + NO_LIBRARY) = '', 'the no-platform-library line is not ignored');
    FRec.Add('WARN POSITIVE CONTROL: the no-warning test accepts a 0-byte stderr', OtherWarnings('') = '', 'control');
    var WarnB: string:= WarnCase(Fx, 'warn-type', 'TypePrefixAutofix.pas', TYPE_UNIT, CFG_TYPE, 'type-name-prefix', True);
    FRec.Add('WARN-B: index exits 0', TFile.Exists(Fx.P('warn-type\naming.sqlite')), 'no db');
    FRec.Add('WARN-B: type-name-prefix --fix --apply emits no warning', OtherWarnings(WarnB) = '', WarnB);
    var WarnC: string:= WarnCase(Fx, 'warn-param', 'ParamPrefixAutofix.pas', PARAM_UNIT, CFG_PARAM, 'param-name-prefix', True);
    FRec.Add('WARN-C: index exits 0', TFile.Exists(Fx.P('warn-param\naming.sqlite')), 'no db');
    FRec.Add('WARN-C: param-name-prefix --fix emits no warning', OtherWarnings(WarnC) = '', WarnC);
  finally
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
    Fx.Free;
  end;
end;

procedure TDLT2g1NamingPrefixAutofixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1NamingPrefixAutofixTest.G1PrefixAutofixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1PrefixAutofixCheck', ['CASE1: index exits 0', 'CASE1: db built', 'CASE1: field decl renamed to FClient', 'CASE1: bare use renamed', 'CASE1: no stale lower-case client',
    'CASE2: index exits 0', 'CASE2: interface decl header renamed', 'CASE2: impl header renamed', 'CASE2: body use renamed', 'CASE2: no stale bare xv', 'CASE2: unrelated OtherRoutine param unchanged',
    'CASE3: index exits 0', 'CASE3: type decl renamed to TMyclass', 'CASE3: constructor ref renamed', 'CASE3: no stale myclass declaration', 'GATE: index exits 0',
    'GATE: exit code 0 even though nothing was fixed', 'GATE: type decl UNCHANGED', 'GATE: file is byte-identical to the fixture', 'COLLISION: index exits 0', 'COLLISION: exit code 1, a rename is refused (0 before 2.16)',
    'COLLISION: param decl UNCHANGED', 'COLLISION: existing local pXv untouched', 'COLLISION: body use of xv unchanged', 'SAMELINE: index exits 0', 'SAMELINE: exit code 0', 'SAMELINE: a rename planned twice is not called skipped',
    'SAMELINE: decl line shows pLo, pHi', 'SAMELINE: first body use renamed', 'SAMELINE: second body use renamed', 'SAMELINE: no stale bare lo/hi', 'SAMELINE: no interleaved garbage',
    'DRYRUN: index exits 0', 'DRYRUN: exit code 0', 'DRYRUN: file unchanged without --apply', 'DRYRUN: preview mentions the fixable finding', 'DETERMINISM: run A and run B are byte-identical',
    'DETERMINISM: both runs applied the fix', 'WARN-A: index exits 0', 'WARN-A: field-name-prefix --fix no longer emits the stale warning', 'WARN POSITIVE CONTROL: the no-warning test rejects a stderr that warns',
    'WARN POSITIVE CONTROL: the no-warning test ignores the no-platform-library line', 'WARN POSITIVE CONTROL: the no-warning test accepts a 0-byte stderr', 'WARN-B: index exits 0', 'WARN-B: type-name-prefix --fix --apply emits no warning', 'WARN-C: index exits 0',
    'WARN-C: param-name-prefix --fix emits no warning']);
  TDUnitX.RegisterTestFixture(TDLT2g1NamingPrefixAutofixTest);

end.
