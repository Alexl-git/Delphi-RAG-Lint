unit DLT.T4fs5.LspUriEncodingGuard;

/// <summary>Twin of run_lsp_uri_encoding_guard.ps1 (E-LSP-URI-ENCODING): every file:/// URI the LSP server builds for a WorkspaceEdit key (the "Fix: rule" edit, the "Remove unused unit" quickfix and the source.removeUnusedImports action) is in the SAME form as the URI the client sent for that document -- raw (file:///C:/dir/sp%20ace%23x) and VS Code style (file:///c%3A/dir/...).</summary>
/// <remarks>Same 18 checks as the runner (1:1; per client style: plain path, special path "sp ace#x", uses quickfix, source action). Scripted LSP sessions (stdin from a file, spawned private engine, scratch fixture DBs) -- the VS Code part is only the client's URI FORM (a string rule), the editor itself is not involved. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_uri_encoding_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5LspUriEncodingGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the six sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UriEncodingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  FxText = 'unit uFx;'#10#10'interface'#10#10'function Probe: Integer;'#10#10'implementation'#10#10'function Probe: Integer;'#10'begin'#10'  Result:= $Ff;'#10'end;'#10#10'end.'#10;
  DeadText = 'unit uDead;'#10#10'interface'#10#10'procedure DeadProc;'#10#10'implementation'#10#10'procedure DeadProc;'#10'begin'#10'end;'#10#10'end.'#10;
  MainText = 'unit uMain;'#10#10'interface'#10#10'uses'#10'  uDead;'#10#10'procedure MainProc;'#10#10'implementation'#10#10'procedure MainProc;'#10'begin'#10'end;'#10#10'end.'#10;

type
  /// <summary>One session's outcome: the client URI, the edit keys of the first and of the second codeAction, the diagnostics fed.</summary>
  TCase = record
    Uri: string;
    Keys: TArray<string>;
    Keys2: TArray<string>;
    Diags: Integer;
  end;

/// <summary>The runner's ClientUri: the path with space and # encoded; style 'vscode' lower-cases the drive and encodes its colon.</summary>
function ClientUri(const pPath, pStyle: string): string;
begin
  var P: string:= pPath.Replace('\', '/').Replace(' ', '%20').Replace('#', '%23');
  if (pStyle = 'vscode') and TRegEx.IsMatch(P, '^[A-Za-z]:') then
    P:= P.Substring(0, 1).ToLower + '%3A' + P.Substring(2);
  Result:= 'file:///' + P;
end;

/// <summary>The WorkspaceEdit change keys of every action in the answer of request pId.</summary>
function EditKeys(pR: TT4fRpcResult; pId: Integer): TArray<string>;
begin
  Result:= nil;
  var V: TJSONValue:= pR.ResultOf(pId);
  if V is TJSONArray then
    for var A: TJSONValue in TJSONArray(V) do
    begin
      var Ch: TJSONValue:= A.FindValue('edit.changes');
      if Ch is TJSONObject then
        for var Pair: TJSONPair in TJSONObject(Ch) do
          Result:= Result + [Pair.JsonString.Value];
    end;
end;

/// <summary>The runner's AllKeysAre: at least one key and EVERY key equals pUri (case-sensitive).</summary>
function AllKeysAre(const pKeys: TArray<string>; const pUri: string): Boolean;
begin
  Result:= Length(pKeys) >= 1;
  for var K: string in pKeys do
    if K <> pUri then
      Result:= False;
end;

function JoinKeys(const pKeys: TArray<string>): string;
begin
  Result:= string.Join(',', pKeys);
end;

function RunCase(pFx: TC4Fx; const pDirName, pStyle: string): TCase;
begin
  var Dir: string:= pStyle + '-' + pDirName;
  pFx.Put(Dir + '\uFx.pas', FxText);
  var Db: string:= pFx.P(pStyle + '-' + pDirName.Replace(' ', '_').Replace('#', '_') + '.sqlite');
  TT4s1.Idx(pFx, pFx.P(Dir), Db);
  Result.Uri:= ClientUri(pFx.P(Dir + '\uFx.pas'), pStyle);
  var Diag: string:= '{"range":{"start":{"line":11,"character":10},"end":{"line":11,"character":13}},"code":"mixed-case-hex","message":"mixed-case hex","severity":3,"source":"drag-lint"}';
  var R: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, pFx.Work, Db, [
    TT4fLspReq.Note('textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(Result.Uri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(pFx.Text(Dir + '\uFx.pas')) + '}}'),
    TT4fLspReq.Req('textDocument/codeAction', '{"textDocument":{"uri":' + TT4fRpc.JStr(Result.Uri) + '},"range":{"start":{"line":11,"character":0},"end":{"line":11,"character":0}},"context":{"diagnostics":[' + Diag + ']}}')],
    ['--full-rules']);
  try
    Result.Keys:= EditKeys(R, 11);
    Result.Keys2:= nil;
    Result.Diags:= 1;
  finally
    R.Free;
  end;
end;

