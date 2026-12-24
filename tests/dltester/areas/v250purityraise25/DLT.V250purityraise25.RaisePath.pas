unit DLT.V250purityraise25.RaisePath;

/// <summary>2.5 PURITYRAISE25: on a deep platform-library index the purity stage scored TEncoding.GetString,
/// TStringHelper.ToLower, LoadResString, TList.Add and MatchesMask 'g' (writes global state), and every project
/// helper above them inherited it (DEEPLIB25: +1633 side-effect-in-short-circuit, 20/20 FP). Four causes, each
/// fixed narrowly in the purity stage, each with a positive control that still scores 'g':
///   1. the raise path -- a call that is part of a `raise` statement (the raised constructor, or a call in its
///      arguments), and a constructor called in a routine that always ends by raising, add no 'g'. Controls: a
///      direct global write on the raise path (RaiseSet), a constructor in a routine that may return
///      (MaybeFail) or whose raise is conditional (CondFail), and the constructor itself (Make).
///   2. System.LoadResString (the resource-module cache) adds no 'g'.
///   3. System.CopyArray (a runtime data helper) adds no 'g'. Control: System.SetRt, a System routine outside
///      the helper list (UseSetRt).
///   4. a constructor's write to its own instance field declared in a `private var` section is the new
///      object's storage, not global state. Control: a `class var` write (CreateCounted, NewCounted).
///      A METHOD's write to such a field is its own state 's' (SetCount), a class var write 'g' (SetTotal), and a
///      sentinel memo of it stays free (Size).</summary>
/// <remarks>Spawned in-process engine; index --deep over two fixture units (a stand-in `System` unit, named in
/// the project unit's uses so its calls bind, and the project unit), the stored effect_summary read back with sql, then lint-all --library-db none with
/// side-effect-in-short-circuit. Line numbers come from the fixture text. Category v250purityraise25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The four raise-path / runtime-helper purity exemptions, with positive controls.</summary>
  [TestFixture]
  [Category('v250purityraise25')]
  TDLTV250purityraise25RaisePathTest = class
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
    procedure V250purityraise25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  CT_SYS =
    'unit System;'#10#10'interface'#10#10'var'#10'  GRt: Integer;'#10#10 +
    'procedure CopyArray(Dest, Source: Pointer; Count: Integer);'#10 +
    'function LoadResString(P: Pointer): string;'#10 +
    'procedure SetRt(V: Integer);'#10#10 +
    'implementation'#10#10 +
    'procedure CopyArray(Dest, Source: Pointer; Count: Integer);'#10'begin'#10'  GRt:= GRt + Count;'#10'end;'#10#10 +
    'function LoadResString(P: Pointer): string;'#10'begin'#10'  GRt:= 1;'#10'  Result:= '''';'#10'end;'#10#10 +
    'procedure SetRt(V: Integer);'#10'begin'#10'  GRt:= V;'#10'end;'#10#10'end.'#10;

  CT_SRC =
    'unit PrFx;'#10#10'interface'#10#10'uses'#10'  System;'#10#10'type'#10 +
    '  EFx = class'#10'  private'#10'    FMsg: string;'#10'  public'#10 +
    '    constructor Make(const S: string);'#10'    constructor MakeN(N: Integer);'#10'  end;'#10#10 +
    '  TBox = class'#10'  private var'#10'    FCount: Integer;'#10'  private'#10'    class var FTotal: Integer;'#10 +
    '  public'#10'    constructor Create;'#10'    constructor CreateCounted;'#10 +
    '    procedure SetCount(N: Integer);'#10'    procedure SetTotal(N: Integer);'#10'    function Size: Integer;'#10'  end;'#10#10 +
    'var'#10'  GLast: Integer;'#10#10 +
    'function RaiseIf(K: Integer): Integer;'#10 +
    'function RaiseArg(K: Integer): Integer;'#10 +
    'function RaiseSet(K: Integer): Integer;'#10 +
    'procedure Fail(K: Integer);'#10 +
    'function UseFail(K: Integer): Integer;'#10 +
    'procedure MaybeFail(K: Integer);'#10 +
    'procedure CondFail(K: Integer);'#10 +
    'function UseCopy(K: Integer): Integer;'#10 +
    'function UseRes(K: Integer): Integer;'#10 +
    'function UseSetRt(K: Integer): Integer;'#10 +
    'function NewBox(K: Integer): Integer;'#10 +
    'function NewCounted(K: Integer): Integer;'#10 +
    'procedure Run(Ok: Boolean; K: Integer);'#10#10 +
    'implementation'#10#10 +
    'function Note(K: Integer): Integer;'#10'begin'#10'  GLast:= K;'#10'  Result:= K;'#10'end;'#10#10 +
    'constructor EFx.Make(const S: string);'#10'begin'#10'  FMsg:= S;'#10'  GLast:= GLast + 1;'#10'end;'#10#10 +
    'constructor EFx.MakeN(N: Integer);'#10'begin'#10'  GLast:= N;'#10'end;'#10#10 +
    'function RaiseIf(K: Integer): Integer;'#10'begin'#10 +
    '  if K < 0 then raise EFx.Make(''negative'');'#10'  Result:= K;'#10'end;'#10#10 +
    'function RaiseArg(K: Integer): Integer;'#10'begin'#10 +
    '  if K < 0 then'#10'    raise EFx.MakeN('#10'      Note(K));'#10'  Result:= K;'#10'end;'#10#10 +
    'function RaiseSet(K: Integer): Integer;'#10'begin'#10 +
    '  if K < 0 then'#10'  begin'#10'    GLast:= K;'#10'    raise EFx.Make(''negative'');'#10'  end;'#10 +
    '  Result:= K;'#10'end;'#10#10 +
    'procedure Fail(K: Integer);'#10'var'#10'  E: EFx;'#10'begin'#10 +
    '  E:= EFx.Make(''failed'');'#10'  raise E;'#10'end;'#10#10 +
    'function UseFail(K: Integer): Integer;'#10'begin'#10'  if K < 0 then Fail(K);'#10'  Result:= K;'#10'end;'#10#10 +
    'procedure MaybeFail(K: Integer);'#10'var'#10'  E: EFx;'#10'begin'#10 +
    '  E:= EFx.Make(''maybe'');'#10'  if K < 0 then raise E;'#10'  K:= 0;'#10'end;'#10#10 +
    'procedure CondFail(K: Integer);'#10'var'#10'  E: EFx;'#10'begin'#10 +
    '  E:= EFx.Make(''cond'');'#10'  if K < 0 then raise E;'#10'end;'#10#10 +
    'function UseCopy(K: Integer): Integer;'#10'var'#10'  A, B: Integer;'#10'begin'#10 +
    '  A:= K;'#10'  B:= 0;'#10'  CopyArray(@B, @A, 1);'#10'  Result:= B;'#10'end;'#10#10 +
    'function UseRes(K: Integer): Integer;'#10'begin'#10'  Result:= Length(LoadResString(nil)) + K;'#10'end;'#10#10 +
    'function UseSetRt(K: Integer): Integer;'#10'begin'#10'  SetRt(K);'#10'  Result:= K;'#10'end;'#10#10 +
    'constructor TBox.Create;'#10'begin'#10'  FCount:= 1;'#10'end;'#10#10 +
    'constructor TBox.CreateCounted;'#10'begin'#10'  FCount:= 1;'#10'  FTotal:= FTotal + 1;'#10'end;'#10#10 +
    'procedure TBox.SetCount(N: Integer);'#10'begin'#10'  FCount:= N;'#10'end;'#10#10 +
    'procedure TBox.SetTotal(N: Integer);'#10'begin'#10'  FTotal:= N;'#10'end;'#10#10 +
    'function TBox.Size: Integer;'#10'begin'#10'  if FCount < 0 then FCount:= 5;'#10'  Result:= FCount;'#10'end;'#10#10 +
    'function NewBox(K: Integer): Integer;'#10'var'#10'  B: TBox;'#10'begin'#10 +
    '  B:= TBox.Create;'#10'  Result:= K;'#10'end;'#10#10 +
    'function NewCounted(K: Integer): Integer;'#10'var'#10'  B: TBox;'#10'begin'#10 +
    '  B:= TBox.CreateCounted;'#10'  Result:= K;'#10'end;'#10#10 +
    'procedure Run(Ok: Boolean; K: Integer);'#10'var'#10'  X: Integer;'#10'begin'#10'  X:= 0;'#10 +
    '  if Ok and (RaiseIf(K) > 0) then X:= 1;'#10 +
    '  if Ok and (RaiseArg(K) > 0) then X:= 2;'#10 +
    '  if Ok and (RaiseSet(K) > 0) then X:= 3;'#10 +
    '  if Ok and (UseFail(K) > 0) then X:= 4;'#10 +
    '  if Ok and (UseCopy(K) > 0) then X:= 5;'#10 +
    '  if Ok and (UseRes(K) > 0) then X:= 6;'#10 +
    '  if Ok and (UseSetRt(K) > 0) then X:= 7;'#10 +
    '  if Ok and (NewBox(K) > 0) then X:= 8;'#10 +
    '  if Ok and (NewCounted(K) > 0) then X:= 9;'#10 +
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

