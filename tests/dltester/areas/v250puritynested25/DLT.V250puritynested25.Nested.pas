unit DLT.V250puritynested25.Nested;

/// <summary>2.5 PURITYNESTED25: two remaining causes of an unsound 'g' (writes global state) after PURITYRAISE25.
///   1. a NESTED routine that writes a by-value parameter of the routine around it (System.SysUtils
///      FloatToDecimal.CurrToDecimal writes the outer Decimals) writes the enclosing frame, exactly like an outer
///      local: no 'g' for the nested routine and none for the outer routine's callers. Controls: a nested write
///      to a unit var (BumpG / OuterGlobal) and to an outer `var` parameter (BumpV / OuterVar) keep their effect.
///   2. a call to a System runtime-error routine (Error, ErrorAt, RunErrorAt, _RunError ... -- noreturn: they
///      raise or halt) is the raise path and adds no 'g' (TList&lt;T&gt;.Create -> UpdateComparer -> _Default ->
///      _LookupVtableInfo -> System.Error). Controls: System.Error itself and System.SetRt (UseSetRt) stay 'g'.</summary>
/// <remarks>Spawned in-process engine; index --deep over two fixture units (a stand-in `System` unit, named in
/// the project unit's uses so its calls bind, and the project unit), the stored effect_summary read back with
/// sql, then lint-all --library-db none with side-effect-in-short-circuit. Category v250puritynested25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The nested-frame and runtime-error purity exemptions, with positive controls.</summary>
  [TestFixture]
  [Category('v250puritynested25')]
  TDLTV250puritynested25NestedTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, reads the summaries and runs the rule once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250puritynested25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  CT_SYS =
    'unit System;'#10#10'interface'#10#10'var'#10'  GRt: Integer;'#10#10 +
    'procedure Error(Code: Integer);'#10 +
    'procedure SetRt(V: Integer);'#10#10 +
    'implementation'#10#10 +
    'procedure Error(Code: Integer);'#10'begin'#10'  GRt:= Code;'#10'end;'#10#10 +
    'procedure SetRt(V: Integer);'#10'begin'#10'  GRt:= V;'#10'end;'#10#10'end.'#10;

  CT_SRC =
    'unit PrNx;'#10#10'interface'#10#10'uses'#10'  System;'#10#10 +
    'var'#10'  GLast: Integer;'#10#10 +
    'function OuterParam(K: Integer): Integer;'#10 +
    'function OuterLocal(K: Integer): Integer;'#10 +
    'function OuterGlobal(K: Integer): Integer;'#10 +
    'function OuterVar(var K: Integer): Integer;'#10 +
    'function UseErr(K: Integer): Integer;'#10 +
    'function UseSetRt(K: Integer): Integer;'#10 +
    'procedure Run(Ok: Boolean; K: Integer);'#10#10 +
    'implementation'#10#10 +
    'function OuterParam(K: Integer): Integer;'#10 +
    '  procedure Bump;'#10'  begin'#10'    K:= K + 1;'#10'  end;'#10 +
    'begin'#10'  Bump;'#10'  Result:= K;'#10'end;'#10#10 +
    'function OuterLocal(K: Integer): Integer;'#10'var'#10'  N: Integer;'#10 +
    '  procedure BumpN;'#10'  begin'#10'    N:= N + 1;'#10'  end;'#10 +
    'begin'#10'  N:= K;'#10'  BumpN;'#10'  Result:= N;'#10'end;'#10#10 +
    'function OuterGlobal(K: Integer): Integer;'#10 +
    '  procedure BumpG;'#10'  begin'#10'    GLast:= K;'#10'  end;'#10 +
    'begin'#10'  BumpG;'#10'  Result:= K;'#10'end;'#10#10 +
    'function OuterVar(var K: Integer): Integer;'#10 +
    '  procedure BumpV;'#10'  begin'#10'    K:= K + 1;'#10'  end;'#10 +
    'begin'#10'  BumpV;'#10'  Result:= K;'#10'end;'#10#10 +
    'function UseErr(K: Integer): Integer;'#10'begin'#10'  if K < 0 then Error(3);'#10'  Result:= K;'#10'end;'#10#10 +
    'function UseSetRt(K: Integer): Integer;'#10'begin'#10'  SetRt(K);'#10'  Result:= K;'#10'end;'#10#10 +
    'procedure Run(Ok: Boolean; K: Integer);'#10'var'#10'  X: Integer;'#10'begin'#10'  X:= 0;'#10 +
    '  if Ok and (OuterParam(K) > 0) then X:= 1;'#10 +
    '  if Ok and (OuterLocal(K) > 0) then X:= 2;'#10 +
    '  if Ok and (OuterGlobal(K) > 0) then X:= 3;'#10 +
    '  if Ok and (UseErr(K) > 0) then X:= 4;'#10 +
    '  if Ok and (UseSetRt(K) > 0) then X:= 5;'#10 +
    '  if X > 0 then X:= 0;'#10'end;'#10#10'end.'#10;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

