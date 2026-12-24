unit DLT.V260addredge26.AddressSites;

/// <summary>2.6 ADDREDGE26. (a) `query find-callers`, its --json form and the MCP tool find_callers show a site that takes
/// a routine's address (`P:= Handler`, `@Handler`) as `[address]` / `"edge": "address"`; the default form used to list it
/// like a call. (b) A bare function passed to an overload set with a procedural overload is a CALL when another overload
/// takes exactly its result (the type itself or a class it descends from); it used to be an address whenever one
/// overload was procedural. An overload that needs a conversion, or another number of arguments, does not win. INTRES26: "exactly
/// its result" is the same TYPE, not the same text: TInner in its class is TOwner.TInner outside, and not TOther.TInner.</summary>
/// <remarks>dcc64 13.2 proof for (b): OvlFx.dpr compiles, and running it prints the seven functions expected to be
/// 'call' here and none of the others. RED on the base: the six ovl_call_ rows except ovl_call_only_values, and every
/// show_ row that looks for the marker. NestFx.dpr is proved the same way: its functions print their names when called, and
/// all but NestForeign do; the nested rows method, static and param_in_class are RED before INTRES26. Controls: the ovl_addr_ rows, ovl_call_only_values, the real call Handler and a
/// routine that is only called. Category v260addredge26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Address sites: how they are shown, and which argument sites are one.</summary>
  [TestFixture]
  [Category('v260addredge26')]
  TDLTV260addredge26AddressSitesTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckOverloads(const pFx: TC4Fx);
    procedure CheckCli(const pFx: TC4Fx);
    procedure CheckMcp(const pFx: TC4Fx);
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260addredge26Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs7.Common;

