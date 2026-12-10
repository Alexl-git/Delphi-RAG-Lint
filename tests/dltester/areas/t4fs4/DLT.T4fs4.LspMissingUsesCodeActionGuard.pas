unit DLT.T4fs4.LspMissingUsesCodeActionGuard;

/// <summary>Twin of run_lsp_missing_uses_code_action_guard.ps1: textDocument/codeAction quick-fix for rule `unit-missing-from-uses`. The LSP
/// publishes the finding with data.fixes and the codeAction handler turns each into a quickfix whose WorkspaceEdit inserts the unit into the
/// RIGHT uses section (implementation clause created, or the interface clause extended); a unit that already uses uCsLog yields NO action
/// (positive control); S1 the on-save kind source.addMissingImports re-emits the single unambiguous fix with the same edit; S2 two units
/// declaring CsSite never give a silent source.* edit.</summary>
/// <remarks>16 tests, 1:1 with the runner's Check lines. Scripted `lsp --db` sessions (stdin from a file); a missing codeAction reply is
/// retried up to 3 times 2 s apart, as the runner (a reply with wrong content is never retried). Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_missing_uses_code_action_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspMissingUsesCodeActionGuardTest = class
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
    procedure T1LspMissingUsesCodeActionGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_IMPL1 = 'implementation-only use: exactly one quickfix';
  ID_TITLE = 'action title names the unit';
  ID_IMPL2 = 'edit creates the IMPLEMENTATION uses clause';
  ID_ASCII = 'edit is 7-bit ASCII + CRLF';
  ID_INTF1 = 'interface type use: exactly one quickfix';
  ID_INTF2 = 'edit extends the INTERFACE uses clause';
  ID_INTF3 = 'interface edit lands before the implementation keyword';
  ID_NONE = 'POSITIVE CONTROL: unit already used -> no action';
  ID_KINDS = 'initialize advertises quickfix + both on-save kinds';
  ID_S1A = 'S1 single resolution -> exactly one source.addMissingImports';
  ID_S1B = 'S1 source edit equals the quickfix edit';
  ID_S1C = 'S1 source action carries its diagnostic';
  ID_S1PC = 'S1 POSITIVE CONTROL: unit already used -> no source action';
  ID_P0A = 'P0 POSITIVE CONTROL: the ambiguous finding is published (names uCsLog2)';
  ID_P0B = 'P0 POSITIVE CONTROL: the codeAction request was answered';
  ID_S2 = 'S2 ambiguous resolution -> ZERO source.* actions';
  ID_ACTION = 2;
  ID_SHUT = 99;
  RETRY_PAUSE_MS = 2000;
  MAX_ATTEMPTS = 3;
  CRLF = #13#10;

type
  /// <summary>One codeAction session result; owns its JSON.</summary>
  TAct = class
  public
    Own: TObjectList<TJSONValue>;
    Got: Boolean;
    Quick: TArray<TJSONObject>;
    All: TArray<TJSONObject>;
    Diags: TArray<TJSONObject>;
    Kinds: string;
    constructor Create;
    destructor Destroy; override;
    function SourceCount: Integer;
  end;

constructor TAct.Create;
begin
  inherited Create;
  Own:= TObjectList<TJSONValue>.Create(True);
end;

destructor TAct.Destroy;
begin
  Own.Free;
  inherited Destroy;
end;

function TAct.SourceCount: Integer;
begin
  Result:= 0;
  for var A: TJSONObject in All do
    if A.GetValue<string>('kind', '').StartsWith('source') then
      Inc(Result);
end;

