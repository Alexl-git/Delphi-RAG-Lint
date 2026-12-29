unit DLT.T4fs4.LspLiveBufferGuard;

/// <summary>Twin of run_lsp_live_buffer_guard.ps1: position requests answer about the CLIENT'S BUFFER, not the file on disk (owner 2026-08-18,
/// `var S:= AExceptionInfo.Assign` typed but unsaved: hover returned null). PC1 a disk-backed hover resolves; NC1 the buffer-only position
/// without didChange stays null; case 1 hover after didChange; case 2 completion at the unsaved dot; NC2 didClose releases the overlay; case 3
/// initialize advertises textDocumentSync Full (1); case 4 the server never wrote the buffer to disk.</summary>
/// <remarks>17 tests, 1:1 with the runner's Check lines. Seven scripted `lsp --db` sessions (stdin from a file); the buffer text is NEVER
/// written to disk. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_live_buffer_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspLiveBufferGuardTest = class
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
    procedure T1LspLiveBufferGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_BUILT = 'built the fixture index';
  ID_LOC = 'located both probe lines';
  ID_PREM1 = 'PREMISE: the identifier is absent from the disk line';
  ID_PREM2 = 'PREMISE: the disk line contains no dot at all';
  ID_PC1 = 'disk-backed hover resolves AlreadySavedMethod';
  ID_NC1 = 'unsynced buffer position yields nothing';
  ID_H1 = 'hover returns content for the unsaved symbol';
  ID_H2 = 'names TLiveThing.Assign';
  ID_H3 = 'shows the real parameter ASource';
  ID_C1 = 'completion returns items at the unsaved dot';
  ID_C2 = 'offers Assign';
  ID_C3 = 'offers AlreadySavedMethod';
  ID_C4 = 'offers LiveField';
  ID_NC2 = 'closed document falls back to disk (null again)';
  ID_CAP1 = 'capabilities carry textDocumentSync';
  ID_CAP2 = 'textDocumentSync is Full (1)';
  ID_DISK = 'disk file still holds the dotless line';
  M_HOVER = 'textDocument/hover';
  ID_REQ = 2;
  ID_SHUT = 3;
  LIB_SRC = '''
    unit LiveLib;

    interface

    type
      TLiveSource = class
      public
        SourceMark: Integer;
      end;

      TLiveThing = class
      public
        LiveField: Integer;
        procedure Assign(ASource: TLiveSource);
        procedure AlreadySavedMethod;
      end;

    implementation

    procedure TLiveThing.Assign(ASource: TLiveSource);
    begin
    end;

    procedure TLiveThing.AlreadySavedMethod;
    begin
    end;

    end.
    ''';
  APP_SRC = '''
    unit LiveApp;

    interface

    procedure UseLive;

    implementation

    uses
      LiveLib;

    procedure UseLive;
    var
      Thing: TLiveThing;
      Src: TLiveSource;
    begin
      Thing.AlreadySavedMethod;
      Src := nil;
    end;

    end.
    ''';

/// <summary>Index of the first line of pLines that contains pNeedle, -1 when none.</summary>
function FindLine(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I);
end;

/// <summary>The runners' Invoke-Lsp: pSync 'none' = never tell the server about the buffer; 'change' = didOpen bare then didChange with the
/// full buffer; 'close' = as change, then didClose before the request. Returns the response to id 2 (clone; the caller frees), nil when none.</summary>
function InvokeLsp(pFx: TC4Fx; const pDb, pUri, pDisk, pBuffer, pMethod, pSync: string; pLine, pChar: Integer): TJSONObject;  // dl:ok too-many-parameters@804c -- REVIEWED 2026-12-08 DTEST4F: helper mirrors the runner function arguments one for one
begin
  var Stdin: string:= TS4.Hdr + TS4.Open(pUri, pDisk);
  if pSync <> 'none' then
    Stdin:= Stdin + TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didChange', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) +
      ',"version":2},"contentChanges":[{"text":' + TT4fRpc.JStr(pBuffer) + '}]}'));
  if pSync = 'close' then
    Stdin:= Stdin + TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didClose', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + '}}'));
  Stdin:= Stdin + TT4fRpc.Frame(TT4fRpc.Msg(ID_REQ, pMethod, TT4fRpc.PosParams(pUri, pLine, pChar))) + TT4fRpc.Frame(TT4fRpc.Msg(ID_SHUT, 'shutdown', '{}'));
  var R: TT4fRpcResult:= TS4.Lsp(pFx, ['--db', TT4fDb.Guard(pDb)], Stdin);
  try
    Result:= nil;
    var O: TJSONObject:= R.Response(ID_REQ);
    if O <> nil then
      Result:= TJSONObject(O.Clone);
  finally
    R.Free;
  end;