const
  OUT_HEAD = 2500; { characters of an engine output shown in a failure message }
  MCP_ROWS = 2;    { request ids of the two find_callers calls }
  MCP_CONTEXT = 3;
  OVL_SRC: array[0..69] of string = (
      'program OvlFx;',
      '{$APPTYPE CONSOLE}',
      'type',
      '  TIntFunc = function: Integer;',
      '  TIntFunc1 = function(pX: Integer): Integer;',
      '  TStrFunc = function: string;',
      '  TPlainProc = procedure;',
      '  TIntRef = reference to function: Integer;',
      '  TBase = class',
      '  end;',
      '  TKid = class(TBase)',
      '  end;',
      '  TBaseFunc = function: TBase;',
      'function ExactInt: Integer; begin Writeln(''ExactInt''); Result:= 1; end;',
      'function ExactStr: string; begin Writeln(''ExactStr''); Result:= ''x''; end;',
      'function ExactKid: TKid; begin Writeln(''ExactKid''); Result:= nil; end;',
      'function BesidePlain: Integer; begin Writeln(''BesidePlain''); Result:= 1; end;',
      'function BesideRef: Integer; begin Writeln(''BesideRef''); Result:= 1; end;',
      'function WithDefault: Integer; begin Writeln(''WithDefault''); Result:= 1; end;',
      'function OnlyValues: Integer; begin Writeln(''OnlyValues''); Result:= 1; end;',
      'function OtherType: Integer; begin Writeln(''OtherType''); Result:= 1; end;',
      'function Widened: Integer; begin Writeln(''Widened''); Result:= 1; end;',
      'function ToVariant: Integer; begin Writeln(''ToVariant''); Result:= 1; end;',
      'function TwoParams: Integer; begin Writeln(''TwoParams''); Result:= 1; end;',
      'function NotLast: Integer; begin Writeln(''NotLast''); Result:= 1; end;',
      'function OnlyProc: Integer; begin Writeln(''OnlyProc''); Result:= 1; end;',
      'function NeedsArg(pX: Integer): Integer; begin Writeln(''NeedsArg''); Result:= pX; end;',
      'procedure PInt(pV: Integer); overload; begin end;',
      'procedure PInt(pF: TIntFunc); overload; begin end;',
      'procedure PStr(const pV: string); overload; begin end;',
      'procedure PStr(pF: TStrFunc); overload; begin end;',
      'procedure PObj(pV: TBase); overload; begin end;',
      'procedure PObj(pF: TBaseFunc); overload; begin end;',
      'procedure PPlain(pV: Integer); overload; begin end;',
      'procedure PPlain(pF: TPlainProc); overload; begin end;',
      'procedure PRef(pV: Integer); overload; begin end;',
      'procedure PRef(pF: TIntRef); overload; begin end;',
      'procedure PDef(pV: Integer; pW: Integer = 0); overload; begin end;',
      'procedure PDef(pF: TIntFunc); overload; begin end;',
      'procedure PVals(pV: Integer); overload; begin end;',
      'procedure PVals(const pV: string); overload; begin end;',
      'procedure POther(const pV: string); overload; begin end;',
      'procedure POther(pF: TIntFunc); overload; begin end;',
      'procedure PWide(pV: Int64); overload; begin end;',
      'procedure PWide(pF: TIntFunc); overload; begin end;',
      'procedure PVar(pV: Variant); overload; begin end;',
      'procedure PVar(pF: TIntFunc); overload; begin end;',
      'procedure PTwo(pV, pW: Integer); overload; begin end;',
      'procedure PTwo(pF: TIntFunc); overload; begin end;',
      'procedure PFirst(pV: Integer); overload; begin end;',
      'procedure PFirst(pF: TIntFunc; pN: Integer); overload; begin end;',
      'procedure POnly(pF: TIntFunc); begin end;',
      'procedure PNeeds(pV: Integer); overload; begin end;',
      'procedure PNeeds(pF: TIntFunc1); overload; begin end;',
      'begin',
      '  PInt(ExactInt);',
      '  PStr(ExactStr);',
      '  PObj(ExactKid);',
      '  PPlain(BesidePlain);',
      '  PRef(BesideRef);',
      '  PDef(WithDefault);',
      '  PVals(OnlyValues);',
      '  POther(OtherType);',
      '  PWide(Widened);',
      '  PVar(ToVariant);',
      '  PTwo(TwoParams);',
      '  PFirst(NotLast, 1);',
      '  POnly(OnlyProc);',
      '  PNeeds(NeedsArg);',
      'end.');
  { INTRES26: the result type is nested in a class, and TOther nests one of the same name }
  NEST_SRC: array[0..47] of string = (
      'program NestFx;',
      '{$APPTYPE CONSOLE}',
      'type',
      '  TOther = class',
      '  public type',
      '    TInner = class',
      '    end;',
      '  end;',
      '  TOwner = class',
      '  public type',
      '    TInner = class',
      '    end;',
      '    TMethFunc = function: TInner of object;',
      '    TPlainFunc = function: TInner;',
      '    function NestMethod: TInner;',
      '    function NestForeign: TInner;',
      '    class function NestStatic: TInner; static;',
      '    class function NestSameText: TInner; static;',
      '    procedure Run;',
      '    procedure PIn(pV: TInner); overload;',
      '    procedure PIn(pF: TPlainFunc); overload;',
      '  end;',
      'function NestFree: TOwner.TInner; begin Writeln(''NestFree''); Result:= nil; end;',
      'function NestFreeSame: TOwner.TInner; begin Writeln(''NestFreeSame''); Result:= nil; end;',
      'procedure PMeth(pV: TOwner.TInner); overload; begin end;',
      'procedure PMeth(pF: TOwner.TMethFunc); overload; begin end;',
      'procedure PStat(pV: TOwner.TInner); overload; begin end;',
      'procedure PStat(pF: TOwner.TPlainFunc); overload; begin end;',
      'procedure PForeign(pV: TOther.TInner); overload; begin end;',
      'procedure PForeign(pF: TOwner.TMethFunc); overload; begin end;',
      'function TOwner.NestMethod: TInner; begin Writeln(''NestMethod''); Result:= nil; end;',
      'function TOwner.NestForeign: TInner; begin Writeln(''NestForeign''); Result:= nil; end;',
      'class function TOwner.NestStatic: TInner; begin Writeln(''NestStatic''); Result:= nil; end;',
      'class function TOwner.NestSameText: TInner; begin Writeln(''NestSameText''); Result:= nil; end;',
      'procedure TOwner.PIn(pV: TInner); begin end;',
      'procedure TOwner.PIn(pF: TPlainFunc); begin end;',
      'procedure TOwner.Run;',
      'begin',
      '  PMeth(NestMethod);',
      '  PStat(NestStatic);',
      '  PStat(NestFreeSame);',
      '  PIn(NestFree);',
      '  PIn(NestSameText);',
      '  PForeign(NestForeign);',
      'end;',
      'begin',
      '  TOwner.Create.Run;',
      'end.');
  SITES_SRC: array[0..34] of string = (
      'unit uSites;',
      '',
      'interface',
      '',
      'procedure Handler;',
      'procedure Lonely;',
      'procedure Sites;',
      '',
      'implementation',
      '',
      'type',
      '  TPlainProc = procedure;',
      '',
      'procedure Handler;',
      'begin',
      'end;',
      '',
      'procedure Lonely;',
      'begin',
      'end;',
      '',
      'procedure Sites;',
      'var',
      '  P: TPlainProc;',
      '  Q: TPlainProc;',
      'begin',
      '  P:= Handler;',
      '  Q:= @Handler;',
      '  Handler;',
      '  P;',
      '  Q;',
      '  Lonely;',
      'end;',
      '',
      'end.');

