unit DLT.T4fs6.LspWatchPascalGuard;

/// <summary>Twin of run_lsp_watch_pascal_guard.ps1: a .pas edited ON DISK (by an agent, not in the editor) must re-lint without a server restart.
/// The VS Code client watches **/*.{pas,dpr,dpk,inc,dfm} and sends workspace/didChangeWatchedFiles; the server re-lints files the client has NOT
/// open. PC1: Changed (2) for a closed file with a with-statement publishes non-empty diagnostics; PC2: the file rewritten clean, Changed again,
/// publishes an EMPTY array; REF: draglint/refreshDiagnostics for an OPEN uri publishes (positive control for NEG); NEG: Changed (2) for an OPEN
/// uri publishes nothing (the editor buffer is authoritative); NEG2: Changed (2) for a non-lintable drag-lint.json publishes nothing.</summary>
/// <remarks>6 tests, 1:1 with the runner's Check lines (the runner's `PC: didOpen publishes` is the sixth). One LIVE `lsp` session over TT4fPipe
/// (the fixture is rewritten between messages, so a recorded stdin file cannot drive it) with the runner's waits (20 s per expected publish, 3 s
/// quiet windows). Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_watch_pascal_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6LspWatchPascalGuardTest = class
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
    procedure T1LspWatchPascalGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common;

const
  ID_PC1 = 'PC1: publishDiagnostics arrives with findings';
  ID_PC2 = 'PC2: publishDiagnostics arrives with an EMPTY array';
  ID_DIDOPEN = 'PC: didOpen publishes';
  ID_REF = 'REF: refreshDiagnostics republishes an open uri';
  ID_NEG = 'NEG: no publish for the open uri';
  ID_NEG2 = 'NEG2: no publish for the manifest uri';
  WAIT_MS = 20000;
  QUIET_MS = 3000;
  INIT_PUMP_MS = 1500;
  CHANGED = 2;

/// <summary>The runners' New-Src: the unit text, with a with-statement finding or a clean call.</summary>
function NewSrc(pWithFinding: Boolean): string;
begin
  var Body: string:= (if pWithFinding then '  with X do'#13#10'    Free;' else '  X.Free;');
  Result:= 'unit uWatch;'#13#10#13#10'interface'#13#10#13#10'procedure A(X: TObject);'#13#10#13#10'implementation'#13#10#13#10'procedure A(X: TObject);'#13#10'begin'#13#10 +
    Body + #13#10'end;'#13#10#13#10'end.'#13#10;
end;

function UriOf(const pPath: string): string;
begin
  Result:= 'file:///' + pPath.Replace('\', '/').Replace(' ', '%20');
end;

procedure NotifyChanged(pLive: TS6Live; const pUri: string);
begin
  pLive.Send(TT4fRpc.Msg(0, 'workspace/didChangeWatchedFiles', '{"changes":[{"uri":' + TT4fRpc.JStr(pUri) + ',"type":' + IntToStr(CHANGED) + '}]}'));
end;

procedure TDLT4fs6LspWatchPascalGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6wp');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('src\drag-lint-lint.json', '{ "enabled": ["with-statement"] }'); { OFF by default since 2.12; in src, where a drag-lint.json lies }
    var FileP: string:= Fx.P('src\uWatch.pas');
    var Other: string:= Fx.P('src\uOpen.pas');
    var Json: string:= Fx.P('src\drag-lint.json');
    TDirectory.CreateDirectory(Fx.P('src'));
    TFile.WriteAllText(FileP, NewSrc(True), TEncoding.ASCII);
    TFile.WriteAllText(Other, NewSrc(True), TEncoding.ASCII);
    TFile.WriteAllText(Json, '{}', TEncoding.ASCII);
    var Uri: string:= UriOf(FileP);
    var UriOpen: string:= UriOf(Other);
    var UriJson: string:= UriOf(Json);
    var L: TS6Live:= TS6Live.Create(TS2.Exe, ['lsp'], Fx.Work);
    try
      L.Send(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":' + TT4fRpc.JStr(UriOf(Fx.Work)) + ',"capabilities":{}}'));
      L.Send(TT4fRpc.Msg(0, 'initialized', '{}'));
      L.Pump(INIT_PUMP_MS);
      // PC1: Changed, file not open, with-statement on disk
      var B: Integer:= L.PubCount(Uri);
      NotifyChanged(L, Uri);
      var P: TJSONObject:= L.WaitPub(Uri, B, WAIT_MS);
      FRec.Add(ID_PC1, (P <> nil) and (TS6.ArrCount(P, 'diagnostics') >= 1), (if P = nil then 'no publish' else 'n=' + IntToStr(TS6.ArrCount(P, 'diagnostics'))));
      // PC2: the file rewritten clean on disk, Changed again
      TFile.WriteAllText(FileP, NewSrc(False), TEncoding.ASCII);
      B:= L.PubCount(Uri);
      NotifyChanged(L, Uri);
      P:= L.WaitPub(Uri, B, WAIT_MS);
      FRec.Add(ID_PC2, (P <> nil) and (TS6.ArrCount(P, 'diagnostics') = 0), (if P = nil then 'no publish' else 'n=' + IntToStr(TS6.ArrCount(P, 'diagnostics'))));
      // REF: didOpen then draglint/refreshDiagnostics (positive control)
      L.Send(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(UriOpen) + ',"languageId":"pascal","version":1,"text":' +
        TT4fRpc.JStr(TFile.ReadAllText(Other, TEncoding.ASCII)) + '}}'));
      FRec.Add(ID_DIDOPEN, L.WaitPub(UriOpen, 0, WAIT_MS) <> nil);
      L.Pump(QUIET_MS);
      B:= L.PubCount(UriOpen);
      L.Send(TT4fRpc.Msg(0, 'draglint/refreshDiagnostics', '{"uris":[' + TT4fRpc.JStr(UriOpen) + ']}'));
      FRec.Add(ID_REF, L.WaitPub(UriOpen, B, WAIT_MS) <> nil);
      // NEG: Changed for an OPEN uri must not publish
      L.Pump(QUIET_MS);
      B:= L.PubCount(UriOpen);
      NotifyChanged(L, UriOpen);
      L.Pump(QUIET_MS);
      FRec.Add(ID_NEG, L.PubCount(UriOpen) = B, Format('before=%d after=%d', [B, L.PubCount(UriOpen)]));
      // NEG2: Changed for drag-lint.json must not publish diagnostics for it
      NotifyChanged(L, UriJson);
      L.Pump(QUIET_MS);
      FRec.Add(ID_NEG2, L.PubCount(UriJson) = 0);
      L.Shutdown;
    finally
      L.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6LspWatchPascalGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6LspWatchPascalGuardTest.T1LspWatchPascalGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspWatchPascalGuardCheck', [ID_PC1, ID_PC2, ID_DIDOPEN, ID_REF, ID_NEG, ID_NEG2]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6LspWatchPascalGuardTest);

end.