/// <summary>The runners' Get-ActionsOnce: didOpen then codeAction (id 2) over lines 0..50.</summary>
function ActionsOnce(pFx: TC4Fx; const pDir, pUnit, pDb: string): TAct;
begin
  Result:= TAct.Create;
  var F: string:= pDir + '\' + pUnit;
  var Uri: string:= TS4.Uri(F);
  var Text: string:= pFx.Text(F.Substring(pFx.Work.Length + 1));
  var Stdin: string:= TS4.Hdr + TS4.Open(Uri, Text) + TT4fRpc.Frame(TT4fRpc.Msg(ID_ACTION, 'textDocument/codeAction',
    '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '},"range":{"start":{"line":0,"character":0},"end":{"line":50,"character":0}},"context":{"diagnostics":[]}}')) +
    TS4.Tail(ID_SHUT);
  var R: TT4fRpcResult:= TS4.Lsp(pFx, ['--db', TT4fDb.Guard(pDb)], Stdin);
  try
    var Init: TJSONValue:= R.ResultOf(1);
    if Init is TJSONObject then
    begin
      var K: TJSONArray:= TJSONObject(Init).GetValue<TJSONArray>('capabilities.codeActionProvider.codeActionKinds', nil);
      if K <> nil then
        for var V: TJSONValue in K do
          Result.Kinds:= Result.Kinds + (if Result.Kinds = '' then '' else ',') + V.Value;
    end;
    for var N: TJSONObject in R.Notifications('textDocument/publishDiagnostics') do
    begin
      var D: TJSONArray:= N.GetValue<TJSONArray>('params.diagnostics', nil);
      if D <> nil then
        for var V: TJSONValue in D do
        begin
          var C: TJSONObject:= TJSONObject(V.Clone);
          Result.Own.Add(C);
          Result.Diags:= Result.Diags + [C];
        end;
    end;
    Result.Got:= R.Response(ID_ACTION) <> nil;
    var Res: TJSONValue:= R.ResultOf(ID_ACTION);
    if Res is TJSONArray then
      for var V: TJSONValue in TJSONArray(Res) do
        if V is TJSONObject then
        begin
          var C: TJSONObject:= TJSONObject(V.Clone);
          Result.Own.Add(C);
          Result.All:= Result.All + [C];
          if (C.GetValue<string>('kind', '') = 'quickfix') and (C.GetValue('edit') is TJSONObject) then
            Result.Quick:= Result.Quick + [C];
        end;
  finally
    R.Free;
  end;
end;

/// <summary>Get-Actions: a MISSING reply is retried (max 3 attempts, 2 s apart); a reply with wrong content never is.</summary>
function GetActions(pFx: TC4Fx; const pDir, pUnit, pDb: string): TAct;
begin
  Result:= nil;
  for var Attempt: Integer:= 1 to MAX_ATTEMPTS do
  begin
    Result.Free;
    Result:= ActionsOnce(pFx, pDir, pUnit, pDb);
    if Result.Got then
      Exit;
    if Attempt < MAX_ATTEMPTS then
      Sleep(RETRY_PAUSE_MS);
  end;
end;