end;

/// <summary>The runners' HoverText: result.contents.value, '' for a null result or no reply.</summary>
function HoverText(pResp: TJSONObject): string;
begin
  Result:= '';
  if pResp = nil then
    Exit;
  var V: TJSONValue:= pResp.GetValue('result');
  if V is TJSONObject then
    Result:= TJSONObject(V).GetValue<string>('contents.value', '');
end;

/// <summary>The runners' CompletionLabels joined with ',' and framed with commas (',a,b,').</summary>
function LabelsOf(pResp: TJSONObject; out pCount: Integer): string;
begin
  Result:= ',';
  pCount:= 0;
  if pResp = nil then
    Exit;
  var V: TJSONValue:= pResp.GetValue('result');
  var Items: TJSONArray:= nil;
  if V is TJSONObject then
    Items:= TJSONObject(V).GetValue<TJSONArray>('items', nil)
  else if V is TJSONArray then
    Items:= TJSONArray(V);
  if Items = nil then
    Exit;
  for var I: TJSONValue in Items do
  begin
    Inc(pCount);
    Result:= Result + (I as TJSONObject).GetValue<string>('label', '') + ',';
  end;
end;

procedure TDLT4fs4LspLiveBufferGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4lb');
  try
    Fx.Put('LiveLib.pas', LIB_SRC);
    Fx.Put('LiveApp.pas', APP_SRC);
    var AppFile: string:= Fx.P('LiveApp.pas');
    var Disk: string:= Fx.Text('LiveApp.pas');
    // the buffer is identical except the dotless line has become a member access; it is NEVER written to AppFile
    var Buffer: string:= Disk.Replace('  Src := nil;', '  Thing.Assign(Src);');
    var Db: string:= Fx.P('live.sqlite');
    TS2.Index(Fx, Fx.Work, Db);
    FRec.Add(ID_BUILT, TFile.Exists(Db));
    var DiskLines: TArray<string>:= Disk.Replace(#13#10, #10).Split([#10]);
    var BufLines: TArray<string>:= Buffer.Replace(#13#10, #10).Split([#10]);
    var SavedLine: Integer:= FindLine(DiskLines, 'AlreadySavedMethod;');
    var LiveLine: Integer:= FindLine(BufLines, 'Thing.Assign(Src);');
    var SavedCol: Integer:= DiskLines[SavedLine].IndexOf('AlreadySavedMethod') + 4;  // dl:ok magic-literal@48fe -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var LiveCol: Integer:= BufLines[LiveLine].IndexOf('Assign') + 3;  // dl:ok magic-literal@31e4 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var DotCol: Integer:= BufLines[LiveLine].IndexOf('.') + 1;
    FRec.Add(ID_LOC, (SavedLine >= 0) and (LiveLine >= 0), 'saved=' + IntToStr(SavedLine) + ' live=' + IntToStr(LiveLine));
    FRec.Add(ID_PREM1, not TS2.Rx(DiskLines[LiveLine], 'Assign'), 'disk line = [' + DiskLines[LiveLine] + ']');
    FRec.Add(ID_PREM2, not TS2.Rx(DiskLines[LiveLine], '\.'), 'disk line = [' + DiskLines[LiveLine] + ']');
    var Uri: string:= TS4.Uri(AppFile);
    var Resp: TJSONObject:= InvokeLsp(Fx, Db, Uri, Disk, Buffer, M_HOVER, 'none', SavedLine, SavedCol);
    var Txt: string:= HoverText(Resp);
    Resp.Free;
    FRec.Add(ID_PC1, TS2.Rx(Txt, 'AlreadySavedMethod'), 'got: [' + Txt + ']');
    Resp:= InvokeLsp(Fx, Db, Uri, Disk, Buffer, M_HOVER, 'none', LiveLine, LiveCol);
    Txt:= HoverText(Resp);
    Resp.Free;
    FRec.Add(ID_NC1, Txt = '', 'got: [' + Txt + ']');
    Resp:= InvokeLsp(Fx, Db, Uri, Disk, Buffer, M_HOVER, 'change', LiveLine, LiveCol);
    Txt:= HoverText(Resp);
    Resp.Free;
    FRec.Add(ID_H1, Txt <> '', 'got: [' + Txt + ']');
    FRec.Add(ID_H2, TS2.Rx(Txt, 'TLiveThing'), 'got: [' + Txt + ']');
    FRec.Add(ID_H3, TS2.Rx(Txt, 'ASource'), 'got: [' + Txt + ']');
    Resp:= InvokeLsp(Fx, Db, Uri, Disk, Buffer, 'textDocument/completion', 'change', LiveLine, DotCol);
    var Cnt: Integer;
    var Labels: string:= LabelsOf(Resp, Cnt);
    Resp.Free;
    FRec.Add(ID_C1, Cnt > 0, 'count=' + IntToStr(Cnt));
    FRec.Add(ID_C2, Labels.Contains(',Assign,'), 'got: ' + Labels);
    FRec.Add(ID_C3, Labels.Contains(',AlreadySavedMethod,'), 'got: ' + Labels);
    FRec.Add(ID_C4, Labels.Contains(',LiveField,'), 'got: ' + Labels);
    Resp:= InvokeLsp(Fx, Db, Uri, Disk, Buffer, M_HOVER, 'close', LiveLine, LiveCol);
    Txt:= HoverText(Resp);
    Resp.Free;
    FRec.Add(ID_NC2, Txt = '', 'got: [' + Txt + ']');
    // case 3: the server must ADVERTISE sync, or no client will ever send it
    var R: TT4fRpcResult:= TS4.Lsp(Fx, ['--db', TT4fDb.Guard(Db)], TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(ID_SHUT, 'shutdown', '{}')));
    try
      var Sync: string:= '';
      var Res: TJSONValue:= R.ResultOf(1);
      if Res is TJSONObject then
      begin
        var V: TJSONValue:= TJSONObject(Res).FindValue('capabilities.textDocumentSync.change');
        if V <> nil then
          Sync:= V.Value;
      end;
      FRec.Add(ID_CAP1, Sync <> '', 'got: [' + Sync + ']');
      FRec.Add(ID_CAP2, Sync = '1', 'got: [' + Sync + ']');
    finally
      R.Free;
    end;
    // case 4: disk stayed untouched
    var OnDisk: string:= Fx.Text('LiveApp.pas');
    FRec.Add(ID_DISK, TS2.Rx(OnDisk, '\r?\n  Src := nil;\r?\n'), (if TS2.Rx(OnDisk, 'Thing\.Assign') then 'THE SERVER WROTE TO THE SOURCE FILE' else ''));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspLiveBufferGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspLiveBufferGuardTest.T1LspLiveBufferGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspLiveBufferGuardCheck', [ID_BUILT, ID_LOC, ID_PREM1, ID_PREM2, ID_PC1, ID_NC1, ID_H1, ID_H2, ID_H3, ID_C1, ID_C2, ID_C3, ID_C4,
    ID_NC2, ID_CAP1, ID_CAP2, ID_DISK]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspLiveBufferGuardTest);

end.
