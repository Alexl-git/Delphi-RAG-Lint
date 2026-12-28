unit DRagLint.V311.MessageRules;

{ drag-lint 2.11, rules from public UI guidelines, message boxes: msg-question-buttons, msg-ok-cancel-question, msg-destructive-default.

  Sources: https://learn.microsoft.com/en-us/windows/win32/uxguide/win-dialog-box, .../text-ui, .../mess-confirm. That MessageDlg makes Yes
  the default button when the call names none was read in Vcl.Dialogs (CreateMessageDialog); MessageBox takes the first button (Win32).

  One place is reported by one of the three. SILENT when a part of the text or the set of buttons is not known. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

const
  /// <summary>Rule id: buttons that do not fit the text.</summary>
  RULE_QUESTION_BUTTONS = 'msg-question-buttons';
  /// <summary>Rule id: a question with OK and Cancel.</summary>
  RULE_OK_CANCEL = 'msg-ok-cancel-question';
  /// <summary>Rule id: Enter confirms a deletion.</summary>
  RULE_DESTRUCTIVE = 'msg-destructive-default';

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. Texts in constants and resource strings of other units are looked up, so the rules run in lint-all only.</remarks>
  TV311MessageRules = class
  public
    /// <summary>Declares the rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks the message calls of a project.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>One finding per call.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.V270.Support,
  DRagLint.V311.MessageText; // dl:unit DRagLint.V311.MessageText accepted -- the rules read the calls that this unit cuts out of the source

const
  CATEGORY_VISUAL = 'visual';
  HINT = 'hint';
  SHOWN = 60;
  SQL_CALLS = 'SELECT DISTINCT f.path, r.start_line, r.start_col, r.name_text, COALESCE(r.receiver_text, '''') FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind = ''call'' AND LOWER(r.name_text) IN (''messagedlg'', ''messagedlgpos'', ''taskmessagedlg'', ''messagebox'') ' +
    'ORDER BY f.path, r.start_line, r.start_col';

type
  TButton = (buOk, buCancel, buYes, buNo, buOther);
  TButtons = set of TButton;

  TMessageCheck = class
  strict private
    FCtx: TV151ProjectCtx;
    FIndex: TIndexReader;
    FFindings: TList<TLintFinding>;
    FTexts: TMessageText;
    procedure CheckCall(const pPath: string; pLine, pCol: Integer; const pName: string);
    procedure Report(const pRule, pPath: string; pLine, pCol: Integer; const pMessage: string);
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

function ButtonsOf(const pName: string; const pArguments: TArray<string>; pAt: Integer; out pButtons: TButtons): Boolean;
type
  TWord = record
    Name: string;
    Buttons: TButtons;
  end;
const
  VCL_WORDS: array[0..7] of TWord = ((Name: 'mbyes'; Buttons: [buYes]), (Name: 'mbno'; Buttons: [buNo]), (Name: 'mbok'; Buttons: [buOk]),
    (Name: 'mbcancel'; Buttons: [buCancel]), (Name: 'mbyesno'; Buttons: [buYes, buNo]), (Name: 'mbyesnocancel'; Buttons: [buYes, buNo, buCancel]),
    (Name: 'mbokcancel'; Buttons: [buOk, buCancel]), (Name: 'mbhelp'; Buttons: []));
  WIN_WORDS: array[0..5] of TWord = ((Name: 'mb_yesno'; Buttons: [buYes, buNo]), (Name: 'mb_yesnocancel'; Buttons: [buYes, buNo, buCancel]),
    (Name: 'mb_okcancel'; Buttons: [buOk, buCancel]), (Name: 'mb_ok'; Buttons: [buOk]), (Name: 'mb_retrycancel'; Buttons: [buOther]),
    (Name: 'mb_abortretryignore'; Buttons: [buOther]));
begin
  pButtons:= [];
  if pAt > High(pArguments) then
    Exit(False);
  var IsWin:= SameText(pName, 'MessageBox');
  for var Word in WordsOf(pArguments[pAt]) do
  begin
    var Known:= False;
    if IsWin then
    begin
      for var Row in WIN_WORDS do
        if SameText(Row.Name, Word) then
        begin
          pButtons:= pButtons + Row.Buttons;
          Known:= True;
        end;
      Known:= Known or StartsText('MB_', Word) or MatchText(Word, ['or', 'Windows', 'Winapi']);
    end
    else
    begin
      for var Row in VCL_WORDS do
        if SameText(Row.Name, Word) then
        begin
          pButtons:= pButtons + Row.Buttons;
          Known:= True;
        end;
      if StartsText('mb', Word) and not Known then
      begin
        Include(pButtons, buOther);
        Known:= True;
      end;
      Known:= Known or MatchText(Word, ['TMsgDlgBtn', 'Dialogs', 'Vcl']);
    end;
    if not Known then
      Exit(False);
  end;
  { MB_ICONINFORMATION alone is a box with OK }
  if IsWin and (pButtons = []) and ContainsText(pArguments[pAt], 'MB_') then
    pButtons:= [buOk];
  Result:= pButtons <> [];
end;

{ ---------- the check ---------- }

constructor TMessageCheck.Create(const pCtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx:= pCtx;
  FIndex:= TIndexReader.Create(pCtx.Store);
  FTexts:= TMessageText.Create(FIndex);
  FFindings:= TList<TLintFinding>.Create;
end;

destructor TMessageCheck.Destroy;
begin
  FFindings.Free;
  FTexts.Free;
  FIndex.Free;
  inherited;
end;

function TMessageCheck.Run: TArray<TLintFinding>;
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

procedure TMessageCheck.Report(const pRule, pPath: string; pLine, pCol: Integer; const pMessage: string);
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

procedure TMessageCheck.CheckCall(const pPath: string; pLine, pCol: Integer; const pName: string);  // dl:ok too-many-exit-points@452e -- REVIEWED 2026-12-27 UIRULES311: guards first, then one rule per call at most
const
  { a report of what went wrong, with a question behind it }
  REPORTS = '\b(?:could not|cannot|can''t|unable to|failed to|error)\s+(?:be\s+)?(?:delet|eras|overwrit|discard|purg|wip)';
  NAMES_BUTTONS = '\b(?:yes|no|ok|cancel|ja|nein|abbrechen|oui|non)\b';
  { arguments of the Windows function MessageBox, which starts with the window }
  WINDOWS_ARGUMENTS = 4;
  { how far the named default button is behind the text; with MessageDlgPos behind X, Y and the help file }
  FIRST_DEFAULT_ARGUMENT = 4;
  MESSAGE_DLG_POS_ARGUMENTS = 6;
begin
  var Source:= FIndex.TextOf(pPath).RawOf(pLine, pLine + CALL_LINES);
  var At:= Pos(LowerCase(pName), LowerCase(Source), pCol);
  if At = 0 then
    Exit;
  var Arguments:= CallArguments(Copy(Source, At + Length(pName), MaxInt));
  if Arguments = nil then
    Exit;
  var IsWin:= SameText(pName, 'MessageBox');
  var TextAt:= if SameText(pName, 'TaskMessageDlg') or (IsWin and (Length(Arguments) = WINDOWS_ARGUMENTS)) then 1 else 0;
  if TextAt > High(Arguments) then
    Exit;
  var Buttons: TButtons;
  var ButtonsAt:= TextAt + 2;
  if not ButtonsOf(pName, Arguments, ButtonsAt, Buttons) then
    Exit;
  var Text:= FTexts.TextOf(pPath, pLine, Arguments[TextAt]);
  var Words:= Text.Words.Trim;
  if Words = '' then
    Exit;
  var Shown_:= if Length(Words) > SHOWN then Words.Substring(0, SHOWN) + '...' else Words;
  var IsQuestion: Boolean:= Text.EndKnown and Words.TrimRight([' ', ')', '"', '''']).EndsWith('?');
  if buOther in Buttons then
    Exit;
  if (buYes in Buttons) and (buCancel in Buttons) and not (buNo in Buttons) then  // dl:ok nonminimal-bool@1652 -- REVIEWED 2026-12-27 UIRULES311: reads like the message
  begin
    Report(RULE_QUESTION_BUTTONS, pPath, pLine, pCol, Format('"%s": a box with Yes and Cancel has no button for No.', [Shown_]));
    Exit;
  end;
  if IsQuestion and (Buttons = [buOk, buCancel]) then
  begin
    Report(RULE_OK_CANCEL, pPath, pLine, pCol, Format('"%s" is a question for Yes or No, and the buttons are OK and Cancel.', [Shown_]));
    Exit;
  end;
  if (buYes in Buttons) and Text.IsWhole and not Words.Contains('?') and not TRegEx.IsMatch(Words, NAMES_BUTTONS, [roIgnoreCase]) then
  begin
    Report(RULE_QUESTION_BUTTONS, pPath, pLine, pCol, Format('"%s" is no question, and the buttons are Yes and No: ask what Yes does.', [Shown_]));
    Exit;
  end;
  var NamesDefault: Boolean:= if IsWin then ContainsText(Arguments[ButtonsAt], 'MB_DEFBUTTON') else Length(Arguments) > TextAt + FIRST_DEFAULT_ARGUMENT;
  if SameText(pName, 'MessageDlgPos') then
    NamesDefault:= Length(Arguments) > MESSAGE_DLG_POS_ARGUMENTS;
  if IsQuestion and (buYes in Buttons) and not NamesDefault and not TRegEx.IsMatch(Words, REPORTS, [roIgnoreCase]) and
    TRegEx.IsMatch(Words, '\b(?:delete|erase|overwrite|discard|purge|wipe|permanently|cannot be undone|can''t be undone|l' + #$00F6 + 'schen|' + #$00FC + 'berschreiben)\b', [roIgnoreCase]) then
    Report(RULE_DESTRUCTIVE, pPath, pLine, pCol, Format('"%s": Enter answers Yes, because the call names no default button. Make No the default.', [Shown_]));
end;

class procedure TV311MessageRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_QUESTION_BUTTONS, CATEGORY_VISUAL, HINT, 'The buttons of a message box do not fit its text: a statement with Yes and No, or Yes' +
    ' and Cancel without No; lint-all only', False));
  ADecls.Add(V151Rule(RULE_OK_CANCEL, CATEGORY_VISUAL, HINT, 'A message box asks a question and offers OK and Cancel instead of Yes and No; lint-all only', True));
  ADecls.Add(V151Rule(RULE_DESTRUCTIVE, CATEGORY_VISUAL, HINT, 'A message box asks before something is deleted or overwritten, and Enter answers Yes; lint-all only', True));
end;

class function TV311MessageRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.Store = nil) or not (ACtx.Wants(RULE_QUESTION_BUTTONS) or ACtx.Wants(RULE_OK_CANCEL) or ACtx.Wants(RULE_DESTRUCTIVE)) then
    Exit;
  var Check:= TMessageCheck.Create(ACtx);
  try
    Result:= Check.Run;
  finally
    Check.Free;
  end;
end;

end.
