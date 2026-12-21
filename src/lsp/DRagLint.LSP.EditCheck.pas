unit DRagLint.LSP.EditCheck;

{ 1.70 LSPV-4 -- compile errors of source texts from a DelphiLSP session that stays open between checks.

  MEASURED 2026-12-16 (DelphiLSP of Studio 37.0). After didOpen DelphiLSP publishes exactly one
  textDocument/publishDiagnostics for that document, about 0.5 s later, also when there is nothing to
  report. It checks ONLY the document that was opened, against the other open documents as they are in
  memory and the rest as it is on disk NOW. didClose publishes nothing.

  Hence the shape: open what must be checked, wait for one answer per document, close everything again.
  An answer that never comes is reported as such; it is never an empty error list. }

interface

uses
    System.JSON
  , System.Generics.Collections
  , DRagLint.LSP.VerifyClient
  ;

type
  /// <summary>One source text to check.</summary>
  TEditText = record
    /// <summary>Full path of the unit the text stands for.</summary>
    FileName: string;
    /// <summary>The text DelphiLSP compiles as that unit; the file itself is not read.</summary>
    Text: string;
  end;

  /// <summary>One compile error.</summary>
  TEditError = record
    /// <summary>1-based line; 0 when DelphiLSP gave no place.</summary>
    Line: Integer;
    /// <summary>1-based column; 0 when DelphiLSP gave no place.</summary>
    Col: Integer;
    /// <summary>The compiler's code, e.g. E2003; '' when there is none.</summary>
    Code: string;
    /// <summary>The message without the code.</summary>
    Message: string;
  end;

  /// <summary>What became of one text.</summary>
  TEditResult = record
    /// <summary>Full path of the unit.</summary>
    FileName: string;
    /// <summary>True when DelphiLSP answered for it. False: nothing is known about it, Errors is empty.</summary>
    Checked: Boolean;
    /// <summary>The errors; warnings and hints are left out.</summary>
    Errors: TArray<TEditError>;
  end;

  /// <summary>One DelphiLSP process with one project, for many checks.</summary>
  /// <remarks>
  /// Not thread-safe. The process ends with the object. Never writes a file except the trace.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.VerifyEdit.pas) ?, DRagLint.CLI.VerifyEdit.TVerifier.Ready (DRagLint.CLI.VerifyEdit.pas)</para>
  /// <para>Used in units: DRagLint.CLI.VerifyEdit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEditCheckSession = class
  strict private
    FClient  : TLspVerifyClient;
    FAnswers : TDictionary<string, TArray<TEditError>>; { by lower-case path: documents answered since the last Open }
    FWaiting : THashSet<string>;                        { lower-case paths opened and not answered }
    FOpened  : TList<string>;                           { paths open in DelphiLSP }
    FVersion : Integer;                                 { of the last text sent; only has to grow }
    FUsable  : Boolean;
    procedure Published(const pMethod: string; pParams: TJSONValue);
    procedure TellOpen(const pText: TEditText);
    procedure TellAgain(const pText: TEditText);
    function Answers(const pTexts: TArray<TEditText>; pTimeoutMs: Integer): TArray<TEditResult>;
  public
    /// <summary>Creates a session that is not started.</summary>
    /// <param name="pExe">Full path of DelphiLSP.exe.</param>
    /// <param name="pTraceFile">File every message is appended to; '' for none.</param>
    constructor Create(const pExe, pTraceFile: string);
    /// <summary>Ends DelphiLSP.</summary>
    destructor Destroy; override;
    /// <summary>Starts DelphiLSP with a project.</summary>
    /// <param name="pSettings">The `settings` object of the project's .delphilsp.json, JSON text.</param>
    /// <param name="pRoot">The project's folder.</param>
    /// <param name="pTimeoutMs">Limit for its first answer.</param>
    /// <returns>'' when ready, else the reason.</returns>
    function Start(const pSettings, pRoot: string; pTimeoutMs: Integer): string;
    /// <summary>Opens the texts and waits for the answer to each. They stay open, so a later Check of other units sees them.</summary>
    /// <param name="pTexts">The texts; each unit at most once between two CloseAll calls.</param>
    /// <param name="pTimeoutMs">The longest wait without any new answer.</param>
    /// <returns>One result per text, in the same order.</returns>
    /// <remarks>
    /// An unanswered text makes the session unusable: its answer could still arrive and be taken for a later one.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.VerifyEdit.TVerifier.CheckAll (DRagLint.CLI.VerifyEdit.pas), DRagLint.CLI.VerifyEdit.TVerifier.CheckDependants (DRagLint.CLI.VerifyEdit.pas), DRagLint.CLI.VerifyEdit.TVerifier.CheckEdited (DRagLint.CLI.VerifyEdit.pas), DRagLint.CLI.VerifyEdit.TVerifier.DropOldErrors (DRagLint.CLI.VerifyEdit.pas)</para>
    /// <para>Calls: DRagLint.LSP.EditCheck.TEditCheckSession.Answers, DRagLint.LSP.EditCheck.TEditCheckSession.TellOpen</para>
    /// <para>Returns: Answers(pTexts, pTimeoutMs)</para>
    /// <seealso cref="DRagLint.LSP.EditCheck.TEditCheckSession.Answers"/>
    /// <seealso cref="DRagLint.LSP.EditCheck.TEditCheckSession.TellOpen"/>
    /// <seealso cref="DRagLint.LSP.EditCheck.TEditCheckSession.CloseAll"/>
    /// <seealso cref="DRagLint.LSP.EditCheck.TEditCheckSession.Create"/>
    /// <seealso cref="DRagLint.LSP.EditCheck.TEditCheckSession.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Check(const pTexts: TArray<TEditText>; pTimeoutMs: Integer): TArray<TEditResult>;
    /// <summary>Sends open texts again and waits for the answers.</summary>
    /// <param name="pTexts">Texts an earlier Check opened.</param>
    /// <param name="pTimeoutMs">The longest wait without any new answer.</param>
    /// <returns>One result per text, in the same order.</returns>
    /// <remarks>
    /// For several edited units. DelphiLSP does not check a document again when another one changes. Texts opened in
    /// one go were judged together when measured (3 units, 2026-12-16), but nothing promises that: on a slow machine the first
    /// could be checked before the last arrives. The answers of this second round are about all of them for certain.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.VerifyEdit.TVerifier.CheckEdited (DRagLint.CLI.VerifyEdit.pas)</para>
    /// <para>Calls: DRagLint.LSP.EditCheck.TEditCheckSession.Answers, DRagLint.LSP.EditCheck.TEditCheckSession.TellAgain</para>
    /// <para>Returns: Answers(pTexts, pTimeoutMs)</para>
    /// <seealso cref="DRagLint.LSP.EditCheck.TEditCheckSession.Answers"/>
    /// <seealso cref="DRagLint.LSP.EditCheck.TEditCheckSession.TellAgain"/>
    /// <seealso cref="DRagLint.LSP.EditCheck.TEditCheckSession.Check"/>
    /// <seealso cref="DRagLint.LSP.EditCheck.TEditCheckSession.CloseAll"/>
    /// <seealso cref="DRagLint.LSP.EditCheck.TEditCheckSession.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Recheck(const pTexts: TArray<TEditText>; pTimeoutMs: Integer): TArray<TEditResult>;
    /// <summary>Why the last Check left a text unanswered.</summary>
    /// <param name="pTimeoutMs">The limit that Check had.</param>
    /// <returns>A sentence for the user: the time is over, or DelphiLSP ended.</returns>
    function NoAnswer(pTimeoutMs: Integer): string;
    /// <summary>Closes every open text: DelphiLSP reads those units from disk again.</summary>
    procedure CloseAll;
    /// <summary>True while the session can take another Check.</summary>
    /// <returns>False before Start, after an unanswered text and after DelphiLSP ended.</returns>
    function Usable: Boolean;
  end;

