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

/// <summary>The arguments of a call.</summary>
/// <param name="pText">Source text that starts behind the name of the routine; comments are taken out.</param>
/// <returns>The arguments as written, without blanks around; nil when there is no opening bracket or no closing one.</returns>
function CallArguments(const pText: string): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.RegularExpressions,
  DRagLint.V270.Support,
  DRagLint.V311.FormButtons;

const
  CATEGORY_VISUAL = 'visual';
  HINT = 'hint';
  { a call is not longer than this }
  MOST_LINES = 25;
  SHOWN = 60;
  LINE_ENDS: array[0..4] of string = ('sLineBreak', 'CRLF', 'CR', 'LF', 'NewLine');
  SQL_CALLS = 'SELECT DISTINCT f.path, r.start_line, r.start_col, r.name_text, COALESCE(r.receiver_text, '''') FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind = ''call'' AND LOWER(r.name_text) IN (''messagedlg'', ''messagedlgpos'', ''taskmessagedlg'', ''messagebox'') ' +
    'ORDER BY f.path, r.start_line, r.start_col';
  { the index shortens a long value, so only the place of the constant is taken from it }
  SQL_CONSTANT = 'SELECT d.path, s.start_line FROM refs r JOIN files f ON f.id = r.file_id JOIN symbols s ON s.id = r.symbol_id JOIN files d ON d.id = s.file_id ' +
    'WHERE f.path = :p0 AND r.start_line BETWEEN :p1 AND :p2 AND r.name_text = :p3 COLLATE NOCASE AND s.kind = ''const'' LIMIT 1';

type
  TButton = (buOk, buCancel, buYes, buNo, buOther);
  TButtons = set of TButton;

  TText = record
    { every part is a literal or a constant }
    IsWhole: Boolean;
    { the end is known }
    EndKnown: Boolean;
    Words: string;
  end;

  TMessageCheck = class
  strict private
    FCtx: TV151ProjectCtx;
    FIndex: TIndexReader;
    FFindings: TList<TLintFinding>;
    { the call that is looked at }
    FPath: string;
    FLine: Integer;
    procedure CheckCall(const pPath: string; pLine, pCol: Integer; const pName: string);
    function TextOf(const pExpression: string): TText;
    function ConstantOf(const pName: string; out pText: string): Boolean;
    procedure Report(const pRule, pPath: string; pLine, pCol: Integer; const pMessage: string);
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

{ The end of the literal that starts at pFrom, the place behind its last quote. }
function EndOfLiteral(const pText: string; pFrom: Integer): Integer;
begin
  Result:= pFrom + 1;
  while Result <= Length(pText) do
  begin
    if pText[Result] = '''' then
      if (Result < Length(pText)) and (pText[Result + 1] = '''') then
        Inc(Result)
      else
        Exit(Result + 1);
    Inc(Result);
  end;
end;

{ Comments become blanks; a literal that looks like one stays. }
function WithoutComments(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '(''(?:[^''\r\n]|'''')*'')|\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*', '$1', [roSingleLine]);
end;

function CallArguments(const pText: string): TArray<string>;
begin
  Result:= nil;
  var Text:= WithoutComments(pText);
  var At:= 1;
  while (At <= Length(Text)) and Text[At].IsWhiteSpace do
    Inc(At);
  if (At > Length(Text)) or (Text[At] <> '(') then
    Exit;
  Inc(At);
  var Depth:= 0;
  var Start:= At;
  while At <= Length(Text) do
  begin
    case Text[At] of
      '''':
        begin
          At:= EndOfLiteral(Text, At);
          Continue;
        end;
      '(', '[': Inc(Depth);
      ']': Dec(Depth);
      ')':
        if Depth = 0 then
          Exit(Result + [Copy(Text, Start, At - Start).Trim])
        else
          Dec(Depth);
      ',':
        if Depth = 0 then
        begin
          Result:= Result + [Copy(Text, Start, At - Start).Trim];
          Start:= At + 1;
        end;
    end;
    Inc(At);
  end;
  Result:= nil;
end;

{ The parts of `'a' + B + 'c'` outside brackets. }
function PartsOf(const pExpression: string): TArray<string>;
begin
  Result:= nil;
  var At:= 1;
  var Start:= 1;
  var Depth:= 0;
  while At <= Length(pExpression) do
  begin
    case pExpression[At] of
      '''':
        begin
          At:= EndOfLiteral(pExpression, At);
          Continue;
        end;
      '(', '[': Inc(Depth);
      ')', ']': Dec(Depth);
      '+':
        if Depth = 0 then
        begin
          Result:= Result + [Copy(pExpression, Start, At - Start).Trim];
          Start:= At + 1;
        end;
    end;
    Inc(At);
  end;
  Result:= Result + [Copy(pExpression, Start, MaxInt).Trim];
