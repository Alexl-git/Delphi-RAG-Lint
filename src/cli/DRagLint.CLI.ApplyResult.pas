unit DRagLint.CLI.ApplyResult;

(* 2.12 IDELOOK312: the answer of a command that changes files under --apply --json: one drag-lint/apply-result/1 document.
    written  {"schema":..,"command":..,"target":..,"applied":true,"edits":n,"files":[..],"exit_code":0}
    refused  {"schema":..,"command":..,"applied":false,"refused":{"code":..,"reason":..},"lines":[..],"exit_code":n}
  A verb that writes prints the first form itself. The second form is written by DRagLint.CLI.JsonGuard for EVERY verb that
  ends with exit code 1 or 2 without a document of its own, from the lines the verb said on stdout and stderr. *)

interface

uses
  System.JSON,
  DRagLint.Refactor.TextEdit;

type
  /// <summary>Why a change was refused.</summary>
  TApplyRefusal = record
    /// <summary>One word: the verb's own refusal code (no-library, no-project, ..), else "refused".</summary>
    Code: string;
    /// <summary>One sentence for a person.</summary>
    Reason: string;
    /// <summary>The two fields as a JSON object.</summary>
    /// <returns>A new object; the caller owns it.</returns>
    function ToJson: TJSONObject;
  end;

  /// <summary>What a verb wrote.</summary>
  TApplyDone = record
    /// <summary>The verb, as typed.</summary>
    Verb: string;
    /// <summary>What was changed: a qualified name, a unit.</summary>
    Target: string;
    /// <summary>The number of edits.</summary>
    Edits: Integer;
    /// <summary>The files the edits are in; a file may be named more than once.</summary>
    Files: TArray<string>;
    /// <summary>The document.</summary>
    /// <returns>The JSON text. applied is False when there was nothing to write (Edits = 0).</returns>
    function ToJson: string;
  end;

/// <summary>Finds the refusal in the lines a verb said.</summary>
/// <param name="pLines">The lines, stdout before stderr.</param>
/// <param name="pExitCode">The exit code, named when no line gives a reason.</param>
/// <returns>The first line that opens with ERROR, REFUSED or FAILED, else the first that says "refused", else the last line
/// that is no note. The code is what stands in brackets behind "refused": refused [no-library], REFUSED (no-project).</returns>
function RefusalOfLines(const pLines: TArray<string>; pExitCode: Integer): TApplyRefusal;

/// <summary>The document of a written change, from its text edits.</summary>
/// <param name="pVerb">The verb, as typed.</param>
/// <param name="pTarget">What was changed.</param>
/// <param name="pEdits">The edits that were written; none = there was nothing to do.</param>
/// <returns>The JSON text (TApplyDone.ToJson).</returns>
function EditsDoneJson(const pVerb, pTarget: string; const pEdits: TArray<TTextEdit>): string;

/// <summary>The document of a refused change.</summary>
/// <param name="pVerb">The verb, as typed.</param>
/// <param name="pRefusal">Why nothing was written.</param>
/// <param name="pLines">Every line the verb said.</param>
/// <param name="pExitCode">The exit code, not 0.</param>
/// <returns>The JSON text.</returns>
function RefusedJson(const pVerb: string; const pRefusal: TApplyRefusal; const pLines: TArray<string>; pExitCode: Integer): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.Core.JsonFile;

const
  SCHEMA_APPLY   = 'drag-lint/apply-result/1';
  CODE_UNNAMED   = 'refused';
  OPENS_REFUSAL  = '^(ERROR|REFUSED|FAILED)\b(\s*\([\w-]+\))?[:\s-]*';
  SAYS_REFUSED   = '\brefus(ed|es)\b';
  NAMES_CODE     = '\brefused\s*[\[(]([\w-]+)[\])]';
  IS_NOTE        = '\bnote:';

function TApplyRefusal.ToJson: TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('code', Code).AddPair('reason', Reason);
end;

function TextList(const pItems: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Item: string in pItems do Result.Add(Item);
end;

function TApplyDone.ToJson: string;
begin
  var Named: TArray<string>:= nil;
  for var FileName: string in Files do
    if not MatchText(FileName, Named) then Named:= Named + [FileName];
  var Doc:= TJSONObject.Create;
  try
    Doc.AddPair('schema', SCHEMA_APPLY).AddPair('command', Verb).AddPair('target', Target);
    Doc.AddPair('applied', TJSONBool.Create(Edits > 0)).AddPair('edits', TJSONNumber.Create(Edits));
    Doc.AddPair('files', TextList(Named)).AddPair('exit_code', TJSONNumber.Create(0));
    Result:= JsonDocText(Doc);
  finally
    Doc.Free;
  end;
end;

function EditsDoneJson(const pVerb, pTarget: string; const pEdits: TArray<TTextEdit>): string;
begin
  var Done: TApplyDone;
  Done.Verb  := pVerb;
  Done.Target:= pTarget;
  Done.Edits := Length(pEdits);
  Done.Files := nil;
  for var Edit: TTextEdit in pEdits do Done.Files:= Done.Files + [Edit.FilePath];
  Result:= Done.ToJson;
end;

{ The first line pPattern fits, '' when none does. }
function FirstLineLike(const pLines: TArray<string>; const pPattern: string): string;
begin
  var Wanted:= TRegEx.Create(pPattern, [roIgnoreCase]);
  var Note:= TRegEx.Create(IS_NOTE, [roIgnoreCase]);
  for var Line: string in pLines do
    if Wanted.IsMatch(Line) and not Note.IsMatch(Line) then Exit(Line);
  Result:= '';
end;

function LastLineOf(const pLines: TArray<string>): string;
begin
  var Note:= TRegEx.Create(IS_NOTE, [roIgnoreCase]);
  for var I:= High(pLines) downto 0 do
    if not Note.IsMatch(pLines[I]) then Exit(pLines[I]);
  Result:= '';
end;

function RefusalOfLines(const pLines: TArray<string>; pExitCode: Integer): TApplyRefusal;
begin
  var Line:= FirstLineLike(pLines, OPENS_REFUSAL);
  if Line = '' then Line:= FirstLineLike(pLines, SAYS_REFUSED);
  if Line = '' then Line:= LastLineOf(pLines);
  if Line = '' then Line:= Format('nothing was written, exit code %d', [pExitCode]);
  var Code:= TRegEx.Match(Line, NAMES_CODE, [roIgnoreCase]);
  Result.Code:= if Code.Success then Code.Groups[1].Value else CODE_UNNAMED;
  Result.Reason:= TRegEx.Replace(Line.Trim, OPENS_REFUSAL, '', [roIgnoreCase]);
end;

function RefusedJson(const pVerb: string; const pRefusal: TApplyRefusal; const pLines: TArray<string>; pExitCode: Integer): string;
begin
  var Doc:= TJSONObject.Create;
  try
    Doc.AddPair('schema', SCHEMA_APPLY).AddPair('command', pVerb).AddPair('applied', TJSONBool.Create(False));
    Doc.AddPair('refused', pRefusal.ToJson).AddPair('lines', TextList(pLines)).AddPair('exit_code', TJSONNumber.Create(pExitCode));
    Result:= JsonDocText(Doc);
  finally
    Doc.Free;
  end;
end;

end.
