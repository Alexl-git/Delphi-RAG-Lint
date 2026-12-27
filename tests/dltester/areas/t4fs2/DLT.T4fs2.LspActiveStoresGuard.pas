unit DLT.T4fs2.LspActiveStoresGuard;

/// <summary>Twin of run_lsp_active_stores_guard.ps1 (LSP-1 STORES, owner ruling D1): every LSP answer comes from the ACTIVE context's DB set
/// (its project DB + its platform's library DB), including draglint.showCallers and the --full-rules lint child. One shared unit is indexed
/// into BOTH project DBs (A and B); S.dlcontext.json makes project B the active context of uShared.pas. Session `lsp --full-rules --db A
/// --db B --db lib`: showCallers on Shared answers from B only (uCallB present, uCallA absent) and the didSave lint reports
/// used-unit-not-resolvable for uOnlyA (it exists only in A), with positive controls that callers run at all and that the full-rules child
/// published (empty-procedure-body).</summary>
/// <remarks>One test per Check line of the runner (5). The "library" is the fixture db library-Win64.sqlite in a TC4Fx folder (as the runner),
/// never the platform library; DRAGLINT_CONTEXT_DEFAULTS points at a missing file during the session, restored afterwards. The lsp session is
/// scripted stdin-from-file (DLT.T4f.Common TT4fRpc.Script). Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_active_stores_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2LspActiveStoresGuardTest = class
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
    procedure T1LspActiveStoresGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Winapi.Windows,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  ENV_DEFAULTS = 'DRAGLINT_CONTEXT_DEFAULTS';
  ID_CALL_A = 10;
  ID_CALL_B = 11;
  ID_SHUTDOWN = 99;
  DECL_LINE_INTF = 3;
  DECL_LINE_IMPL = 5;
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';
  ONLY_A = 'unit uOnlyA;'#13#10'interface'#13#10'procedure OnlyA;'#13#10'implementation'#13#10'procedure OnlyA;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  SHARED = 'unit uShared;'#13#10'interface'#13#10'uses uOnlyA;'#13#10'procedure Shared;'#13#10'implementation'#13#10'procedure Shared;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  CALL_A = 'unit uCallA;'#13#10'interface'#13#10'procedure CallA;'#13#10'implementation'#13#10'uses uShared;'#13#10'procedure CallA;'#13#10'begin'#13#10'  Shared;'#13#10'end;'#13#10'end.'#13#10;
  CALL_B = 'unit uCallB;'#13#10'interface'#13#10'procedure CallB;'#13#10'implementation'#13#10'uses uShared;'#13#10'procedure CallB;'#13#10'begin'#13#10'  Shared;'#13#10'end;'#13#10'end.'#13#10;
  LIB_UNIT = 'unit uLib;'#13#10'interface'#13#10'procedure LibOnly;'#13#10'implementation'#13#10'procedure LibOnly;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  S_DPR = 'program S;'#13#10'uses uShared;'#13#10'begin'#13#10'end.'#13#10;

function Idx(pFx: TC4Fx; const pDir, pDb: string): Integer;
begin
  Result:= TS2.Index(pFx, pFx.P(pDir), TT4fDb.Guard(pDb));
end;