end;

{ `'Don''t'#13#10'go'` as text; line ends and other control characters are blanks. False when it is more than literals. }
function LiteralOf(const pPart: string; out pText: string): Boolean;
const
  FIRST_PRINTABLE = 32;
begin
  pText:= '';
  Result:= pPart <> '';
  var At:= 1;
  while At <= Length(pPart) do
    if pPart[At] = '''' then
    begin
      var Behind:= EndOfLiteral(pPart, At);
      pText:= pText + Copy(pPart, At + 1, Behind - At - 2).Replace('''''', '''');
      At:= Behind;
    end
    else if pPart[At] = '#' then
    begin
      var Match:= TRegEx.Match(Copy(pPart, At, MaxInt), '^#(\$[0-9A-Fa-f]+|\d+)');
      if not Match.Success then
        Exit(False);
      var Code:= StrToIntDef(Match.Groups[1].Value, 0);
      pText:= pText + (if Code < FIRST_PRINTABLE then ' ' else Char(Code));
      Inc(At, Match.Length);
    end
    else if pPart[At].IsWhiteSpace then
      Inc(At)
    else
      Exit(False);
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
  FFindings:= TList<TLintFinding>.Create;
end;

destructor TMessageCheck.Destroy;
begin
  FFindings.Free;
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