implementation

uses
    Winapi.Windows
  , System.SysUtils
  , System.StrUtils
  ;

const
  PUBLISH        = 'textDocument/publishDiagnostics';
  SEVERITY_ERROR = 1;
  PUMP_MS        = 20;

{ The errors of one publishDiagnostics message (severity 1, or none given) and the document they belong to. }
function PublishedErrors(pParams: TJSONValue; out pPath: string): TArray<TEditError>;
var
  Uri  : string;
  Items: TJSONArray;
  Sev  : Integer;
  E    : TEditError;
begin
  Result:= nil;
  pPath:= '';
  if (pParams = nil) or not pParams.TryGetValue<string>('uri', Uri) then Exit;
  pPath:= UriToPath(Uri);
  if not pParams.TryGetValue<TJSONArray>('diagnostics', Items) then Exit;
  for var Item in Items do
  begin
    if Item.TryGetValue<Integer>('severity', Sev) and (Sev <> SEVERITY_ERROR) then Continue;
    E:= Default(TEditError);
    if Item.TryGetValue<Integer>('range.start.line', E.Line) then Inc(E.Line);
    if Item.TryGetValue<Integer>('range.start.character', E.Col) then Inc(E.Col);
    Item.TryGetValue<string>('code', E.Code);
    Item.TryGetValue<string>('message', E.Message);
    { the message repeats the code: 'E2003 Undeclared identifier: ...' }
    if (E.Code <> '') and StartsText(E.Code + ' ', E.Message) then E.Message:= Copy(E.Message, Length(E.Code) + 2, MaxInt);
    Result:= Result + [E];
  end;
end;

{ TEditCheckSession }