procedure TDLTV250purityraise25RaisePathTest.SetupFixture;
const
  CSesc = 'side-effect-in-short-circuit';
  COutHead = 900; { characters of the tool output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250purityraise25');
  try
    Fx.Put('src\System.pas', CT_SYS);
    Fx.Put('src\PrFx.pas', CT_SRC);
    var Db: string:= Fx.P('pr.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Q: TC4Res:= Fx.Run(['sql', '--db', Db, '--query',
      'SELECT s.name || ''='' || COALESCE(f.effect_summary, '''') || '' '' || COALESCE(f.effect_witness, '''') AS row ' +
      'FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id ' +
      'WHERE s.kind IN (''function'', ''procedure'', ''constructor'', ''method'') ORDER BY s.name']);
    { id, routine, expected 'g' in its summary 1/0 }
    var Sums: TArray<TArray<string>>:= [
      ['sum_raise_operand_not_global', 'RaiseIf', '0'],
      ['sum_raise_argument_not_global', 'RaiseArg', '0'],
      ['sum_raise_direct_write_global', 'RaiseSet', '1'],
      ['sum_always_raises_not_global', 'Fail', '0'],
      ['sum_calls_raiser_not_global', 'UseFail', '0'],
      ['sum_ctor_may_return_global', 'MaybeFail', '1'],
      ['sum_ctor_cond_raise_global', 'CondFail', '1'],
      ['sum_ctor_itself_global', 'Make', '1'],
      ['sum_runtime_helper_not_global', 'UseCopy', '0'],
      ['sum_resource_cache_not_global', 'UseRes', '0'],
      ['sum_system_other_global', 'UseSetRt', '1'],
      ['sum_ctor_var_field_not_global', 'Create', '0'],
      ['sum_new_box_not_global', 'NewBox', '0'],
      ['sum_ctor_class_var_global', 'CreateCounted', '1'],
      ['sum_new_counted_global', 'NewCounted', '1']];
    for var C: TArray<string> in Sums do
    begin
      var S: string:= SummaryOf(Q.Out, C[1]);
      var HasG: Boolean:= (',' + S + ',').Contains(',g,');
      FRec.Add(C[0], (S <> '#') and (HasG = not SameText(C[2], '0')), C[1] + ' effect_summary ''' + S + ''' sql out ' +  // dl:ok string-equality-comparison@ceae -- REVIEWED 2026-12-23 INT25: FALSE POSITIVE: both operands are Boolean, see FP-CANDIDATES
        Copy(Q.Out, 1, COutHead));
    end;
    { INT25: a method's write to a plain `var` section field is its own state ('s'), never effect-free }
    var Own: string:= SummaryOf(Q.Out, 'SetCount');
    FRec.Add('sum_method_var_field_self', SameText(Own, 's'), 'SetCount effect_summary ''' + Own + '''');
    var Shared: string:= SummaryOf(Q.Out, 'SetTotal');
    FRec.Add('sum_method_class_var_global', SameText(Shared, 'g'), 'SetTotal effect_summary ''' + Shared + '''');
    var Memo: string:= SummaryOf(Q.Out, 'Size');
    FRec.Add('sum_method_var_field_memo_free', Memo = '', 'Size effect_summary ''' + Memo + '''');
    var Src: TArray<string>:= Fx.Text('src\PrFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CSesc]);
    var Hits: string:= HitLines(Lint.Out, CSesc);
    { id, needle, expected 1/0, what }
    var Cases: TArray<TArray<string>>:= [
      ['sesc_raise_operand_silent', '(RaiseIf(K) > 0) then', '0', 'RaiseIf (raise EFx.Make)'],
      ['sesc_raise_argument_silent', '(RaiseArg(K) > 0) then', '0', 'RaiseArg (Note in the raise arguments)'],
      ['sesc_raise_direct_write_fires', '(RaiseSet(K) > 0) then', '1', 'RaiseSet (GLast:= K before the raise)'],
      ['sesc_calls_raiser_silent', '(UseFail(K) > 0) then', '0', 'UseFail -> Fail (always raises)'],
      ['sesc_runtime_helper_silent', '(UseCopy(K) > 0) then', '0', 'UseCopy -> System.CopyArray'],
      ['sesc_resource_cache_silent', '(UseRes(K) > 0) then', '0', 'UseRes -> System.LoadResString'],
      ['sesc_system_other_fires', '(UseSetRt(K) > 0) then', '1', 'UseSetRt -> System.SetRt'],
      ['sesc_new_box_silent', '(NewBox(K) > 0) then', '0', 'NewBox -> TBox.Create (private var field)'],
      ['sesc_new_counted_fires', '(NewCounted(K) > 0) then', '1', 'NewCounted -> TBox.CreateCounted (class var)']];
    for var C: TArray<string> in Cases do
    begin
      var Ln: Integer:= LineOf(Src, C[1]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      FRec.Add(C[0], (Ln > 0) and (Hit = not SameText(C[2], '0')), C[3] + (if Hit then ' flagged' else ' not flagged') +  // dl:ok string-equality-comparison@20c8 -- REVIEWED 2026-12-23 INT25: FALSE POSITIVE: both operands are Boolean, see FP-CANDIDATES
        ' (line ' + IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250purityraise25RaisePathTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250purityraise25RaisePathTest.V250purityraise25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250purityraise25Check', ['index', 'sum_raise_operand_not_global', 'sum_raise_argument_not_global',
    'sum_raise_direct_write_global', 'sum_always_raises_not_global', 'sum_calls_raiser_not_global',
    'sum_ctor_may_return_global', 'sum_ctor_cond_raise_global', 'sum_ctor_itself_global',
    'sum_runtime_helper_not_global', 'sum_resource_cache_not_global', 'sum_system_other_global',
    'sum_ctor_var_field_not_global', 'sum_new_box_not_global', 'sum_ctor_class_var_global', 'sum_new_counted_global',
    'sum_method_var_field_self', 'sum_method_class_var_global', 'sum_method_var_field_memo_free',
    'sesc_raise_operand_silent', 'sesc_raise_argument_silent', 'sesc_raise_direct_write_fires',
    'sesc_calls_raiser_silent', 'sesc_runtime_helper_silent', 'sesc_resource_cache_silent', 'sesc_system_other_fires',
    'sesc_new_box_silent', 'sesc_new_counted_fires']);
  TDUnitX.RegisterTestFixture(TDLTV250purityraise25RaisePathTest);

end.