{ The value of the constant the index binds the name to at this call. }
function TMessageCheck.ConstantOf(const pName: string; out pText: string): Boolean;
begin
  pText:= '';
  var Query:= FIndex.Open(SQL_CONSTANT, [FPath, FLine, FLine + MOST_LINES, pName]);
  try
    if Query.Eof then
      Exit(False);
    var Line:= Query.Fields[1].AsInteger;
    var Source:= WithoutComments(FIndex.TextOf(Query.Fields[0].AsString).RawOf(Line, Line + MOST_LINES));
    var Match:= TRegEx.Match(Source, '\b' + pName + '\b[^=;'']*=((?:''(?:[^''\r\n]|'''')*''|[^;''])*);', [roIgnoreCase]);
    Result:= Match.Success;
    if not Result then
      Exit;
    for var Part in PartsOf(Match.Groups[1].Value.Trim) do
    begin
      var Value: string;
      if MatchText(Part, LINE_ENDS) then
        Value:= ' '
      else if not LiteralOf(Part, Value) then
        Exit(False);
      pText:= pText + Value;
    end;
  finally
    Query.Free;
  end;
end;

function TMessageCheck.TextOf(const pExpression: string): TText;
const
  WRAPPED = '^(?:\w+\.)?(PChar|PWideChar|PAnsiChar|string|_|gettext|Translate)\s*\((.*)\)$';
  FORMATTED = '^(?:\w+\.)?Format\s*(\(.*\))$';
begin
  Result:= Default(TText);
  Result.IsWhole:= True;
  for var Part in PartsOf(pExpression) do
  begin
    Result.EndKnown:= True;
    var Literal: string;
    if LiteralOf(Part, Literal) then
    begin
      Result.Words:= Result.Words + Literal;
      Continue;
    end;
    if MatchText(Part, LINE_ENDS) then
    begin
      Result.Words:= Result.Words + ' ';
      Continue;
    end;
    var Match:= TRegEx.Match(Part, WRAPPED, [roIgnoreCase, roSingleLine]);
    var Inner:= '';
    if Match.Success then
      Inner:= Match.Groups[2].Value
    else
    begin
      Match:= TRegEx.Match(Part, FORMATTED, [roIgnoreCase, roSingleLine]);
      if Match.Success then
      begin
        var Arguments:= CallArguments(Match.Groups[1].Value);
        if Arguments <> nil then
          Inner:= Arguments[0];
      end;
    end;
    if Inner <> '' then
    begin
      var Deep:= TextOf(Inner);
      Result.Words:= Result.Words + Deep.Words;
      Result.IsWhole:= Result.IsWhole and Deep.IsWhole;
      Result.EndKnown:= Deep.EndKnown;
    end
    else if TRegEx.IsMatch(Part, '^(?:\w+\.)?\w+$') and ConstantOf(Part.Substring(Part.LastIndexOf('.') + 1), Literal) then
      Result.Words:= Result.Words + Literal
    else
    begin
      { a name or a call: some text the source does not show }
      Result.Words:= Result.Words + '%s';
      Result.IsWhole:= False;
      Result.EndKnown:= False;
    end;
  end;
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

procedure TMessageCheck.CheckCall(const pPath: string; pLine, pCol: Integer; const pName: string);
const
  NAMES_BUTTONS = '\b(?:yes|no|ok|cancel|ja|nein|abbrechen|oui|non)\b';
  FIRST_DEFAULT_ARGUMENT = 4;
begin
  FPath:= pPath;
  FLine:= pLine;
  var Source:= FIndex.TextOf(pPath).RawOf(pLine, pLine + MOST_LINES);
  var At:= Pos(LowerCase(pName), LowerCase(Source), pCol);
  if At = 0 then
    Exit;
  var Arguments:= CallArguments(Copy(Source, At + Length(pName), MaxInt));
  if Arguments = nil then
    Exit;
  var IsWin:= SameText(pName, 'MessageBox');
  var TextAt:= if SameText(pName, 'TaskMessageDlg') or (IsWin and (Length(Arguments) = 4)) then 1 else 0;
  if TextAt > High(Arguments) then
    Exit;
  var Buttons: TButtons;
  var ButtonsAt:= TextAt + 2;
  if not ButtonsOf(pName, Arguments, ButtonsAt, Buttons) then
    Exit;
  var Text:= TextOf(Arguments[TextAt]);
  var Words:= Text.Words.Trim;
  if Words = '' then
    Exit;
  var Shown_:= if Length(Words) > SHOWN then Words.Substring(0, SHOWN) + '...' else Words;
  var IsQuestion: Boolean:= Text.EndKnown and Words.TrimRight([' ', ')', '"', '''']).EndsWith('?');
  if buOther in Buttons then
    Exit;
  if (buYes in Buttons) and (buCancel in Buttons) and not (buNo in Buttons) then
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
    NamesDefault:= Length(Arguments) > 6;
  if IsQuestion and (buYes in Buttons) and not NamesDefault and
    TRegEx.IsMatch(Words, '\b(?:delete|erase|overwrite|discard|purge|wipe|permanently|cannot be undone|can''t be undone|l' + #$00F6 + 'schen|' + #$00FC + 'berschreiben)\b', [roIgnoreCase]) then
    Report(RULE_DESTRUCTIVE, pPath, pLine, pCol, Format('"%s": Enter answers Yes, because the call names no default button. Make No the default.', [Shown_]));
end;

class procedure TV311MessageRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_QUESTION_BUTTONS, CATEGORY_VISUAL, HINT, 'The buttons of a message box do not fit its text: a statement with Yes and No, or Yes' +
    ' and Cancel without No; lint-all only', False));
  ADecls.Add(V151Rule(RULE_OK_CANCEL, CATEGORY_VISUAL, HINT, 'A message box asks a question and offers OK and Cancel instead of Yes and No; lint-all only', False));
  ADecls.Add(V151Rule(RULE_DESTRUCTIVE, CATEGORY_VISUAL, HINT, 'A message box asks before something is deleted or overwritten, and Enter answers Yes; lint-all only', False));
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
