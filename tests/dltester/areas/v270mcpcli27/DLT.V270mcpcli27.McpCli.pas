unit DLT.V270mcpcli27.McpCli;

/// <summary>2.7 MCPCLI27. A .dfm event binding is a binding, not a call: the plain `query find-callers` row says
/// [event-binding] and the total names how many; `--resolved` lists it under "dfm bindings:" (json mode
/// event-binding) and does not count it; MCP find_callers answers the same and takes calls_only. An explicit
/// --home-dir of mcp-config wins over CLAUDE_CONFIG_DIR. Six read-only verbs are MCP tools.</summary>
/// <remarks>RED on the base: the `ev_`, `mcp_`, `home_` and `tool_` rows. Controls: every `keep_` row. Category
/// v270mcpcli27.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>find-callers bindings, mcp-config home, new MCP tools.</summary>
  [TestFixture]
  [Category('v270mcpcli27')]
  TDLTV270mcpcli27Test = class
  strict private
    FRec: TC4Rec;
    procedure CheckCli(const pFx: TC4Fx);
    procedure CheckMcp(const pFx: TC4Fx);
    procedure CheckHome(const pFx: TC4Fx);
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V270mcpcli27Check(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.JSON,
  System.RegularExpressions,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  OUT_HEAD = 2500; { characters of an output shown in a failure message }
  SERVE_MS = 180000;
  SITES_SRC: array[0..24] of string = (
      'unit uSites;',
      '',
      'interface',
      '',
      'procedure Handler;',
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
      'procedure Sites;',
      'var',
      '  P: TPlainProc;',
      'begin',
      '  P:= Handler;',
      '  Handler;',
      '  P;',
      'end;',
      'end.');
  FORM_SRC: array[0..29] of string = (
      'unit uForm;',
      '',
      'interface',
      '',
      'type',
      '  TForm1 = class(TForm)',
      '    qry1: TDataSet;',
      '    DataSource1: TDataSource;',
      '    Button1: TButton;',
      '    procedure Button1Click(Sender: TObject);',
      '    procedure Button1Enter(Sender: TObject);',
      '    procedure Other;',
      '  end;',
      '',
      'implementation',
      '',
      '{$R *.dfm}',
      '',
      'procedure TForm1.Button1Click(Sender: TObject);',
      'begin',
      'end;',
      '',
      'procedure TForm1.Button1Enter(Sender: TObject);',
      'begin',
      'end;',
      '',
      'procedure TForm1.Other;',
      'begin',
      '  Button1Click(nil);',
      'end; end.');
  DFM_SRC: array[0..10] of string = (
      'object Form1: TForm1',
      '  object qry1: TDataSet',
      '  end',
      '  object DataSource1: TDataSource',
      '    DataSet = qry1',
      '  end',
      '  object Button1: TButton',
      '    OnClick = Button1Click',
      '    OnEnter = Button1Enter',
      '  end',
      'end');
  A_SRC: array[0..15] of string = (
      'unit uA;',
      'interface',
      'uses uB;',
      'type',
      '  TFoo = class procedure Bar; end;',
      '  TSub = class(TFoo) end;',
      '  TFooHelper = class helper for TFoo procedure Help; end;',
      'implementation',
      'procedure TFooHelper.Help;',
      'begin',
      'end;',
      'procedure TFoo.Bar;',
      'begin',
      '  BFun;',
      'end;',
      'end.');
  B_SRC: array[0..8] of string = (
      'unit uB;',
      'interface',
      'procedure BFun;',
      'implementation',
      'uses uA;',
      'procedure BFun;',
      'begin',
      'end;',
      'end.');

function ReplyText(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '';
  var Res: TJSONValue:= pR.ResultOf(pId);
  if Res is not TJSONObject then Exit;
  var C: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content', nil);
  if C = nil then Exit;
  for var I: Integer:= 0 to C.Count - 1 do Result:= Result + C.Items[I].GetValue<string>('text', '') + #10;  // dl:ok concat-in-loop@2e4c -- REVIEWED 2026-12-24 MCPCLI27: a few content items of one reply
end;

function Call(pId: Integer; const pTool, pArgsJson: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"tools/call","params":{"name":"%s","arguments":%s}}', [pId, pTool, pArgsJson]);
end;

procedure TDLTV270mcpcli27Test.CheckCli(const pFx: TC4Fx);
begin
  var Db: string:= pFx.P('a.sqlite');
  var Plain: string:= pFx.Run(['query', 'find-callers', '--name', 'Button1Click', '--db', Db]).Out;
  FRec.Add('ev_plain_mark', TRegEx.IsMatch(Plain, 'uForm\.dfm:8:\d+  Button1Click[^\r\n]*\[event-binding\]')
    and Plain.Contains(', .dfm event bindings, not calls: 1'), Copy(Plain, 1, OUT_HEAD));
  FRec.Add('keep_plain_no_address', not Plain.Contains('[address]') and Plain.Contains('2 caller(s)'), Copy(Plain, 1, OUT_HEAD));
  var Res: string:= pFx.Run(['query', 'find-callers', '--name', 'Button1Click', '--db', Db, '--resolved']).Out;
  FRec.Add('ev_resolved_row', Res.Contains('dfm bindings:') and Res.Contains('uForm.Button1.OnClick = Button1Click')
    and Res.Contains('[event-binding]') and Res.Contains('1 callers'), Copy(Res, 1, OUT_HEAD));
  var Json: string:= pFx.Run(['query', 'find-callers', '--name', 'Button1Click', '--db', Db, '--resolved', '--json']).Out;
  FRec.Add('ev_resolved_json', Json.Contains('"mode": "event-binding"') and Json.Contains('"confidence": "dfm"')
    and Json.Contains('"target_qname": "Form1.Button1Click"'), Copy(Json, 1, OUT_HEAD));
  var Qn: string:= pFx.Run(['query', 'find-callers', '--qname', 'uForm.TForm1.Button1Click', '--db', Db]).Out;
  FRec.Add('ev_qname', Qn.Contains('OnClick = Button1Click'), Copy(Qn, 1, OUT_HEAD));
  var Only: TC4Res:= pFx.Run(['query', 'find-callers', '--name', 'Button1Enter', '--db', Db, '--resolved']);
  FRec.Add('ev_only_binding', (Only.Code = 0) and Only.Out.Contains('OnEnter = Button1Enter') and Only.Out.Contains('0 caller(s)'),
    'exit=' + IntToStr(Only.Code) + ' ' + Copy(Only.Out, 1, OUT_HEAD));
  var Flag: string:= pFx.Run(['query', 'find-callers', '--name', 'Button1Click', '--db', Db, '--resolved', '--calls-only']).Out;
  FRec.Add('keep_calls_only', not Flag.Contains('uForm.dfm'), Copy(Flag, 1, OUT_HEAD));
  var Comp: string:= pFx.Run(['query', 'find-callers', '--name', 'qry1', '--db', Db, '--resolved']).Out;
  FRec.Add('keep_component', Comp.Contains('uForm.DataSource1.DataSet = qry1') and Comp.Contains('[dfm]'), Copy(Comp, 1, OUT_HEAD));
end;

procedure TDLTV270mcpcli27Test.CheckMcp(const pFx: TC4Fx);
begin
  var Db: string:= pFx.P('a.sqlite');
  var AFile: string:= pFx.P('src\uA.pas').Replace('\', '\\');
  var Lines: TArray<string>:= [
    '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}',
    Call(1, 'find_callers', '{"name":"Button1Click"}'),
    Call(2, 'find_callers', '{"name":"Button1Click","calls_only":true}'),
    Call(3, 'find_callers', '{"name":"Handler"}'),
    Call(4, 'find_callers', '{"name":"Handler","calls_only":true}'),
    Call(5, 'find_callers', '{"name":"qry1"}'),
    Call(6, 'find_callers', '{"name":"Button1Enter"}'),
    Call(7, 'uses_audit', '{"in":"' + AFile + '"}'),
    Call(8, 'unit_cycles', '{}'),
    Call(9, 'call_tree', '{"qname":"uB.BFun","direction":"callers"}'),
    Call(10, 'type_ancestors', '{"name":"TSub"}'),
    Call(11, 'helpers_of', '{"name":"TFoo"}'),
    Call(12, 'happens_before', '{"a":"call:uB.BFun","b":"call:uSites.Handler"}'),
    Call(13, 'uses_audit', '{"in":"--apply"}'),
    '{"jsonrpc":"2.0","id":14,"method":"tools/list"}'];
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TS2.Exe, pFx.Work, TT4fDb.Guard(Db), Lines, [], SERVE_MS);
  var T: string:= ReplyText(R, 1);
  FRec.Add('mcp_ev', T.Contains('OnClick = Button1Click') and T.Contains('[event-binding]') and T.Contains('1 caller(s)'), Copy(T, 1, OUT_HEAD));
  T:= ReplyText(R, 2);
  FRec.Add('mcp_ev_calls_only', (T <> '') and not T.Contains('OnClick') and T.Contains('uForm.pas'), Copy(T, 1, OUT_HEAD));
  T:= ReplyText(R, 3);
  FRec.Add('keep_mcp_address', T.Contains('[address]'), Copy(T, 1, OUT_HEAD));
  T:= ReplyText(R, 4);
  FRec.Add('mcp_calls_only', (T <> '') and not T.Contains('[address]') and not T.Contains('[callback]') and T.Contains('1 caller(s)'), Copy(T, 1, OUT_HEAD));
  T:= ReplyText(R, 5);
  FRec.Add('mcp_component', T.Contains('DataSet = qry1'), Copy(T, 1, OUT_HEAD));
  T:= ReplyText(R, 6);
  FRec.Add('mcp_only_binding', T.Contains('OnEnter = Button1Enter') and T.Contains('0 caller(s)'), Copy(T, 1, OUT_HEAD));
  T:= ReplyText(R, 7);
  FRec.Add('tool_uses_audit', T.Contains('"verdict":"move-to-implementation"'), Copy(T, 1, OUT_HEAD));
  T:= ReplyText(R, 8);
  FRec.Add('tool_unit_cycles', T.Contains('"interface_cycle":true'), Copy(T, 1, OUT_HEAD));
  T:= ReplyText(R, 9);
  FRec.Add('tool_call_tree', T.Contains('uA.TFoo.Bar'), Copy(T, 1, OUT_HEAD));
  T:= ReplyText(R, 10);
  FRec.Add('tool_type_ancestors', T.Contains('TFoo'), Copy(T, 1, OUT_HEAD));
  T:= ReplyText(R, 11);
  FRec.Add('tool_helpers_of', T.Contains('TFooHelper'), Copy(T, 1, OUT_HEAD));
  T:= ReplyText(R, 12);
  FRec.Add('tool_happens_before', T.Contains('"happens-before"'), Copy(T, 1, OUT_HEAD));
  var Reply: TJSONValue:= R.Response(13);
  T:= if Reply = nil then '' else Reply.ToJSON;
  FRec.Add('tool_positional_no_switch', T.Contains('must not start with'), Copy(T, 1, OUT_HEAD));
  var Listed: TJSONValue:= R.ResultOf(14);
  T:= if Listed = nil then '' else Listed.ToJSON;
  var All: Boolean:= True;
  for var Name: string in ['uses_audit', 'unit_cycles', 'call_tree', 'type_ancestors', 'helpers_of', 'happens_before'] do
    All:= All and T.Contains('"name":"' + Name + '"');
  FRec.Add('tool_listed', All, Copy(T, 1, OUT_HEAD));
end;

{ Every profile the run can reach is a scratch folder: USERPROFILE and CLAUDE_CONFIG_DIR are redirected for the child and
  both targets of the verb are named. The real files are read (hash) before and after; a live Claude session rewrites its
  own file, so a changed hash counts only when the file then names this fixture. }
procedure TDLTV270mcpcli27Test.CheckHome(const pFx: TC4Fx);
begin
  var RealProfile: string:= GetEnvironmentVariable('USERPROFILE');
  var RealCcd: string:= GetEnvironmentVariable('CLAUDE_CONFIG_DIR');
  var Real: TArray<string>:= [TPath.Combine(RealProfile, '.claude.json'), TPath.Combine(GetEnvironmentVariable('APPDATA'), 'Code\User\mcp.json'),
    TPath.Combine(RealProfile, '.cursor\mcp.json')];
  if RealCcd <> '' then Real:= Real + [TPath.Combine(RealCcd, '.claude.json')];
  var Before: TArray<string>:= nil;
  for var F: string in Real do
    Before:= Before + [if TFile.Exists(F) then THashSHA2.GetHashStringFromFile(F) else ''];
  var Home: string:= pFx.P('home');
  var Ccd: string:= pFx.P('ccd');
  TDirectory.CreateDirectory(TPath.Combine(Home, '.claude'));
  TDirectory.CreateDirectory(Ccd);
  TDirectory.CreateDirectory(pFx.P('appdata'));
  TDirectory.CreateDirectory(pFx.P('bare-home'));
  TDirectory.CreateDirectory(pFx.P('user'));
  var Sentinel: string:= TPath.Combine(Ccd, '.claude.json');
  TFile.WriteAllText(Sentinel, '{"sentinel":1}');
  var Kept: string:= THashSHA2.GetHashStringFromFile(Sentinel);
  SetEnvironmentVariable('USERPROFILE', PChar(pFx.P('user')));
  SetEnvironmentVariable('CLAUDE_CONFIG_DIR', PChar(Ccd));
  try
    var R: TC4Res:= pFx.Run(['mcp-config', '--claude-code', '--home-dir', Home, '--appdata-dir', pFx.P('appdata'), '--engine', TS2.Exe]);
    FRec.Add('home_target', (R.Code = 0) and TFile.Exists(TPath.Combine(Home, '.claude.json')), 'exit=' + IntToStr(R.Code) + ' ' + Copy(R.Out, 1, OUT_HEAD));
    FRec.Add('home_ccd_untouched', THashSHA2.GetHashStringFromFile(Sentinel) = Kept, TFile.ReadAllText(Sentinel));
    R:= pFx.Run(['mcp-config', '--claude-code', '--home-dir', pFx.P('bare-home'), '--appdata-dir', pFx.P('appdata'), '--engine', TS2.Exe]);
    FRec.Add('home_not_installed', R.Code = 2, 'exit=' + IntToStr(R.Code) + ' ' + Copy(R.Out, 1, OUT_HEAD));
  finally
    SetEnvironmentVariable('USERPROFILE', PChar(RealProfile));
    SetEnvironmentVariable('CLAUDE_CONFIG_DIR', if RealCcd = '' then nil else PChar(RealCcd));
  end;
  var Touched: string:= '';
  for var I: Integer:= 0 to High(Real) do
    if TFile.Exists(Real[I]) and (THashSHA2.GetHashStringFromFile(Real[I]) <> Before[I])
      and TFile.ReadAllText(Real[I]).Contains(ExtractFileName(pFx.Work)) then Touched:= Touched + Real[I] + ' ';  // dl:ok concat-in-loop@a9d1 -- REVIEWED 2026-12-24 MCPCLI27: at most four file names
  FRec.Add('keep_real_profiles', Touched = '', Touched);
end;

procedure TDLTV270mcpcli27Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v270mcpcli27');
  try
    Fx.Put('src\uSites.pas', string.Join(#10, SITES_SRC) + #10);
    Fx.Put('src\uForm.pas', string.Join(#10, FORM_SRC) + #10);
    Fx.Put('src\uForm.dfm', string.Join(#10, DFM_SRC) + #10);
    Fx.Put('src\uA.pas', string.Join(#10, A_SRC) + #10);
    Fx.Put('src\uB.pas', string.Join(#10, B_SRC) + #10);
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Fx.P('a.sqlite'), '--library-db', 'none']);
    FRec.Add('keep_index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    CheckCli(Fx);
    CheckMcp(Fx);
    CheckHome(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV270mcpcli27Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV270mcpcli27Test.V270mcpcli27Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V270mcpcli27Check', ['keep_index', 'ev_plain_mark', 'keep_plain_no_address', 'ev_resolved_row', 'ev_resolved_json',
    'ev_qname', 'ev_only_binding', 'keep_calls_only', 'keep_component', 'mcp_ev', 'mcp_ev_calls_only', 'keep_mcp_address',
    'mcp_calls_only', 'mcp_component', 'mcp_only_binding', 'tool_uses_audit', 'tool_unit_cycles', 'tool_call_tree',
    'tool_type_ancestors', 'tool_helpers_of', 'tool_happens_before', 'tool_positional_no_switch', 'tool_listed', 'home_target',
    'home_ccd_untouched', 'home_not_installed', 'keep_real_profiles']);
  TDUnitX.RegisterTestFixture(TDLTV270mcpcli27Test);

end.