/// <summary>The runners' Apply-Edit: applies the first TextEdit of an action to pText (LSP line/character, 0-based).</summary>
function ApplyEdit(const pText: string; pAction: TJSONObject): string;
begin
  var Changes: TJSONObject:= pAction.GetValue<TJSONObject>('edit.changes');
  var Te: TJSONObject:= TJSONObject((Changes.Pairs[0].JsonValue as TJSONArray).Items[0]);
  var Off: Integer:= 0;
  var Line: Integer:= Te.GetValue<Integer>('range.start.line');
  var Pos: Integer:= 0;
  for var I: Integer:= 1 to Line do
  begin
    Pos:= pText.IndexOf(#10, Pos) + 1;
    Off:= Pos;
  end;
  Off:= Off + Te.GetValue<Integer>('range.start.character');
  Result:= pText.Substring(0, Off) + Te.GetValue<string>('newText') + pText.Substring(Off);
end;

/// <summary>True when pText has a character above 127 or a lone LF (the runner's `[^\x00-\x7F]` / `[^\r]\n` tests).</summary>
function NotAsciiCrlf(const pText: string): Boolean;
begin
  Result:= False;
  for var I: Integer:= 1 to pText.Length do
    if (Ord(pText[I]) > 127) or ((pText[I] = #10) and ((I = 1) or (pText[I - 1] <> #13))) then  // dl:ok large-magic-number@7acf, magic-literal@7acf -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      Exit(True);
end;

procedure TDLT4fs4LspMissingUsesCodeActionGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4mu');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('src\uCsLog.pas', '''
      unit uCsLog;
      interface
      type
        TCsLogger = class
        public
          procedure Send(const S: string);
        end;
      var
        CsSite: TCsLogger;
      implementation
      procedure TCsLogger.Send(const S: string);
      begin
      end;
      end.
      ''');
    Fx.Put('src\System.pas', 'unit System;'#10'interface'#10'implementation'#10'end.'#10);
    Fx.Put('src\uHelper.pas', 'unit uHelper;'#10'interface'#10'implementation'#10'end.'#10);
    Fx.Put('src\uImplUse.pas', '''
      unit uImplUse;
      interface
      procedure DoIt;
      implementation
      procedure DoIt;
      begin
        CsSite.Send('x');
      end;
      end.
      ''');
    Fx.Put('src\uIntfUse.pas', '''
      unit uIntfUse;
      interface
      uses
        uHelper;
      type
        TFoo = class
          F: TCsLogger;
        end;
      implementation
      end.
      ''');
    Fx.Put('src\uAlready.pas', '''
      unit uAlready;
      interface
      implementation
      uses uCsLog;
      procedure P;
      begin
        CsSite.Send('x');
      end;
      end.
      ''');
    var Db: string:= Fx.P('app.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    var Dir: string:= Fx.P('src');
    var Impl: TAct:= GetActions(Fx, Dir, 'uImplUse.pas', Db);
    try
      FRec.Add(ID_IMPL1, Impl.Got and (Length(Impl.Quick) = 1), 'n=' + IntToStr(Length(Impl.Quick)));
      if Length(Impl.Quick) >= 1 then
      begin
        FRec.Add(ID_TITLE, TS2.Rx(Impl.Quick[0].GetValue<string>('title', ''), 'uCsLog'), Impl.Quick[0].GetValue<string>('title', ''));
        var Txt: string:= ApplyEdit(Fx.Text('src\uImplUse.pas'), Impl.Quick[0]);
        FRec.Add(ID_IMPL2, Txt.Contains('implementation' + CRLF + CRLF + 'uses' + CRLF + '  uCsLog;' + CRLF + 'procedure DoIt;'), Txt.Replace(CRLF, '\n'));
        FRec.Add(ID_ASCII, not NotAsciiCrlf(Txt));
      end;
    finally
      Impl.Free;
    end;
    var Intf: TAct:= GetActions(Fx, Dir, 'uIntfUse.pas', Db);
    try
      FRec.Add(ID_INTF1, Intf.Got and (Length(Intf.Quick) = 1), 'n=' + IntToStr(Length(Intf.Quick)));
      if Length(Intf.Quick) >= 1 then
      begin
        var Txt: string:= ApplyEdit(Fx.Text('src\uIntfUse.pas'), Intf.Quick[0]);
        FRec.Add(ID_INTF2, Txt.Contains('uses' + CRLF + '  uHelper,' + CRLF + '  uCsLog;'), Txt.Replace(CRLF, '\n'));
        FRec.Add(ID_INTF3, Txt.IndexOf('uCsLog') < Txt.IndexOf('implementation'));
      end;
    finally
      Intf.Free;
    end;
    var None: TAct:= GetActions(Fx, Dir, 'uAlready.pas', Db);
    try
      FRec.Add(ID_NONE, None.Got and (Length(None.Quick) = 0), 'n=' + IntToStr(Length(None.Quick)));
    finally
      None.Free;
    end;
    // source.addMissingImports (auto uses on save): the single unambiguous fix is re-emitted under the on-save kind, same edit
    Impl:= GetActions(Fx, Dir, 'uImplUse.pas', Db);
    try
      var Kinds: string:= ',' + Impl.Kinds + ',';
      FRec.Add(ID_KINDS, Kinds.Contains(',quickfix,') and Kinds.Contains(',source.addMissingImports,') and Kinds.Contains(',source.removeUnusedImports,'), Impl.Kinds);
      var SrcAdd: TArray<TJSONObject>:= nil;
      for var A: TJSONObject in Impl.All do
        if A.GetValue<string>('kind', '') = 'source.addMissingImports' then
          SrcAdd:= SrcAdd + [A];
      FRec.Add(ID_S1A, Length(SrcAdd) = 1, 'n=' + IntToStr(Length(SrcAdd)));
      if (Length(SrcAdd) = 1) and (Length(Impl.Quick) >= 1) then
      begin
        FRec.Add(ID_S1B, Impl.Quick[0].GetValue('edit').ToJSON = SrcAdd[0].GetValue('edit').ToJSON, SrcAdd[0].GetValue('edit').ToJSON);
        var Hits: Integer:= 0;
        var Ds: TJSONArray:= SrcAdd[0].GetValue<TJSONArray>('diagnostics', nil);
        if Ds <> nil then
          for var D: TJSONValue in Ds do
            if D.GetValue<string>('code', '') = 'unit-missing-from-uses' then
              Inc(Hits);
        FRec.Add(ID_S1C, Hits = 1);
      end;
    finally
      Impl.Free;
    end;
    None:= GetActions(Fx, Dir, 'uAlready.pas', Db);
    try
      FRec.Add(ID_S1PC, None.Got and (None.SourceCount = 0));
    finally
      None.Free;
    end;
    // S2 (NEGATIVE): two units declare CsSite -> never a silent source.* edit; own index (a second CsSite in src would make uImplUse ambiguous too)
    Fx.Put('src2\uCsLog.pas', Fx.Text('src\uCsLog.pas'));
    Fx.Put('src2\System.pas', Fx.Text('src\System.pas'));
    Fx.Put('src2\uCsLog2.pas', 'unit uCsLog2;'#10'interface'#10'var'#10'  CsSite: Integer;'#10'implementation'#10'end.'#10);
    Fx.Put('src2\uAmbig.pas', 'unit uAmbig;'#10'interface'#10'procedure DoIt;'#10'implementation'#10'procedure DoIt;'#10'begin'#10'  CsSite.Send(''x'');'#10'end;'#10'end.'#10);
    var Db2: string:= Fx.P('app2.sqlite');
    TS2.Index(Fx, Fx.P('src2'), Db2);
    var Amb: TAct:= GetActions(Fx, Fx.P('src2'), 'uAmbig.pas', Db2);
    try
      var Hits: Integer:= 0;
      for var D: TJSONObject in Amb.Diags do
        if (D.GetValue<string>('code', '') = 'unit-missing-from-uses') and TS2.Rx(D.GetValue<string>('message', ''), 'uCsLog2') then
          Inc(Hits);
      FRec.Add(ID_P0A, Hits >= 1, 'n=' + IntToStr(Hits));
      FRec.Add(ID_P0B, Amb.Got);
      FRec.Add(ID_S2, Amb.Got and (Amb.SourceCount = 0));
    finally
      Amb.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspMissingUsesCodeActionGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspMissingUsesCodeActionGuardTest.T1LspMissingUsesCodeActionGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspMissingUsesCodeActionGuardCheck', [ID_IMPL1, ID_TITLE, ID_IMPL2, ID_ASCII, ID_INTF1, ID_INTF2, ID_INTF3, ID_NONE, ID_KINDS,
    ID_S1A, ID_S1B, ID_S1C, ID_S1PC, ID_P0A, ID_P0B, ID_S2]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspMissingUsesCodeActionGuardTest);

end.