procedure TDLTV260addredge26AddressSitesTest.CheckOverloads(const pFx: TC4Fx);
begin
  var R: TC4Res:= pFx.Run(['sql', '--db', pFx.P('a.sqlite'), '--query',
    'SELECT ''<'' || r.name_text || ''='' || COALESCE(e.edge_kind, ''call'') || ''>'' AS row FROM call_edges e JOIN refs r ON r.id = e.ref_id']);
  { id, function, expected edge }
  var Rows: TArray<TArray<string>>:= [
    ['ovl_call_exact_int', 'ExactInt', 'call'],
    ['ovl_call_exact_string', 'ExactStr', 'call'],
    ['ovl_call_descendant_class', 'ExactKid', 'call'],
    ['ovl_call_beside_plain_proc', 'BesidePlain', 'call'],
    ['ovl_call_beside_reference_to', 'BesideRef', 'call'],
    ['ovl_call_default_param', 'WithDefault', 'call'],
    ['ovl_call_only_values', 'OnlyValues', 'call'],
    ['ovl_addr_other_type', 'OtherType', 'address'],
    ['ovl_addr_int64', 'Widened', 'address'],
    ['ovl_addr_variant', 'ToVariant', 'address'],
    ['ovl_addr_value_needs_two_args', 'TwoParams', 'address'],
    ['ovl_addr_value_takes_one_arg', 'NotLast', 'address'],
    ['ovl_addr_only_procedural', 'OnlyProc', 'address'],
    ['ovl_addr_needs_argument', 'NeedsArg', 'address'],
    ['ovl_call_nested_method', 'NestMethod', 'call'],
    ['ovl_call_nested_static', 'NestStatic', 'call'],
    ['ovl_call_nested_param_in_class', 'NestFree', 'call'],
    ['ovl_call_nested_same_text', 'NestSameText', 'call'],
    ['ovl_call_nested_same_text_free', 'NestFreeSame', 'call'],
    ['ovl_addr_nested_other_class', 'NestForeign', 'address']];
  for var C: TArray<string> in Rows do
    FRec.Add(C[0], R.Out.Contains('<' + C[1] + '=' + C[2] + '>'), C[1] + ' expected ' + C[2] + ' in ' + Copy(R.Out, 1, OUT_HEAD));
end;