procedure TDLT4fs2LspActiveStoresGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2act');
  SetEnvironmentVariable(ENV_DEFAULTS, PChar(Fx.P('no-defaults.json')));
  try
    Fx.Put('A\uOnlyA.pas', ONLY_A);
    Fx.Put('S\uShared.pas', SHARED);
    Fx.Put('A\uCallA.pas', CALL_A);
    Fx.Put('B\uCallB.pas', CALL_B);
    Fx.Put('lib\uLib.pas', LIB_UNIT);
    Fx.Put('S\S.dpr', S_DPR);
    var DbA: string:= Fx.P('A.sqlite');
    var DbB: string:= Fx.P('B.sqlite');
    var DbL: string:= Fx.P('library-Win64.sqlite');
    Idx(Fx, 'S', DbA);
    Idx(Fx, 'A', DbA);
    Idx(Fx, 'S', DbB);
    Idx(Fx, 'B', DbB);
    Idx(Fx, 'lib', DbL);
    FRec.Add('SETUP: three fixture indexes built', FileExists(DbA) and FileExists(DbB) and FileExists(DbL));
    Fx.Put('S\drag-lint-lint.json', '{ "enabled": ["empty-procedure-body"] }');
    Fx.Put('S\S.dlcontext.json', '{"schema":1,"project":' + TT4fRpc.JStr(Fx.P('S\S.dpr')) + ',"platform":"Win64","config":"Debug","projectDb":' +
      TT4fRpc.JStr(DbB) + ',"source":{"file":' + TT4fRpc.JStr(Fx.P('S\S.dpr')) + ',"sha1":""}}');
    var FileS: string:= Fx.P('S\uShared.pas');
    var Uri: string:= TT4fRpc.FileUri(FileS);
    var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' +
        TT4fRpc.JStr(Fx.Text('S\uShared.pas')) + '}}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(ID_CALL_A, 'workspace/executeCommand', '{"command":"draglint.showCallers","arguments":[' + TT4fRpc.JStr(Uri) + ',' +
        IntToStr(DECL_LINE_INTF) + ']}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(ID_CALL_B, 'workspace/executeCommand', '{"command":"draglint.showCallers","arguments":[' + TT4fRpc.JStr(Uri) + ',' +
        IntToStr(DECL_LINE_IMPL) + ']}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(ID_SHUTDOWN, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
    var R: TT4fRpcResult:= TT4fRpc.Script(TS2.Exe, ['lsp', '--full-rules', '--db', TT4fDb.Guard(DbA), '--db', TT4fDb.Guard(DbB), '--db', TT4fDb.Guard(DbL)],
      Stdin, Fx.Work, True);
    try
      // ---- CALL
      var Uris: string:= '';
      for var Id: Integer in [ID_CALL_A, ID_CALL_B] do
      begin
        var V: TJSONValue:= R.ResultOf(Id);
        if V is TJSONArray then
          for var E: TJSONValue in TJSONArray(V) do
            Uris:= Uris + (if Uris = '' then '' else ', ') + E.GetValue<string>('uri', '');
      end;
      FRec.Add('PC: uCallB (active project B) is a caller', TS2.Rx(Uris, 'uCallB'), Uris);
      FRec.Add('CALL: uCallA (project A) is NOT a caller', not TS2.Rx(Uris, 'uCallA'), Uris);
      // ---- LINT: the codes of the LAST publishDiagnostics
      var Codes: string:= '';
      var Pubs: TArray<TJSONObject>:= R.Notifications('textDocument/publishDiagnostics');
      if Length(Pubs) > 0 then
      begin
        var Diags: TJSONValue:= Pubs[High(Pubs)].FindValue('params.diagnostics');
        if Diags is TJSONArray then
          for var D: TJSONValue in TJSONArray(Diags) do
            Codes:= Codes + (if Codes = '' then '' else ', ') + D.GetValue<string>('code', '');
      end;
      FRec.Add('PC: the full-rules child ran (empty-procedure-body published)', (', ' + Codes + ', ').Contains(', empty-procedure-body, '), Codes);
      FRec.Add('LINT: uOnlyA (only in project A) is unresolvable under project B', (', ' + Codes + ', ').Contains(', used-unit-not-resolvable, '), Codes);
    finally
      R.Free;
    end;
  finally
    SetEnvironmentVariable(ENV_DEFAULTS, nil);
    Fx.Free;
  end;
end;

procedure TDLT4fs2LspActiveStoresGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2LspActiveStoresGuardTest.T1LspActiveStoresGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspActiveStoresGuardCheck', [
    'SETUP: three fixture indexes built', 'PC: uCallB (active project B) is a caller', 'CALL: uCallA (project A) is NOT a caller',
    'PC: the full-rules child ran (empty-procedure-body published)', 'LINT: uOnlyA (only in project A) is unresolvable under project B']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2LspActiveStoresGuardTest);

end.
