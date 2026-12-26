unit DRagLint.V290.ProofShapes;

{ Three shapes that one unit alone proves:
    function-body-omits-result-type    -- `function TFoo.Bar;` above the body: the reader has to look up what comes back
    local-string-set-empty-at-start    -- `S := '';` before anything else: the compiler has set S to '' already
    local-used-only-in-nested-routine  -- a variable of the outer routine that one nested routine alone uses

  The last one is silent where the variable carries a value from one call of the nested routine to the next: only a nested routine whose own
  statements set the variable before they read it can own it. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: the head of a function body does not name the result type.</summary>
  RULE_NO_RESULT_TYPE = 'function-body-omits-result-type';
  /// <summary>Rule id: a local string gets '' as the first action of its routine.</summary>
  RULE_EMPTY_AT_START = 'local-string-set-empty-at-start';
  /// <summary>Rule id: a local variable that one nested routine alone uses.</summary>
  RULE_NESTED_ONLY = 'local-used-only-in-nested-routine';

/// <summary>Finds function bodies whose head leaves the result type out.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per body, on its name. Silent for operators and for a head with a compiler directive inside.</returns>
function CheckNoResultType(AUnit: TBugShapeUnit): TArray<TLintFinding>;

/// <summary>Finds local strings that get '' before the routine does anything else.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per assignment. Only variables of the var section of the same routine whose type is string, AnsiString,
/// UnicodeString, UTF8String or RawByteString; Result, parameters, absolute variables and variables of an outer routine are left out.</returns>
function CheckEmptyAtStart(AUnit: TBugShapeUnit): TArray<TLintFinding>;

/// <summary>Finds local variables that only one nested routine uses.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per variable, on its declaration. Silent when the nested routine reads the variable before it sets it, when it calls
/// itself, and when the outer routine holds a with statement or a compiler directive.</returns>
function CheckNestedOnly(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  F_HEADER = 'header';
  F_NAME   = 'name';
  N_HEAD    = 'declProc';
  N_VARS    = 'declVars';
  N_VAR     = 'declVar';
  N_ARGS    = 'declArgs';
  N_TEXT    = 'literalString';
  N_FOR     = 'for';
  N_COMMENT = 'comment';
  N_ATTRIBUTE = 'procAttribute';
  K_FUNCTION = 'kFunction';
  K_BEGIN    = 'kBegin';
  EMPTY_TEXT = '''''';
  WORD_ABSOLUTE = 'absolute';
  LONG_STRINGS: array[0..4] of string = ('string', 'ansistring', 'unicodestring', 'utf8string', 'rawbytestring');
  CONSTANTS: array[0..4] of string = (N_TEXT, 'literalNumber', 'kNil', 'kTrue', 'kFalse');
  MSG_RESULT = 'The body of %s does not say what the function returns: repeat the result type of the declaration here';
  MSG_EMPTY = '%s is '''' already when the routine starts: the compiler initialises local strings. Delete the line';
  MSG_NESTED = 'Only the nested routine %1:s uses %0:s, and it sets %0:s before it reads it: declare %0:s in %1:s';

{ Every node of one type under ANode, in source order. }
function NodesUnder(const ANode: TTSNode; const AType: string): TArray<TTSNode>;
begin
  var LFound: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(ANode, AType, LFound);
    Result:= LFound.ToArray;
  finally
    LFound.Free;
  end;
end;

{ ---- function-body-omits-result-type ---- }

{ The text of a routine head behind its name and parameters, up to the first directive. }
function TailOfHead(AUnit: TBugShapeUnit; const AHead: TTSNode): string;
begin
  Result:= '';
  var LBehind: Boolean:= False;
  for var I: Integer:= 0 to Integer(AHead.NamedChildCount) - 1 do
  begin
    var LPart: TTSNode:= AHead.NamedChild(I);
    if LPart.NodeType = N_ATTRIBUTE then Exit;
    if LBehind and (LPart.NodeType <> N_COMMENT) then Result:= Result + AUnit.Text(LPart);
    if (LPart.NodeType = N_ARGS) or V210Same(LPart, AHead.ChildByField(F_NAME)) then
    begin
      LBehind:= True;
      Result:= '';
    end;
  end;
end;

function CheckNoResultType(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LRoutine: TTSNode in AUnit.Nodes(V210_ROUTINE) do
  begin
    var LHead: TTSNode:= LRoutine.ChildByField(F_HEADER);
    if LHead.IsNull or ShapeChild(LHead, K_FUNCTION).IsNull or LRoutine.ChildByField(V210_F_BODY).IsNull then Continue;
    var LName: TTSNode:= LHead.ChildByField(F_NAME);
    if LName.IsNull or (TailOfHead(AUnit, LHead) <> '') or AUnit.HasDirective(LHead) then Continue;
    Result:= Result + [AUnit.Finding(RULE_NO_RESULT_TYPE, LName, Format(MSG_RESULT, [AUnit.Text(LName)]))];
  end;
end;

{ ---- the variables a routine declares itself ---- }

type
  TLocalVar = record
    Name: TTSNode;
    TypeText: string;
  end;

{ The variables of the var sections of ARoutine, without those of its nested routines and without absolute ones. }
function VariablesOf(AUnit: TBugShapeUnit; const ARoutine: TTSNode): TArray<TLocalVar>;
begin
  Result:= nil;
  for var I: Integer:= 0 to Integer(ARoutine.NamedChildCount) - 1 do
  begin
    if ARoutine.NamedChild(I).NodeType <> N_VARS then Continue;
    for var LDecl: TTSNode in NodesUnder(ARoutine.NamedChild(I), N_VAR) do
    begin
      if ContainsText(AUnit.Text(LDecl), WORD_ABSOLUTE) then Continue;
      var LVar: TLocalVar;
      LVar.TypeText:= AUnit.Key(ShapeChild(LDecl, 'type'));
      for var K: Integer:= 0 to Integer(LDecl.NamedChildCount) - 1 do
        if LDecl.NamedChild(K).NodeType = V210_IDENT then
        begin
          LVar.Name:= LDecl.NamedChild(K);
          Result:= Result + [LVar];
        end;
    end;
  end;
end;

{ ---- local-string-set-empty-at-start ---- }

function CheckEmptyAtStart(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  var LStrings: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var LRoutine: TTSNode in AUnit.Nodes(V210_ROUTINE) do
    begin
      var LBody: TTSNode:= LRoutine.ChildByField(V210_F_BODY);
      if LBody.IsNull then Continue;
      LStrings.Clear;
      for var LVar: TLocalVar in VariablesOf(AUnit, LRoutine) do
        if MatchStr(LVar.TypeText, LONG_STRINGS) then LStrings.AddOrSetValue(AUnit.Key(LVar.Name), True);
      if LStrings.Count = 0 then Continue;
      for var I: Integer:= 0 to Integer(LBody.NamedChildCount) - 1 do
      begin
        var LNode: TTSNode:= LBody.NamedChild(I);
        if (LNode.NodeType = K_BEGIN) or (LNode.NodeType = N_COMMENT) then Continue;
        { The run of plain assignments of constants at the start; anything else may have used the variable. }
        if (LNode.NodeType <> V210_ASSIGN) or (LNode.ChildByField(V210_F_LHS).NodeType <> V210_IDENT) or
          not MatchStr(LNode.ChildByField(V210_F_RHS).NodeType, CONSTANTS) then Break;
        var LName: string:= AUnit.Key(LNode.ChildByField(V210_F_LHS));
        if LStrings.ContainsKey(LName) and (AUnit.Text(LNode.ChildByField(V210_F_RHS)) = EMPTY_TEXT) and not AUnit.HasDirective(LBody) then
          Result:= Result + [AUnit.Finding(RULE_EMPTY_AT_START, LNode, Format(MSG_EMPTY, [AUnit.Text(LNode.ChildByField(V210_F_LHS))]))];
        LStrings.Remove(LName);  // a second assignment is another story
      end;
    end;
  finally
    LStrings.Free;
  end;
end;

{ ---- local-used-only-in-nested-routine ---- }

{ AIdent is the name of a variable, not the member of another object. }
function IsPlainUse(const AIdent: TTSNode): Boolean;
begin
  var LParent: TTSNode:= AIdent.Parent;
  Result:= not ((LParent.NodeType = V210_DOT) and V210Same(LParent.ChildByField(V210_F_RHS), AIdent)) and (LParent.NodeType <> 'typeref');
end;

{ The routine nested directly in AOuter that holds ANode; a null node for the code of AOuter itself. }
function NestedRoutineOf(const ANode, AOuter: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LNode: TTSNode:= ANode.Parent;
  while not (LNode.IsNull or V210Same(LNode, AOuter)) do
  begin
    if LNode.NodeType = V210_ROUTINE then Result:= LNode;
    LNode:= LNode.Parent;
  end;
end;

{ A statement of the body of ANested sets the variable in AFirst, its first use, and does so on every call. }
function SetsFirst(AUnit: TBugShapeUnit; const ANested, AFirst: TTSNode): Boolean;
begin
  var LBody: TTSNode:= ANested.ChildByField(V210_F_BODY);
  var LStatement: TTSNode:= AFirst.Parent;
  if LBody.IsNull or not V210Same(LStatement.Parent, LBody) then Exit(False);
  var LName: string:= AUnit.Key(AFirst);
  if LStatement.NodeType = V210_ASSIGN then
    Exit(V210Same(LStatement.ChildByField(V210_F_LHS), AFirst) and not AUnit.Mentions(LStatement.ChildByField(V210_F_RHS), LName));
  Result:= False;
end;

{ `for I := ..` directly in the body: the counter is set by the loop. The tree holds the start assignment as a child of the loop. }
function CountsWithIt(AUnit: TBugShapeUnit; const ANested, AFirst: TTSNode): Boolean;
begin
  var LBody: TTSNode:= ANested.ChildByField(V210_F_BODY);
  var LLoop: TTSNode:= AFirst.Parent;
  if (not LLoop.IsNull) and (LLoop.NodeType = V210_ASSIGN) then
  begin
    if AUnit.Mentions(LLoop.ChildByField(V210_F_RHS), AUnit.Key(AFirst)) or not V210Same(LLoop.ChildByField(V210_F_LHS), AFirst) then Exit(False);
    LLoop:= LLoop.Parent;
  end;
  Result:= (not LLoop.IsNull) and (LLoop.NodeType = N_FOR) and V210Same(LLoop.Parent, LBody);
end;

{ The name is declared again inside a nested routine: its uses there mean that one. }
function IsDeclaredAgain(AUnit: TBugShapeUnit; const AOuter, AName: TTSNode): Boolean;
begin
  Result:= False;
  for var LIdent: TTSNode in NodesUnder(AOuter, V210_IDENT) do
    if not V210Same(LIdent, AName) and MatchStr(LIdent.Parent.NodeType, [N_VAR, 'declArg', 'declConst', N_HEAD, 'varDef', 'varAssignDef']) and
      (AUnit.Key(LIdent) = AUnit.Key(AName)) then Exit(True);
end;

{ The nested routine that owns the variable; a null node when there is none. }
function OwnerOf(AUnit: TBugShapeUnit; const AOuter, AName: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LFirst: TTSNode:= Default(TTSNode);
  for var LIdent: TTSNode in NodesUnder(AOuter, V210_IDENT) do
  begin
    if V210Same(LIdent, AName) or (AUnit.Key(LIdent) <> AUnit.Key(AName)) or not IsPlainUse(LIdent) then Continue;
    var LNested: TTSNode:= NestedRoutineOf(LIdent, AOuter);
    if LNested.IsNull or not (Result.IsNull or V210Same(Result, LNested)) then Exit(Default(TTSNode));
    if Result.IsNull then LFirst:= LIdent;
    Result:= LNested;
  end;
  if Result.IsNull then Exit;
  var LOwnName: string:= AUnit.Key(Result.ChildByField(F_HEADER).ChildByField(F_NAME));
  if not (SetsFirst(AUnit, Result, LFirst) or CountsWithIt(AUnit, Result, LFirst)) or AUnit.Mentions(Result.ChildByField(V210_F_BODY), LOwnName) or
    IsDeclaredAgain(AUnit, AOuter, AName) then Result:= Default(TTSNode);
end;

function CheckNestedOnly(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LOuter: TTSNode in AUnit.Nodes(V210_ROUTINE) do
  begin
    if ShapeChild(LOuter, V210_ROUTINE).IsNull or (Length(NodesUnder(LOuter, 'with')) > 0) or AUnit.HasDirective(LOuter) then Continue;
    for var LVar: TLocalVar in VariablesOf(AUnit, LOuter) do
    begin
      var LOwner: TTSNode:= OwnerOf(AUnit, LOuter, LVar.Name);
      if not LOwner.IsNull then
        Result:= Result + [AUnit.Finding(RULE_NESTED_ONLY, LVar.Name, Format(MSG_NESTED,
          [AUnit.Text(LVar.Name), AUnit.Text(LOwner.ChildByField(F_HEADER).ChildByField(F_NAME))]))];
    end;
  end;
end;

end.
