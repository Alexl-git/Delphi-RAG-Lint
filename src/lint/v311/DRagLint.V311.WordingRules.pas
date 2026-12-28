unit DRagLint.V311.WordingRules;

{ drag-lint 2.11, rules from public UI guidelines, message boxes: msg-wording, msg-icon.

  Sources: https://learn.microsoft.com/en-us/windows/win32/uxguide/mess-error, .../vis-std-icons, .../text-ui.

  The buttons of a box are the matter of DRagLint.V311.MessageRules. SILENT when the text or the icon is not known. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

const
  /// <summary>Rule id: a text that shouts or threatens.</summary>
  RULE_WORDING = 'msg-wording';
  /// <summary>Rule id: the icon says something else than the text.</summary>
  RULE_ICON = 'msg-icon';

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. Texts in constants and resource strings of other units are looked up, so the rules run in lint-all only.</remarks>
  TV311WordingRules = class
  public
    /// <summary>Declares the rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks the message calls of a project.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>At most one finding of each rule per call.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.V270.Support,
  DRagLint.V311.MessageText;  // dl:unit DRagLint.V311.MessageText accepted -- how many lines a call can take belongs to the unit that reads the call

const
  CATEGORY_VISUAL = 'visual';
  HINT = 'hint';
  SHOWN = 60;
  SQL_CALLS = 'SELECT DISTINCT f.path, r.start_line, r.start_col, r.name_text FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind = ''call'' AND r.name_text COLLATE NOCASE IN (''MessageDlg'', ''MessageDlgPos'', ''TaskMessageDlg'', ''MessageBox'', ''ShowMessage'', ''ShowMessageFmt'') ' +
    'ORDER BY f.path, r.start_line, r.start_col';

type
  { inOther: no icon, or an expression that cannot be read }
  TIcon = (inOther, inInformation, inWarning, inError, inQuestion);

  TWordingCheck = class
  strict private
    FCtx: TV151ProjectCtx;
    FIndex: TIndexReader;
    FTexts: TMessageText;
    FFindings: TList<TLintFinding>;
    procedure CheckCall(const pPath: string; pLine, pCol: Integer; const pName: string);
    procedure CheckWords(const pPath: string; pLine, pCol: Integer; const pWords: string);
    procedure CheckIcon(const pPath: string; pLine, pCol: Integer; const pWords: string; pIcon: TIcon; pOnlyOk: Boolean);
    procedure Report(const pRule, pPath: string; pLine, pCol: Integer; const pMessage: string);
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TWordingCheck.Create(const pCtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx:= pCtx;
  FIndex:= TIndexReader.Create(pCtx.Store);
  FTexts:= TMessageText.Create(FIndex);
  FFindings:= TList<TLintFinding>.Create;
end;

destructor TWordingCheck.Destroy;
begin
  FFindings.Free;
  FTexts.Free;
  FIndex.Free;
  inherited;
end;

function TWordingCheck.Run: TArray<TLintFinding>;
begin
  if FIndex.Ready then
  begin
    var Query:= FIndex.Open(SQL_CALLS, []);
    try
      while not Query.Eof do
      begin
        CheckCall(Query.Fields[0].AsString, Query.Fields[1].AsInteger, Query.Fields[2].AsInteger, Query.Fields[3].AsString);
        Query.Next;
      end;
    finally
      Query.Free;
    end;
  end;
  Result:= FFindings.ToArray;
end;

function IconOf(const pArgument: string): TIcon;
type
  TRow = record
    Words: string;
    Icon: TIcon;
  end;
const
  ROWS: array[0..3] of TRow = (
    (Words: '\b(?:mtInformation|MB_ICONINFORMATION|MB_ICONASTERISK)\b'; Icon: inInformation),
    (Words: '\b(?:mtWarning|MB_ICONWARNING|MB_ICONEXCLAMATION)\b'; Icon: inWarning),
    (Words: '\b(?:mtError|MB_ICONERROR|MB_ICONSTOP|MB_ICONHAND)\b'; Icon: inError),
    (Words: '\b(?:mtConfirmation|MB_ICONQUESTION)\b'; Icon: inQuestion));
begin
  Result:= inOther;
  for var Row in ROWS do
    if TRegEx.IsMatch(pArgument, Row.Words, [roIgnoreCase]) then
      if Result = inOther then
        Result:= Row.Icon
      else
        Exit(inOther);
end;

procedure TWordingCheck.CheckCall(const pPath: string; pLine, pCol: Integer; const pName: string);
const
  ONLY_OK = '^\s*(?:\[\s*(?:TMsgDlgBtn\s*\.\s*)?mbOK\s*\]|(?:TMsgDlgBtns\s*\.\s*)?mbOK)\s*$';
  FOUR = 4;
begin
  var Source:= FIndex.TextOf(pPath).RawOf(pLine, pLine + CALL_LINES);
  var At:= Pos(LowerCase(pName), LowerCase(Source), pCol);
  if At = 0 then
    Exit;
  var Arguments:= CallArguments(Copy(Source, At + Length(pName), MaxInt));
  if Arguments = nil then
    Exit;
  var IsWin:= SameText(pName, 'MessageBox');
  var TextAt:= if SameText(pName, 'TaskMessageDlg') or (IsWin and (Length(Arguments) = FOUR)) then 1 else 0;
  if TextAt > High(Arguments) then
    Exit;
  var Words:= FTexts.TextOf(pPath, pLine, Arguments[TextAt]).Words.Trim;
  if not TRegEx.IsMatch(Words.Replace('%s', ''), '[A-Za-z]{3}') then
    Exit;
  CheckWords(pPath, pLine, pCol, Words);
  var IconAt:= TextAt + (if IsWin then 2 else 1);
  if StartsText('ShowMessage', pName) or (IconAt > High(Arguments)) then
    Exit;
  var OnlyOk: Boolean:= if IsWin then not ContainsText(Arguments[IconAt], 'CANCEL') and not ContainsText(Arguments[IconAt], 'YESNO') and
    not ContainsText(Arguments[IconAt], 'RETRY') else (IconAt < High(Arguments)) and TRegEx.IsMatch(Arguments[IconAt + 1], ONLY_OK, [roIgnoreCase]);
  CheckIcon(pPath, pLine, pCol, Words, IconOf(Arguments[IconAt]), OnlyOk);
end;

function Short(const pText: string): string;
begin
  Result:= if Length(pText) > SHOWN then pText.Substring(0, SHOWN) + '...' else pText;
end;

procedure TWordingCheck.CheckWords(const pPath: string; pLine, pCol: Integer; const pWords: string);
begin
  var Match:= TRegEx.Match(pWords, '\b(?:illegal|fatal|catastrophic|abort(?:ed|ing)?)\b', [roIgnoreCase]);
  if Match.Success then
  begin
    Report(RULE_WORDING, pPath, pLine, pCol, Format('"%s": the word "%s" frightens the user and does not say what is wrong.', [Short(pWords), Match.Value]));
    Exit;
  end;
  Match:= TRegEx.Match(pWords, '(?<![\w%])(?:WARNING|ERROR|ATTENTION|CAUTION|IMPORTANT)(?!\w)|(?<![\w%])[A-Z]{3,}(?:[ ,]+[A-Z]{2,}){2,}(?!\w)');
  if Match.Success then
  begin
    Report(RULE_WORDING, pPath, pLine, pCol, Format('"%s": "%s" in capital letters shouts at the user.', [Short(pWords), Match.Value]));
    Exit;
  end;
  if TRegEx.IsMatch(pWords, '!\s*!') then
    Report(RULE_WORDING, pPath, pLine, pCol, Format('"%s": several exclamation marks shout at the user.', [Short(pWords)]));
end;

procedure TWordingCheck.CheckIcon(const pPath: string; pLine, pCol: Integer; const pWords: string; pIcon: TIcon; pOnlyOk: Boolean);
const
  FAILED = '^(?:an? |the )?(?:\w+ )?error\b|\bfailed\b|\bcould(?: not|n''t)\b|\bunable to\b|\bcan(?:not|''t| not) (?:open|read|write|load|save|create|find|connect|delete|access|start|run)\b';
  WENT_WELL = '\bsuccess(?:ful|fully)?\b|\bcompleted?\b|\bfinished\b|\bdone\b';
begin
  var IsQuestion:= pWords.Contains('?');
  var Failed_:= TRegEx.IsMatch(pWords, FAILED, [roIgnoreCase]);
  if (pIcon = inInformation) and Failed_ and not IsQuestion then
    Report(RULE_ICON, pPath, pLine, pCol, Format('"%s" reports a failure with the icon for information.', [Short(pWords)]))
  else if (pIcon in [inError, inWarning]) and not Failed_ and TRegEx.IsMatch(pWords, WENT_WELL, [roIgnoreCase]) and not IsQuestion and
    not TRegEx.IsMatch(pWords, '\bnot\b|n''t\b|\bun\w+|\bno\b|\berror|\bmust\b|\bbefore\b|\bwithout\b', [roIgnoreCase]) then
    Report(RULE_ICON, pPath, pLine, pCol, Format('"%s" reports a success with the icon for %s.', [Short(pWords), if pIcon = inError then 'an error' else 'a warning']))
  else if (pIcon = inQuestion) and pOnlyOk and not IsQuestion then
    Report(RULE_ICON, pPath, pLine, pCol, Format('"%s" is no question and has the icon for one; the only button is OK.', [Short(pWords)]));
end;

procedure TWordingCheck.Report(const pRule, pPath: string; pLine, pCol: Integer; const pMessage: string);
begin
  if not FCtx.Wants(pRule) then
    Exit;
  var Finding:= Default(TLintFinding);
  Finding.RuleId:= pRule;
  Finding.Severity:= HINT;
  Finding.FilePath:= pPath;
  Finding.StartLine:= pLine;
  Finding.StartCol:= pCol;
  Finding.EndLine:= pLine;
  Finding.EndCol:= pCol;
  Finding.Message:= pMessage;
  FFindings.Add(Finding);
end;

class procedure TV311WordingRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_WORDING, CATEGORY_VISUAL, HINT, 'A message shouts (capital letters, several exclamation marks) or frightens (illegal, fatal, abort); lint-all only', False));
  ADecls.Add(V151Rule(RULE_ICON, CATEGORY_VISUAL, HINT, 'The icon of a message box contradicts its text: a failure with the icon for information, a success as an error; lint-all only', False));
end;

class function TV311WordingRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.Store = nil) or not (ACtx.Wants(RULE_WORDING) or ACtx.Wants(RULE_ICON)) then
    Exit;
  var Check:= TWordingCheck.Create(ACtx);
  try
    Result:= Check.Run;
  finally
    Check.Free;
  end;
end;

end.