function RunUsesCase(pFx: TC4Fx; const pDirName, pStyle: string): TCase;
begin
  var Dir: string:= 'uses-' + pStyle + '-' + pDirName;
  pFx.Put(Dir + '\uDead.pas', DeadText);
  pFx.Put(Dir + '\uMain.pas', MainText);
  var Db: string:= pFx.P('uses-' + pStyle + '-' + pDirName.Replace(' ', '_').Replace('#', '_') + '.sqlite');
  TT4s1.Idx(pFx, pFx.P(Dir), Db);
  var Keep: TJSONValue;
  var Rows: TArray<TJSONValue>:= TT4s1.Rows(TT3.Go(pFx, ['lint', pFx.P(Dir + '\uMain.pas'), '--db', TT4fDb.Guard(Db), '--json', '--rule', 'unused-unit-in-uses']).StdOut, Keep);
  var Diags: string:= '';
  Result.Diags:= 0;
  try
    for var Rw: TJSONValue in Rows do
      if TT4s1.Str(Rw, 'rule') = 'unused-unit-in-uses' then
      begin
        Inc(Result.Diags);
        Diags:= Diags + (if Diags = '' then '' else ',') + '{"range":{"start":{"line":' + IntToStr(StrToIntDef(TT4s1.Str(Rw, 'start_line'), 1) - 1) + ',"character":' +
          IntToStr(StrToIntDef(TT4s1.Str(Rw, 'start_col'), 1) - 1) + '},"end":{"line":' + IntToStr(StrToIntDef(TT4s1.Str(Rw, 'end_line'), 1) - 1) + ',"character":' +
          IntToStr(StrToIntDef(TT4s1.Str(Rw, 'end_col'), 1) - 1) + '}},"severity":2,"source":"drag-lint","code":' + TT4fRpc.JStr(TT4s1.Str(Rw, 'rule')) + ',"message":' +
          TT4fRpc.JStr(TT4s1.Str(Rw, 'message')) + '}';
      end;
  finally
    Keep.Free;
  end;
  Result.Uri:= ClientUri(pFx.P(Dir + '\uMain.pas'), pStyle);
  var Rng: string:= '"range":{"start":{"line":0,"character":0},"end":{"line":200,"character":0}}';
  var Doc: string:= '"textDocument":{"uri":' + TT4fRpc.JStr(Result.Uri) + '}';
  var R: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, pFx.Work, Db, [
    TT4fLspReq.Note('textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(Result.Uri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(pFx.Text(Dir + '\uMain.pas')) + '}}'),
    TT4fLspReq.Req('textDocument/codeAction', '{' + Doc + ',' + Rng + ',"context":{"diagnostics":[' + Diags + ']}}'),
    TT4fLspReq.Req('textDocument/codeAction', '{' + Doc + ',' + Rng + ',"context":{"diagnostics":[' + Diags + '],"only":["source.removeUnusedImports"]}}')], []);
  try
    Result.Keys:= EditKeys(R, 11);
    Result.Keys2:= EditKeys(R, 12);
  finally
    R.Free;
  end;
end;

procedure TDLT4fs5LspUriEncodingGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-uri');
  try
    for var Style: string in ['raw', 'vscode'] do
    begin
      var Plain: TCase:= RunCase(Fx, 'plain', Style);
      FRec.Add('control: ' + Style + ' plain path -> an edit key exists', Length(Plain.Keys) >= 1, 'keys=' + JoinKeys(Plain.Keys));
      FRec.Add(Style + ' plain path -> every key equals client URI', AllKeysAre(Plain.Keys, Plain.Uri), 'uri=' + Plain.Uri + ' keys=' + JoinKeys(Plain.Keys));
      var Odd: TCase:= RunCase(Fx, 'sp ace#x', Style);
      FRec.Add(Style + ' special path -> an edit key exists', Length(Odd.Keys) >= 1, 'keys=' + JoinKeys(Odd.Keys));
      FRec.Add(Style + ' special path (space, #) -> every key equals client URI', AllKeysAre(Odd.Keys, Odd.Uri), 'uri=' + Odd.Uri + ' keys=' + JoinKeys(Odd.Keys));
      var U: TCase:= RunUsesCase(Fx, 'sp ace#x', Style);
      FRec.Add('control: ' + Style + ' uses case -> lint reports the dead unit', U.Diags >= 1, 'diags=' + IntToStr(U.Diags));
      FRec.Add(Style + ' uses quickfix -> an edit key exists', Length(U.Keys) >= 1, 'keys=' + JoinKeys(U.Keys));
      FRec.Add(Style + ' uses quickfix -> every key equals client URI', AllKeysAre(U.Keys, U.Uri), 'uri=' + U.Uri + ' keys=' + JoinKeys(U.Keys));
      FRec.Add(Style + ' source.removeUnusedImports -> an edit key exists', Length(U.Keys2) >= 1, 'keys=' + JoinKeys(U.Keys2));
      FRec.Add(Style + ' source.removeUnusedImports -> every key equals client URI', AllKeysAre(U.Keys2, U.Uri), 'uri=' + U.Uri + ' keys=' + JoinKeys(U.Keys2));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5LspUriEncodingGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5LspUriEncodingGuardTest.T1UriEncodingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UriEncodingCheck', ['control: raw plain path -> an edit key exists', 'raw plain path -> every key equals client URI', 'raw special path -> an edit key exists',
    'raw special path (space, #) -> every key equals client URI', 'control: raw uses case -> lint reports the dead unit', 'raw uses quickfix -> an edit key exists',
    'raw uses quickfix -> every key equals client URI', 'raw source.removeUnusedImports -> an edit key exists', 'raw source.removeUnusedImports -> every key equals client URI',
    'control: vscode plain path -> an edit key exists', 'vscode plain path -> every key equals client URI', 'vscode special path -> an edit key exists',
    'vscode special path (space, #) -> every key equals client URI', 'control: vscode uses case -> lint reports the dead unit', 'vscode uses quickfix -> an edit key exists',
    'vscode uses quickfix -> every key equals client URI', 'vscode source.removeUnusedImports -> an edit key exists', 'vscode source.removeUnusedImports -> every key equals client URI']);
  TDUnitX.RegisterTestFixture(TDLT4fs5LspUriEncodingGuardTest);

end.
