unit LspvSpike.Diag;

(* 1.69 LSPV-SPIKE (INBOX-delphilsp-verification-and-refactoring ideas 4 and 2): the pure half of the spike that
   asks DelphiLSP for compiler diagnostics after an edit -- an AI edit, or one drag-lint fixer -- and reports the
   errors the edit INTRODUCED. Not shipped: tools\lspv-spike is a measurement, its verdict is in
   docs\INBOX-delphilsp-verification-and-refactoring.md. The process half is LspvSpike.dpr. *)

interface

uses
  System.JSON;

type
  /// <summary>One LSP diagnostic of a textDocument/publishDiagnostics notification.</summary>
  TLspDiag = record
    /// <summary>1-based line (LSP sends 0-based).</summary>
    Line    : Integer;
    /// <summary>1-based column.</summary>
    Col     : Integer;
    /// <summary>LSP DiagnosticSeverity: 1 error, 2 warning, 3 information, 4 hint; 1 when the server omits it.</summary>
    Severity: Integer;
    /// <summary>The diagnostic code as text ('' when absent), e.g. 'E2003'.</summary>
    Code    : string;
    /// <summary>The message.</summary>
    Message : string;
  end;

/// <summary>Reads the params of one textDocument/publishDiagnostics notification.</summary>
/// <param name="pParams">The notification's params; nil or a non-object gives no diagnostics.</param>
/// <param name="pUri">The document URI ('' when absent).</param>
/// <returns>The diagnostics in server order; an entry without a range is kept at line 0, column 0.</returns>
function ParseDiagnostics(const pParams: TJSONValue; out pUri: string): TArray<TLspDiag>;

/// <summary>The errors of pAfter that pBefore did not have: what an edit introduced.</summary>
/// <param name="pBefore">Diagnostics of the file before the edit.</param>
/// <param name="pAfter">Diagnostics of the edited file.</param>
/// <returns>The severity-1 diagnostics of pAfter beyond pBefore, compared as a MULTISET of (code, message) -- the
/// position is ignored, because an edit moves the lines below it.</returns>
function NewErrors(const pBefore, pAfter: TArray<TLspDiag>): TArray<TLspDiag>;

/// <summary>The number of errors (severity 1) in a diagnostic list.</summary>
/// <param name="pDiags">The diagnostics.</param>
/// <returns>The error count.</returns>
function ErrorCount(const pDiags: TArray<TLspDiag>): Integer;

/// <summary>The spike's one-word verdict on an edit.</summary>
/// <param name="pPublished">False when DelphiLSP published nothing for the edited file within the timeout.</param>
/// <param name="pNew">NewErrors of the edit.</param>
/// <returns>'no-answer' when nothing was published, 'clean' when the edit introduced no error, else 'breaks'.</returns>
function EditVerdict(pPublished: Boolean; const pNew: TArray<TLspDiag>): string;

/// <summary>One diagnostic as a tab-separated line: line, column, severity, code, message.</summary>
/// <param name="pDiag">The diagnostic.</param>
/// <returns>The line, no line break; tabs and line breaks inside the message become spaces.</returns>
function DiagTsv(const pDiag: TLspDiag): string;

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

const
  SEVERITY_ERROR = 1;

function IntMember(pObj: TJSONObject; const pName: string; pDefault: Integer): Integer;
var
  V: TJSONValue;
begin
  V:= pObj.GetValue(pName);
  Result:= if V is TJSONNumber then TJSONNumber(V).AsInt else pDefault;
end;

function ParseDiagnostics(const pParams: TJSONValue; out pUri: string): TArray<TLspDiag>;
var
  Obj  : TJSONObject;
  Arr  : TJSONValue;
  Item : TJSONValue;
  D    : TLspDiag;
  Rng  : TJSONValue;
  Start: TJSONValue;
  CodeV: TJSONValue;
  Res  : TList<TLspDiag>;
begin
  Result:= nil;
  pUri:= '';
  if pParams is not TJSONObject then Exit;
  Obj:= TJSONObject(pParams);
  Obj.TryGetValue<string>('uri', pUri);
  Arr:= Obj.GetValue('diagnostics');
  if Arr is not TJSONArray then Exit;
  Res:= TList<TLspDiag>.Create;
  try
    for Item in TJSONArray(Arr) do
    begin
      if Item is not TJSONObject then Continue;
      D:= Default(TLspDiag);
      D.Severity:= IntMember(TJSONObject(Item), 'severity', SEVERITY_ERROR);
      TJSONObject(Item).TryGetValue<string>('message', D.Message);
      CodeV:= TJSONObject(Item).GetValue('code');
      if CodeV is TJSONString then D.Code:= TJSONString(CodeV).Value
      else if CodeV is TJSONNumber then D.Code:= TJSONNumber(CodeV).ToString;
      Rng:= TJSONObject(Item).GetValue('range');
      Start:= if Rng is TJSONObject then TJSONObject(Rng).GetValue('start') else nil;
      if Start is TJSONObject then
      begin
        D.Line:= IntMember(TJSONObject(Start), 'line', -1) + 1;
        D.Col := IntMember(TJSONObject(Start), 'character', -1) + 1;
      end;
      Res.Add(D);
    end;
    Result:= Res.ToArray;
  finally
    Res.Free;
  end;
end;

function KeyOf(const pDiag: TLspDiag): string;
begin
  Result:= pDiag.Code + #9 + pDiag.Message;
end;

function NewErrors(const pBefore, pAfter: TArray<TLspDiag>): TArray<TLspDiag>;
var
  Counts: TDictionary<string, Integer>;
  D     : TLspDiag;
  N     : Integer;
  Res   : TList<TLspDiag>;
begin
  Counts:= TDictionary<string, Integer>.Create;
  Res:= TList<TLspDiag>.Create;
  try
    for D in pBefore do
      if D.Severity = SEVERITY_ERROR then
      begin
        if not Counts.TryGetValue(KeyOf(D), N) then N:= 0;
        Counts.AddOrSetValue(KeyOf(D), N + 1);
      end;
    for D in pAfter do
    begin
      if D.Severity <> SEVERITY_ERROR then Continue;
      if Counts.TryGetValue(KeyOf(D), N) and (N > 0) then Counts[KeyOf(D)]:= N - 1
      else Res.Add(D);
    end;
    Result:= Res.ToArray;
  finally
    Res.Free;
    Counts.Free;
  end;
end;

function ErrorCount(const pDiags: TArray<TLspDiag>): Integer;
var
  D: TLspDiag;
begin
  Result:= 0;
  for D in pDiags do
    if D.Severity = SEVERITY_ERROR then Inc(Result);
end;

function EditVerdict(pPublished: Boolean; const pNew: TArray<TLspDiag>): string;
begin
  if not pPublished then Exit('no-answer');
  Result:= if Length(pNew) = 0 then 'clean' else 'breaks';
end;

function DiagTsv(const pDiag: TLspDiag): string;
begin
  Result:= Format('%d'#9'%d'#9'%d'#9'%s'#9'%s', [pDiag.Line, pDiag.Col, pDiag.Severity, pDiag.Code,
    pDiag.Message.Replace(#9, ' ').Replace(#13, ' ').Replace(#10, ' ')]);
end;

end.