constructor TEditCheckSession.Create(const pExe, pTraceFile: string);
begin
  inherited Create;
  FAnswers:= TDictionary<string, TArray<TEditError>>.Create;
  FWaiting:= THashSet<string>.Create;
  FOpened:= TList<string>.Create;
  FClient:= TLspVerifyClient.Create(pExe, pTraceFile);
  FClient.OnNotification:=
    procedure(pMethod: string; pParams: TJSONValue)
    begin
      Published(pMethod, pParams);
    end;
end;

destructor TEditCheckSession.Destroy;
begin
  FClient.Free;
  FOpened.Free;
  FWaiting.Free;
  FAnswers.Free;
  inherited;
end;

procedure TEditCheckSession.Published(const pMethod: string; pParams: TJSONValue);
begin
  if pMethod <> PUBLISH then Exit;
  var Path: string;
  var Errors: TArray<TEditError>:= PublishedErrors(pParams, Path);
  FAnswers.AddOrSetValue(LowerCase(Path), Errors);
  FWaiting.Remove(LowerCase(Path));
end;

function TEditCheckSession.Start(const pSettings, pRoot: string; pTimeoutMs: Integer): string;
begin
  Result:= FClient.Handshake(pSettings, pRoot, pTimeoutMs);
  FUsable:= Result = '';
end;

function TEditCheckSession.Usable: Boolean;
begin
  Result:= FUsable and FClient.Alive;
end;

procedure TEditCheckSession.TellOpen(const pText: TEditText);
begin
  var Doc: TJSONObject:= TJSONObject.Create;
  Doc.AddPair('uri', PathToUri(pText.FileName));
  Doc.AddPair('languageId', 'delphi');
  Inc(FVersion);
  Doc.AddPair('version', TJSONNumber.Create(FVersion));
  Doc.AddPair('text', pText.Text);
  FAnswers.Remove(LowerCase(pText.FileName));
  FWaiting.Add(LowerCase(pText.FileName));
  FOpened.Add(pText.FileName);
  FClient.Notify('textDocument/didOpen', TJSONObject.Create(TJSONPair.Create('textDocument', Doc)));
end;

procedure TEditCheckSession.TellAgain(const pText: TEditText);
begin
  Inc(FVersion);
  var Doc: TJSONObject:= TJSONObject.Create;
  Doc.AddPair('uri', PathToUri(pText.FileName));
  Doc.AddPair('version', TJSONNumber.Create(FVersion));
  var Changes: TJSONArray:= TJSONArray.Create;
  Changes.AddElement(TJSONObject.Create(TJSONPair.Create('text', pText.Text)));
  FAnswers.Remove(LowerCase(pText.FileName));
  FWaiting.Add(LowerCase(pText.FileName));
  FClient.Notify('textDocument/didChange', TJSONObject.Create(TJSONPair.Create('textDocument', Doc)).AddPair('contentChanges', Changes));
end;

function TEditCheckSession.Check(const pTexts: TArray<TEditText>; pTimeoutMs: Integer): TArray<TEditResult>;
begin
  for var T in pTexts do TellOpen(T);
  Result:= Answers(pTexts, pTimeoutMs);
end;

function TEditCheckSession.Recheck(const pTexts: TArray<TEditText>; pTimeoutMs: Integer): TArray<TEditResult>;
begin
  for var T in pTexts do TellAgain(T);
  Result:= Answers(pTexts, pTimeoutMs);
end;

{ Waits for the documents just sent. }
function TEditCheckSession.Answers(const pTexts: TArray<TEditText>; pTimeoutMs: Integer): TArray<TEditResult>;
begin
  Result:= nil;
  var Left: Integer:= FWaiting.Count;
  var Since: UInt64:= GetTickCount64;
  while (Left > 0) and FClient.Alive and (GetTickCount64 - Since < UInt64(pTimeoutMs)) do
  begin
    FClient.Pump(PUMP_MS);
    if FWaiting.Count < Left then Since:= GetTickCount64;
    Left:= FWaiting.Count;
  end;
  if Left > 0 then FUsable:= False;
  for var T in pTexts do
  begin
    var R: TEditResult:= Default(TEditResult);
    R.FileName:= T.FileName;
    R.Checked:= FAnswers.TryGetValue(LowerCase(T.FileName), R.Errors);
    Result:= Result + [R];
  end;
end;

function TEditCheckSession.NoAnswer(pTimeoutMs: Integer): string;
begin
  Result:= if FClient.Alive then Format('DelphiLSP did not answer within %d ms', [pTimeoutMs]) else 'DelphiLSP ended without an answer';
end;

procedure TEditCheckSession.CloseAll;
begin
  for var Path in FOpened do
    FClient.Notify('textDocument/didClose', TJSONObject.Create(TJSONPair.Create('textDocument',
      TJSONObject.Create(TJSONPair.Create('uri', PathToUri(Path))))));
  FOpened.Clear;
  FAnswers.Clear;
end;

end.