procedure TDLTV260addredge26AddressSitesTest.CheckCli(const pFx: TC4Fx);
begin
  var Db: string:= pFx.P('a.sqlite');
  var Plain: string:= pFx.Run(['query', 'find-callers', '--name', 'Handler', '--db', Db]).Out;
  var Shown: string:= Copy(Plain, 1, OUT_HEAD);
  FRec.Add('show_text_assign', TRegEx.IsMatch(Plain, 'uSites\.pas:27:\d+  Handler  \[address\]'), Shown);
  FRec.Add('show_text_at', TRegEx.IsMatch(Plain, 'uSites\.pas:28:\d+  Handler  \[address\]'), Shown);
  FRec.Add('show_text_call_unmarked', TRegEx.IsMatch(Plain, 'uSites\.pas:29:\d+  Handler\s'), Shown);
  FRec.Add('show_text_total', Plain.Contains('3 caller(s)') and Plain.Contains(', address sites, not calls: 2'), Shown);
  var Json: string:= pFx.Run(['query', 'find-callers', '--name', 'Handler', '--db', Db, '--json']).Out;
  FRec.Add('show_json_edge', TRegEx.Matches(Json, '"edge": "address"').Count = 2, Copy(Json, 1, OUT_HEAD));
  FRec.Add('show_json_rows', TRegEx.Matches(Json, '"start_line":').Count = 3, Copy(Json, 1, OUT_HEAD));
  var Resolved: string:= pFx.Run(['query', 'find-callers', '--name', 'Handler', '--db', Db, '--resolved']).Out;
  FRec.Add('show_resolved_text', TRegEx.Matches(Resolved, '\[callback\]  \[address\]').Count = 2, Copy(Resolved, 1, OUT_HEAD));
  var Lonely: string:= pFx.Run(['query', 'find-callers', '--name', 'Lonely', '--db', Db]).Out;
  FRec.Add('show_called_only_unmarked', Lonely.Contains('1 caller(s)') and not Lonely.Contains('address'), Copy(Lonely, 1, OUT_HEAD));
end;

procedure TDLTV260addredge26AddressSitesTest.CheckMcp(const pFx: TC4Fx);
begin
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, pFx.Work, pFx.P('a.sqlite'), [TT4s7.InitLine,
    '{"jsonrpc":"2.0","method":"notifications/initialized"}',
    TT4s7.CallLine(MCP_ROWS, 'find_callers', '{"name":"Handler"}'),
    TT4s7.CallLine(MCP_CONTEXT, 'find_callers', '{"name":"Handler","context":1}')], []);
  try
    var Rows: string:= TT4s7.ToolText(R, MCP_ROWS);
    FRec.Add('show_mcp_rows', TRegEx.Matches(Rows, '\[callback\]  \[address\]').Count = 2, Copy(Rows, 1, OUT_HEAD));
    var Context: string:= TT4s7.ToolText(R, MCP_CONTEXT);
    FRec.Add('show_mcp_context', TRegEx.Matches(Context, '"edge":"address"').Count = 2, Copy(Context, 1, OUT_HEAD));
  finally
    R.Free;
  end;
end;

procedure TDLTV260addredge26AddressSitesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260addredge26');
  try
    Fx.Put('src\OvlFx.dpr', string.Join(#10, OVL_SRC) + #10);
    Fx.Put('src\NestFx.dpr', string.Join(#10, NEST_SRC) + #10);
    Fx.Put('src\uSites.pas', string.Join(#10, SITES_SRC) + #10);
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Fx.P('a.sqlite'), '--library-db', 'none']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    CheckOverloads(Fx);
    CheckCli(Fx);
    CheckMcp(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260addredge26AddressSitesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260addredge26AddressSitesTest.V260addredge26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260addredge26Check', ['index', 'ovl_call_exact_int', 'ovl_call_exact_string', 'ovl_call_descendant_class',
    'ovl_call_beside_plain_proc', 'ovl_call_beside_reference_to', 'ovl_call_default_param', 'ovl_call_only_values', 'ovl_addr_other_type',
    'ovl_addr_int64', 'ovl_addr_variant', 'ovl_addr_value_needs_two_args', 'ovl_addr_value_takes_one_arg', 'ovl_addr_only_procedural',
    'ovl_addr_needs_argument', 'ovl_call_nested_method', 'ovl_call_nested_static', 'ovl_call_nested_param_in_class',
    'ovl_call_nested_same_text', 'ovl_call_nested_same_text_free', 'ovl_addr_nested_other_class', 'show_text_assign', 'show_text_at', 'show_text_call_unmarked', 'show_text_total', 'show_json_edge',
    'show_json_rows', 'show_resolved_text', 'show_called_only_unmarked', 'show_mcp_rows', 'show_mcp_context']);
  TDUnitX.RegisterTestFixture(TDLTV260addredge26AddressSitesTest);

end.
