unit DRagLint.V312.TypedSql;

{ drag-lint 2.12, lane SQL312, rule typed-text-in-sql-literal (security, CWE-89): the text of an edit control stands between quotes that
  the program writes into an SQL or filter text. A name with an apostrophe (O'Brien) ends the literal there: the statement fails, without
  any attack. DRagLint.V312.QuotedSlots finds the value between the quotes, DRagLint.V312.TypedText asks whether a user typed it; this
  unit asks where the text goes. One finding for each statement of the program, at the start of its text.
  Needs the parsed unit and its form file, no index: it works for a single file and for a Delphi 5 project. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

const
  /// <summary>Rule id: typed text between quotes of an SQL or filter text.</summary>
  RULE_TYPED_SQL = 'typed-text-in-sql-literal';

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless.</remarks>
  TV312TypedSqlRules = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks one unit.</summary>
    /// <param name="ACtx">The file; Store and LibStore may be nil.</param>
    /// <returns>The findings in source order; nil when the rule is off or the unit cannot be parsed.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.Core.NameRegEx,
  TreeSitter,
  DRagLint.V151.DFMA.Support,
  DRagLint.V210.Ast,
  DRagLint.V312.QuotedSlots,
  DRagLint.V312.TypedText;

const
  MAX_HOPS = 2;
  { what gets an SQL text: Query1.SQL.Text, UpdateSQL1.ModifySQL, ADODataSet1.CommandText, SQL[1] }
  SQL_TARGET = '(?:^|\.)(?:\w*sql|commandtext|sqltext)(?:\.(?:text|commatext|strings\[.*\]))?(?:\[.*\])?$';
  FILTER_TARGET = '(?:^|\.)(?:filter|serverfilter)$';
  LIST_CALL = '(?:^|\.)\w*sql\.(?:add|append|insert|assign|addstrings|settext|addobject)$';
  OWN_LIST_CALL = '^(\w+)\.(?:add|append|insert|addobject)$';
  RUN_CALL = '(?:^|\.)(?:\w*(?:sql|query)\w*|(?:open|exec|execute|run|select)\w*)$';
  NO_RUN = 'show|log|message|write|trace|debug|memo|lines|print|caption|quotedstr';
  STATEMENT = '^\s*(?:select|insert|update|delete|execute|exec|merge|call|with)\b.*\b(?:from|into|set|values|procedure|where|join)\b|^\s*(?:where|and|or|order\s+by|from|set|values)\b';
  PART_OF_SQL = '\b(?:select|insert|update|delete|where|from|values|set|and|or|having|join)\b';

type
  { where the text goes }
  TGoal = (tgNone, tgSql, tgFilter);

  TTypedSqlCheck = class
  strict private
    FCtx: TV151FileCtx;
    FUnit: TPasUnit;
    FSlots: TQuotedSlots;
    FTyped: TTypedText;
    FRoutine: TPasRoutine;
    FFindings: TList<TLintFinding>;
    function Squeezed(const pNode: TTSNode): string;
    function GoalOfAssign(const pAssign: TTSNode; const pRoutine: TPasRoutine; const pWritten: string; pHops: Integer; out pTarget: string): TGoal;
    function GoalOfCall(const pCall: TTSNode; const pRoutine: TPasRoutine; const pWritten: string; pHops: Integer; out pTarget: string): TGoal;
    function GoalOfName(const pName: string; const pFrom: TTSNode; const pRoutine: TPasRoutine; const pWritten: string; pHops: Integer; out pTarget: string): TGoal;
    function GoalInRoutine(const pName: string; pAfter: Cardinal; const pRoutine: TPasRoutine; const pWritten: string; pHops: Integer; out pTarget: string): TGoal;
    procedure CheckText(const pText, pStatement: TTSNode; pArgument: Boolean);
    procedure Report(const pText: TTSNode; const pSlot: TQuotedSlot; const pOrigin: TTypedOrigin; pMore: Integer; pGoal: TGoal; const pTarget: string);
    function Advice(const pSlot: TQuotedSlot; pGoal: TGoal; const pTarget: string): string;
  public
    constructor Create(const pCtx: TV151FileCtx; const pUnit: TPasUnit);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TTypedSqlCheck.Create(const pCtx: TV151FileCtx; const pUnit: TPasUnit);
begin
  inherited Create;
  FCtx:= pCtx;
  FUnit:= pUnit;
  FSlots:= TQuotedSlots.Create(pUnit);
  FTyped:= TTypedText.Create(pCtx, pUnit);
  FFindings:= TList<TLintFinding>.Create;
end;

destructor TTypedSqlCheck.Destroy;
begin
  FFindings.Free;
  FTyped.Free;
  FSlots.Free;
  inherited;
end;

function TTypedSqlCheck.Squeezed(const pNode: TTSNode): string;
begin
  Result:= LowerCase(TRegEx.Replace(FUnit.Text(pNode), '\s+', ''));
  if Result.StartsWith('self.') then
    Result:= Result.Substring(Length('self.'));
end;

{ ---------- where the text goes ---------- }

function IsOneName(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '^\w+$');
end;

function TTypedSqlCheck.GoalOfAssign(const pAssign: TTSNode; const pRoutine: TPasRoutine; const pWritten: string; pHops: Integer; out pTarget: string): TGoal;
begin
  pTarget:= Squeezed(pAssign.ChildByField(V210_F_LHS));
  var IsVariable: Boolean:= IsOneName(pTarget) and (FTyped.IsLocal(pTarget, pRoutine) or (FUnit.VarIndex(pTarget) >= 0));
  if not IsVariable and TRegEx.IsMatch(pTarget, FILTER_TARGET) then
    Exit(tgFilter);
  if not IsVariable and TRegEx.IsMatch(pTarget, SQL_TARGET) then
    Exit(tgSql);
  { a string list of the routine: List.Text := '..' }
  var Name:= if pTarget.EndsWith('.text') then pTarget.Substring(0, Length(pTarget) - Length('.text')) else pTarget;
  if not IsOneName(Name) or ((Name <> pTarget) and not FTyped.IsLocal(Name, pRoutine)) then
    Exit(tgNone);
  Result:= GoalOfName(Name, pAssign, pRoutine, pWritten, pHops, pTarget);
end;

function TTypedSqlCheck.GoalOfCall(const pCall: TTSNode; const pRoutine: TPasRoutine; const pWritten: string; pHops: Integer; out pTarget: string): TGoal;
begin
  pTarget:= Squeezed(pCall.ChildByField(V210_F_ENTITY));
  if TRegEx.IsMatch(pTarget, LIST_CALL) then
    Exit(tgSql);
  var Own:= TRegEx.Match(pTarget, OWN_LIST_CALL);
  if Own.Success and FTyped.IsLocal(Own.Groups[1].Value, pRoutine) then
    Exit(GoalOfName(Own.Groups[1].Value, pCall, pRoutine, pWritten, pHops, pTarget));
  { a routine that runs a statement, of a library or of the program: only a text that reads as SQL counts }
  if TRegEx.IsMatch(pTarget, RUN_CALL) and not TRegEx.IsMatch(pTarget, NO_RUN) and TRegEx.IsMatch(pWritten, STATEMENT, [roIgnoreCase, roSingleLine]) then
    Exit(tgSql);
  Result:= tgNone;
end;

{ The text is kept in a variable, a field, a string list or the result of a function: where does that go? }
function TTypedSqlCheck.GoalOfName(const pName: string; const pFrom: TTSNode; const pRoutine: TPasRoutine; const pWritten: string; pHops: Integer; out pTarget: string): TGoal;
begin
  Result:= tgNone;
  if pHops >= MAX_HOPS then
    Exit;
  if not SameText(pName, 'Result') and not SameText(pName, pRoutine.Name) then
  begin
    { in a loop the use can stand above; the text is the same }
    Result:= GoalInRoutine(pName, pFrom.EndByte, pRoutine, pWritten, pHops, pTarget);
    if (Result <> tgNone) or FTyped.IsLocal(pName, pRoutine) then
      Exit;
  end;
  var Name:= if SameText(pName, 'Result') then pRoutine.Name else pName;
  for var Routine in FUnit.Routines do
    if not Routine.Body.IsNull and (Routine.Body.StartByte <> pRoutine.Body.StartByte) and not Routine.HasLocal(Name) then
    begin
      Result:= GoalInRoutine(Name, 0, Routine, pWritten, pHops, pTarget);
      if Result <> tgNone then
        Exit;
    end;
end;

function TTypedSqlCheck.GoalInRoutine(const pName: string; pAfter: Cardinal; const pRoutine: TPasRoutine; const pWritten: string; pHops: Integer; out pTarget: string): TGoal;
  { the name stands in the text as a part of its own, not as the argument of another call }
  function Holds(const pNode: TTSNode): Boolean;  // dl:ok too-many-exit-points@b4fc -- SQL312: guard clauses, one per form of the expression
  begin
    var Node:= V210Unwrap(pNode);
    if Node.IsNull then
      Exit(False);
    if IsSum(Node) then
      Exit(Holds(Node.ChildByField(V210_F_LHS)) or Holds(Node.ChildByField(V210_F_RHS)));
    var Text:= Squeezed(Node);
    if Node.NodeType = V210_CALL then
    begin
      if SameText(FUnit.Text(V210Leaf(Node)), pName) then
        Exit(True);
      if MatchText(FUnit.Text(V210Leaf(Node)), ['Trim', 'UpperCase', 'Format', 'PChar', 'string', 'AnsiString', 'StringReplace']) then
        for var Argument in V210Args(Node) do
          if Holds(Argument) then
            Exit(True);
      Exit(False);
    end;
    if Node.NodeType = 'exprBrackets' then
      for var Item in V210Children(Node) do
        if Holds(Item) then
          Exit(True);
    Result:= SameText(Text, pName) or SameText(Text, pName + '.text');
  end;
begin
  Result:= tgNone;
  for var Assign in FTyped.Assigns(pRoutine) do
    if (Assign.StartByte >= pAfter) and Holds(Assign.ChildByField(V210_F_RHS)) and not SameText(Squeezed(Assign.ChildByField(V210_F_LHS)), pName) then
    begin
      Result:= GoalOfAssign(Assign, pRoutine, pWritten, pHops + 1, pTarget);
      if Result <> tgNone then
        Exit;
    end;
  for var Call in FTyped.Calls(pRoutine) do
    if Call.StartByte >= pAfter then
      for var Argument in V210Args(Call) do
        if Holds(Argument) then
        begin
          Result:= GoalOfCall(Call, pRoutine, pWritten, pHops + 1, pTarget);
          if Result <> tgNone then
            Exit;
        end;
end;

{ ---------- the finding ---------- }

{ The way out, for the component the text goes to. }
function TTypedSqlCheck.Advice(const pSlot: TQuotedSlot; pGoal: TGoal; const pTarget: string): string;
begin
  var Value:= FUnit.Text(V210Unwrap(pSlot.Node));
  if pSlot.Before <> '' then
    Value:= QuotedStr(pSlot.Before) + ' + ' + Value;
  if pSlot.After <> '' then
    Value:= Value + ' + ' + QuotedStr(pSlot.After);
  if pGoal = tgFilter then
    Exit(Format('A filter has no parameters: write QuotedStr(%s) in place of the quotes and the value.', [Value]));
  var Name:= if pSlot.Column = '' then 'P1' else UpperCase(pSlot.Column);

  var Receiver:= pTarget.Split(['.'])[0];
  var Class_:= if pTarget.Contains('.') and IsOneName(Receiver) then FTyped.ClassOf(Receiver, FRoutine) else '';
  if (Class_ = '') or not pTarget.Contains('.') then
    Receiver:= 'Query';
  { the name as it is written in the unit }
  var AsWritten:= TRegEx.Match(TEncoding.UTF8.GetString(FUnit.Src), '\b' + Receiver + '\b', [roIgnoreCase]);
  if (Class_ <> '') and AsWritten.Success then
    Receiver:= AsWritten.Value;
  var ByName:= Format('%s.ParamByName(''%s'').AsString := %s', [Receiver, Name, Value]);
  var Ado:= Format('%s.Parameters.ParamByName(''%s'').Value := %s', [Receiver, Name, Value]);
  Result:= Format('Use a parameter: write :%s without quotes in the text, then ', [Name]);
  if StartsText('TADO', Class_) then
    Exit(Result + Ado + ' (ADO).');
  if StartsText('TFD', Class_) then
    Exit(Result + ByName + ' (FireDAC).');
  if SameText(Class_, 'TQuery') then
    Exit(Result + ByName + ' (BDE).');
  Result:= Result + ByName + ' (BDE, FireDAC), or ' + Ado + ' (ADO).';
end;

procedure TTypedSqlCheck.Report(const pText: TTSNode; const pSlot: TQuotedSlot; const pOrigin: TTypedOrigin; pMore: Integer; pGoal: TGoal; const pTarget: string);
begin
  var Finding:= Default(TLintFinding);
  Finding.RuleId:= RULE_TYPED_SQL;
  Finding.Severity:= V210_WARNING;
  Finding.FilePath:= FCtx.Path;
  Finding.StartLine:= NodeLine(pText);
  Finding.StartCol:= NodeCol(FUnit.Path, pText);
  Finding.EndLine:= Integer(pText.EndPoint.Row) + 1;
  Finding.EndCol:= Finding.StartCol;
  Finding.SymbolName:= if FRoutine.OwnerClass = '' then FRoutine.Name else FRoutine.OwnerClass + '.' + FRoutine.Name;
  var What:= 'The text typed into ' + TRegEx.Replace(pOrigin.Source, '^\s*Self\s*\.\s*|\s*\.\s*(?:Lines\s*\.\s*)?\w+\s*$', '', [roIgnoreCase]);
  if pOrigin.Via <> '' then
    What:= What + ' (' + pOrigin.Via + ')';
  if pMore > 0 then
    What:= What + Format(' (and %d more in this text)', [pMore]);
  Finding.Message:= Format('%s stands between quotes of %s: a name with an apostrophe (O''Brien) ends the value there and %s; a text made for it changes %s (CWE-89). %s',
    [What, if pGoal = tgFilter then 'a filter' else 'an SQL text', if pGoal = tgFilter then 'the filter raises an error' else 'the statement fails',
    if pGoal = tgFilter then 'the condition' else 'the statement', Advice(pSlot, pGoal, pTarget)]);
  FFindings.Add(Finding);
end;

procedure TTypedSqlCheck.CheckText(const pText, pStatement: TTSNode; pArgument: Boolean);
begin
  if pText.IsNull or not MatchStr(V210Unwrap(pText).NodeType, [V210_BINARY, V210_CALL]) then
    Exit;
  var First:= Default(TQuotedSlot);
  var Origin:= Default(TTypedOrigin);
  var Count:= 0;
  for var Slot in FSlots.Find(pText) do
  begin
    var Found:= FTyped.OriginOf(Slot.Node, FRoutine);
    if Found.Source = '' then
      Continue;
    Inc(Count);
    if Count > 1 then
      Continue;
    First:= Slot;
    Origin:= Found;
  end;
  if Count = 0 then
    Exit;
  var Target: string;
  var Written:= FSlots.Written;
  var Goal:= if pArgument then GoalOfCall(pStatement, FRoutine, Written, 0, Target) else GoalOfAssign(pStatement, FRoutine, Written, 0, Target);
  { a text kept in a variable of any name: the words have to say that it is SQL when the target is a routine }
  if (Goal = tgSql) and not TRegEx.IsMatch(Written, PART_OF_SQL + '|[=<>]|\blike\b', [roIgnoreCase]) then
    Exit;
  if Goal <> tgNone then
    Report(pText, First, Origin, Count - 1, Goal, Target);
end;

function TTypedSqlCheck.Run: TArray<TLintFinding>;
begin
  for var Routine in FUnit.Routines do
  begin
    if Routine.Body.IsNull then
      Continue;
    FRoutine:= Routine;
    for var Assign in FTyped.Assigns(Routine) do
      CheckText(Assign.ChildByField(V210_F_RHS), Assign, False);
    for var Call in FTyped.Calls(Routine) do
      for var Argument in V210Args(Call) do
        CheckText(Argument, Call, True);
  end;
  Result:= FFindings.ToArray;
end;

class procedure TV312TypedSqlRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_TYPED_SQL, 'security', V210_WARNING, 'The text of an edit control stands between quotes of an SQL or filter text: a name with an apostrophe ' +
    '(O''Brien) breaks the statement, and a text made for it changes the statement; use a parameter, in a filter QuotedStr', False));
end;

class function TV312TypedSqlRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= V210Run(ACtx, RULE_TYPED_SQL, ['sql', 'filter', 'commandtext', 'query'],
    procedure(const pUnit: TV210Unit; const pOut: TList<TLintFinding>)
    begin
      { no quote beside a sum or a %s, no typed text: nothing to look for }
      var Text:= pUnit.Low(pUnit.Root);
      if not TRegEx.IsMatch(Text, '\.\s*(?:\w*text|\w*value)\b|\binput(?:box|query)\b') or not TRegEx.IsMatch(Text, '''''''|"''|''"|"%s|''''%|#39|chr\s*\(') then
        Exit;
      var Unit_:= LoadPas(ACtx.Path);
      if not Unit_.Ok then
        Exit;
      var Check:= TTypedSqlCheck.Create(ACtx, Unit_);
      try
        pOut.AddRange(Check.Run);
      finally
        Check.Free;
      end;
    end);
end;

end.