/// <summary>The finding lines of pRule in pOut, as ',n,m,' (a line number per finding).</summary>
function HitLines(const pOut, pRule: string): string;
begin
  var Rx: TRegEx:= TRegEx.Create('\((\d+),\d+\):|:(\d+):\d+\s+\[');
  var Sb: TStringBuilder:= TStringBuilder.Create(',');
  try
    for var L: string in pOut.Split([#10]) do
      if L.Contains(pRule) then
      begin
        var M: TMatch:= Rx.Match(L);
        if M.Success then
          for var G: Integer:= 1 to M.Groups.Count - 1 do
            Sb.Append(M.Groups[G].Value);
        Sb.Append(',');
      end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

/// <summary>The stored effect_summary of routine pName in the sql output pOut ('NAME=summary' rows); '#' when the
/// row is missing.</summary>
function SummaryOf(const pOut, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, '(?m)^\s*' + pName + '=(\S*)');
  Result:= if M.Success then M.Groups[1].Value else '#';
end;

procedure TDLTV250puritynested25NestedTest.SetupFixture;
const
  CSesc = 'side-effect-in-short-circuit';
  COutHead = 900; { characters of the tool output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250puritynested25');
  try
    Fx.Put('src\System.pas', CT_SYS);
    Fx.Put('src\PrNx.pas', CT_SRC);
    var Db: string:= Fx.P('pr.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Q: TC4Res:= Fx.Run(['sql', '--db', Db, '--query',
      'SELECT s.name || ''='' || COALESCE(f.effect_summary, '''') || '' '' || COALESCE(f.effect_witness, '''') AS row ' +
      'FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id ' +
      'WHERE s.kind IN (''function'', ''procedure'', ''constructor'') ORDER BY s.name']);
    { id, routine, expected 'g' in its summary 1/0 }
    var Sums: TArray<TArray<string>>:= [
      ['sum_nested_outer_param_not_global', 'Bump', '0'],
      ['sum_outer_param_not_global', 'OuterParam', '0'],
      ['sum_nested_outer_local_not_global', 'BumpN', '0'],
      ['sum_outer_local_not_global', 'OuterLocal', '0'],
      ['sum_nested_unit_var_global', 'BumpG', '1'],
      ['sum_outer_global_global', 'OuterGlobal', '1'],
      ['sum_nested_outer_var_param_kept', 'BumpV', '1'],
      ['sum_runtime_error_itself_global', 'Error', '1'],
      ['sum_calls_runtime_error_not_global', 'UseErr', '0'],
      ['sum_system_other_global', 'UseSetRt', '1']];
    for var C: TArray<string> in Sums do
    begin
      var S: string:= SummaryOf(Q.Out, C[1]);
      var HasG: Boolean:= (',' + S + ',').Contains(',g,');
      var WantG: Boolean:= C[2] <> '0';
      FRec.Add(C[0], (S <> '#') and (HasG = WantG), C[1] + ' effect_summary ''' + S + ''' sql out ' +  // dl:ok string-equality-comparison@46d5 -- REVIEWED 2026-12-23 PURITYNESTED25: Boolean = Boolean (two Boolean locals), not a string comparison -- rule FP, see lane FP-CANDIDATES.md
        Copy(Q.Out, 1, COutHead));
    end;
    var Src: TArray<string>:= Fx.Text('src\PrNx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CSesc]);
    var Hits: string:= HitLines(Lint.Out, CSesc);
    { id, needle, expected 1/0, what }
    var Cases: TArray<TArray<string>>:= [
      ['sesc_outer_param_silent', '(OuterParam(K) > 0) then', '0', 'OuterParam (nested Bump writes K)'],
      ['sesc_outer_local_silent', '(OuterLocal(K) > 0) then', '0', 'OuterLocal (nested BumpN writes N)'],
      ['sesc_outer_global_fires', '(OuterGlobal(K) > 0) then', '1', 'OuterGlobal (nested BumpG writes GLast)'],
      ['sesc_runtime_error_silent', '(UseErr(K) > 0) then', '0', 'UseErr -> System.Error'],
      ['sesc_system_other_fires', '(UseSetRt(K) > 0) then', '1', 'UseSetRt -> System.SetRt']];
    for var C: TArray<string> in Cases do
    begin
      var Ln: Integer:= LineOf(Src, C[1]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      var WantHit: Boolean:= C[2] <> '0';
      FRec.Add(C[0], (Ln > 0) and (Hit = WantHit), C[3] + (if Hit then ' flagged' else ' not flagged') +  // dl:ok string-equality-comparison@1df7 -- REVIEWED 2026-12-23 PURITYNESTED25: Boolean = Boolean (two Boolean locals), not a string comparison -- rule FP, see lane FP-CANDIDATES.md
        ' (line ' + IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250puritynested25NestedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250puritynested25NestedTest.V250puritynested25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250puritynested25Check', ['index', 'sum_nested_outer_param_not_global',
    'sum_outer_param_not_global', 'sum_nested_outer_local_not_global', 'sum_outer_local_not_global',
    'sum_nested_unit_var_global', 'sum_outer_global_global', 'sum_nested_outer_var_param_kept',
    'sum_runtime_error_itself_global', 'sum_calls_runtime_error_not_global', 'sum_system_other_global',
    'sesc_outer_param_silent', 'sesc_outer_local_silent', 'sesc_outer_global_fires', 'sesc_runtime_error_silent',
    'sesc_system_other_fires']);
  TDUnitX.RegisterTestFixture(TDLTV250puritynested25NestedTest);

end.
