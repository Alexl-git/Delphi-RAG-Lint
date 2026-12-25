unit DRagLint.Diagnostics.TextOrigin;

{ Where the two sides of a string comparison come from (string-equality-comparison). `=` and SameText differ only when the
  same text can arrive in two spellings. That cannot happen
    - when both sides are in one letter case: `LowerCase(S) = 'yes'`, a local or a same-unit function that only ever holds
      or returns folded text, compared with a literal or another folded text of the same case;
    - when the literal is a command-line switch (`'--width'`);
    - when a value is told apart by a closed list of codes: compared in this unit with two or more different literals that
      are all lower case or all upper case, and not read from a control, a dataset field, a file or the command line. The
      result of a routine of this unit is such a value too (`Tok(I) = 'in'`, `Tok(I + 1) = 'exit'`),
      unless that routine cuts a piece out of a text and does not fold it;
    - when a text is compared with its own folded form (`S = S.ToLower` asks whether S is in lower case);
    - in a test unit, which states the exact text it expects.
  Everything else is left to the rule: two variables, one literal alone, a literal in mixed case. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  ;

type
  /// <summary>The letter cases a text is certain to be in. Both for a text without letters; none when nothing is known.</summary>
  TLetterCases = set of (lcLower, lcUpper);

  /// <summary>Names the static type of an expression node.</summary>
  /// <param name="ANode">The expression node.</param>
  /// <param name="ALeaf">The unqualified type name when the result is True.</param>
  /// <returns>False when the type is not known.</returns>
  TTypeLeafFunc = reference to function(const ANode: TTSNode; out ALeaf: string): Boolean;

  /// <summary>Answers for one parsed unit whether a string comparison is exact by construction.</summary>
  /// <remarks>Not thread-safe. Reads the unit on the first question only. The tree, the bytes and what ATypeLeaf reads must outlive
  /// the instance, which owns none of them.</remarks>
  TTextOrigin = class  // dl:ok high-response@4bf8 -- REVIEWED 2026-12-24 FPMERGE26: one reader, one question; the response set is the node-type dispatch over the parse tree
  strict private type
    TRoutine = class
    public
      Node   : TTSNode;  // dl:ok public-field@4d6f -- REVIEWED 2026-12-24 FPMERGE26: record-like strict private node class of this unit; a property would add no invariant
      Names  : TDictionary<string, Boolean>;   { declared here; True for a parameter }  // dl:ok public-field@53b8 -- REVIEWED 2026-12-24 FPMERGE26: record-like strict private node class of this unit; a property would add no invariant
      Writes : TList<TTSNode>;                 { assignments, nested routines included }  // dl:ok public-field@8e76 -- REVIEWED 2026-12-24 FPMERGE26: record-like strict private node class of this unit; a property would add no invariant
      Args   : TDictionary<string, Boolean>;   { names handed whole to a call that could write them }  // dl:ok public-field@58d5 -- REVIEWED 2026-12-24 FPMERGE26: record-like strict private node class of this unit; a property would add no invariant
      Loops  : TDictionary<string, TTSNode>;   { for-in variable -> what it runs over }  // dl:ok public-field@fc8c -- REVIEWED 2026-12-24 FPMERGE26: record-like strict private node class of this unit; a property would add no invariant
      Exits  : TList<TTSNode>;                 { the values of Exit(..) }  // dl:ok public-field@57fc -- REVIEWED 2026-12-24 FPMERGE26: record-like strict private node class of this unit; a property would add no invariant
      constructor Create(const ANode: TTSNode);
      destructor Destroy; override;
    end;
    TCodes = class
    public
      Texts: TDictionary<string, Boolean>;  // dl:ok public-field@0b4c -- REVIEWED 2026-12-24 FPMERGE26: record-like strict private node class of this unit; a property would add no invariant
      Cases: TLetterCases;                     { what all the texts have in common }  // dl:ok public-field@aa2e -- REVIEWED 2026-12-24 FPMERGE26: record-like strict private node class of this unit; a property would add no invariant
      constructor Create;
      destructor Destroy; override;
    end;
  strict private
    FRoot    : TTSNode;
    FSrc     : TBytes;
    FTypeLeaf: TTypeLeafFunc;
    FRead    : Boolean;
    FIsTest  : Boolean;
    FOwnNames: TDictionary<string, Boolean>;        { the routines this unit implements; known before the walk }
    FRoutines: TObjectList<TRoutine>;
    FByStart : TDictionary<Cardinal, TRoutine>;
    FByName  : TObjectDictionary<string, TList<TRoutine>>;
    FCodes   : TObjectDictionary<string, TCodes>;
    FBusy    : TDictionary<string, TLetterCases>;   { variables and functions under evaluation, and the answers }
    function Text(const ANode: TTSNode): string;
    function Low(const ANode: TTSNode): string;
    function Leaf(const ANode: TTSNode): string;
    procedure Read;
    procedure NoteOwnNames(const ANode: TTSNode);
    procedure Walk(const ANode: TTSNode; ACurrent: TRoutine; AStack: TList<TRoutine>);
    procedure Declare(const ANode: TTSNode; ARoutine: TRoutine; AIsParam: Boolean);
    procedure NoteArgs(const ACall: TTSNode; AStack: TList<TRoutine>);
    procedure NoteCode(const AOperand, ALiteral: TTSNode);
    procedure NoteList(const ACall: TTSNode);
    function DeclaredIn(const AIdent: TTSNode): TRoutine;
    function OperandKey(const AOperand: TTSNode): string;
    function CasesOfLiteral(const ANode: TTSNode): TLetterCases;
    function CasesOfName(const AIdent: TTSNode): TLetterCases;
    function CasesOfVar(ARoutine: TRoutine; const AName: string; const AUse: TTSNode): TLetterCases;
    function CasesOfRoutine(const AName: string): TLetterCases;
    function CasesOfCall(const ACall: TTSNode): TLetterCases;
    function CasesOf(const ANode: TTSNode): TLetterCases;
    function FromOutside(const ANode: TTSNode): Boolean;
    function IsClosedCode(const AOperand, ALiteral: TTSNode): Boolean;
    function IsOwnFold(const AFolded, APlain: TTSNode): Boolean;
  public
    /// <summary>Prepares the reader; no work is done before the first question.</summary>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ATypeLeaf">Types the owner of a member (`E.Kind`), so that members of two types are kept apart; may be nil.</param>
    constructor Create(const ARoot: TTSNode; const ASrc: TBytes; const ATypeLeaf: TTypeLeafFunc);
    /// <summary>Frees the facts read; the tree stays.</summary>
    destructor Destroy; override;
    /// <summary>Tells whether `ALeft = ARight` cannot differ from a comparison without letter case, or must not.</summary>
    /// <param name="ALeft">Left operand of the comparison.</param>
    /// <param name="ARight">Right operand of the comparison.</param>
    /// <returns>True for one of the shapes named at the top of this unit; False when nothing is known.</returns>
    function IsExactByDesign(const ALeft, ARight: TTSNode): Boolean;
  end;

implementation

uses
  System.StrUtils
  , System.RegularExpressions
  , DRagLint.Diagnostics.TestUnits
  ;

const
  BOTH_CASES = [lcLower, lcUpper];
  N_IDENT = 'identifier';
  N_DOT = 'exprDot';
  N_CALL = 'exprCall';
  N_LITERAL = 'literalString';
  N_ROUTINE = 'defProc';
  N_BRACKETS = 'exprBrackets';
  RESULT_NAME = 'result';
  CALL_KEY = '()';
  MIN_CODES = 2;
  LOWER_CALLS: array[0..2] of string = ('lowercase', 'ansilowercase', 'widelowercase');
  UPPER_CALLS: array[0..2] of string = ('uppercase', 'ansiuppercase', 'wideuppercase');
  LOWER_MEMBERS: array[0..1] of string = ('tolower', 'tolowerinvariant');
  UPPER_MEMBERS: array[0..1] of string = ('toupper', 'toupperinvariant');
  { give back a part of their first argument }
  PART_CALLS: array[0..8] of string = ('trim', 'trimleft', 'trimright', 'copy', 'leftstr', 'rightstr', 'midstr',
    'ansileftstr', 'ansirightstr');
  PART_MEMBERS: array[0..4] of string = ('trim', 'trimleft', 'trimright', 'trimend', 'substring');
  { take a string by value: the argument is the same text after the call }
  READING_CALLS: array[0..44] of string = ('length', 'pos', 'posex', 'copy', 'trim', 'trimleft', 'trimright', 'sametext',
    'samestr', 'comparetext', 'comparestr', 'matchtext', 'matchstr', 'indextext', 'indexstr', 'startstext', 'startsstr',
    'endstext', 'endsstr', 'containstext', 'containsstr', 'leftstr', 'rightstr', 'midstr', 'lastdelimiter', 'lowercase',
    'uppercase', 'ansilowercase', 'ansiuppercase', 'quotedstr', 'stringreplace', 'replacestr', 'replacetext', 'strtoint',
    'strtointdef', 'strtoint64', 'strtofloat', 'exit', 'writeln', 'write', 'high', 'low', 'charinset', 'extractfilename',
    'extractfileext');
  { text typed, stored or sent by somebody else: a member that hands out such a text, or a call that reads it }
  OUTSIDE_TEXT = '(?i)\b(Text|Caption|AsString|AsWideString|AsAnsiString|AsVariant|DisplayText|EditText|EditValue|Value|ParamStr|' +
    'CmdLine|ReadString|ReadLn|ReadLine|ReadAllText|ReadToEnd|GetEnvironmentVariable|InputBox|Lines|Strings)\b';
  { cuts a piece out of a longer text and keeps its letter case, unless the same routine folds it }
  CUT_TEXT = '(?i)(\b(Copy|LeftStr|RightStr|MidStr)\s*\(|\.(SubString|Split)\b)';
  FOLDS_TEXT = '(?i)\b(\w*(Lower|Upper)Case|To(Lower|Upper)\w*)\b';
  SWITCH_LITERAL = '^''-{1,2}[a-z][a-z0-9]*(-[a-z0-9]+)*''$';

constructor TTextOrigin.TRoutine.Create(const ANode: TTSNode);
begin
  inherited Create;
  Node:= ANode;
  Names:= TDictionary<string, Boolean>.Create;
  Writes:= TList<TTSNode>.Create;
  Args:= TDictionary<string, Boolean>.Create;
  Loops:= TDictionary<string, TTSNode>.Create;
  Exits:= TList<TTSNode>.Create;
end;

destructor TTextOrigin.TRoutine.Destroy;
begin
  Exits.Free;
  Loops.Free;
  Args.Free;
  Writes.Free;
  Names.Free;
  inherited Destroy;
end;

constructor TTextOrigin.TCodes.Create;
begin
  inherited Create;
  Texts:= TDictionary<string, Boolean>.Create;
  Cases:= BOTH_CASES;
end;

destructor TTextOrigin.TCodes.Destroy;
begin
  Texts.Free;
  inherited Destroy;
end;

constructor TTextOrigin.Create(const ARoot: TTSNode; const ASrc: TBytes; const ATypeLeaf: TTypeLeafFunc);
begin
  inherited Create;
  FRoot:= ARoot;
  FSrc:= ASrc;
  FTypeLeaf:= ATypeLeaf;
  FRoutines:= TObjectList<TRoutine>.Create(True);
  FByStart:= TDictionary<Cardinal, TRoutine>.Create;
  FByName:= TObjectDictionary<string, TList<TRoutine>>.Create([doOwnsValues]);
  FCodes:= TObjectDictionary<string, TCodes>.Create([doOwnsValues]);
  FBusy:= TDictionary<string, TLetterCases>.Create;
  FOwnNames:= TDictionary<string, Boolean>.Create;
end;

destructor TTextOrigin.Destroy;
begin
  FOwnNames.Free;
  FBusy.Free;
  FCodes.Free;
  FByName.Free;
  FByStart.Free;
  FRoutines.Free;
  inherited Destroy;
end;

function TTextOrigin.Text(const ANode: TTSNode): string;
begin
  Result:= '';
  if ANode.IsNull or (ANode.EndByte <= ANode.StartByte) or (Integer(ANode.EndByte) > Length(FSrc)) then Exit;
  Result:= Trim(TEncoding.UTF8.GetString(FSrc, Integer(ANode.StartByte), Integer(ANode.EndByte - ANode.StartByte)));
end;

function TTextOrigin.Low(const ANode: TTSNode): string;
begin
  Result:= Text(ANode).ToLower;
end;

{ The last name of a callee or a member: `Foo` of Foo, X.Foo and Self.Foo. }
function TTextOrigin.Leaf(const ANode: TTSNode): string;
begin
  if ANode.IsNull then Exit('');
  if ANode.NodeType = N_DOT then Exit(Low(ANode.ChildByField('rhs')));
  Result:= if ANode.NodeType = N_IDENT then Low(ANode) else '';
end;

procedure TTextOrigin.NoteOwnNames(const ANode: TTSNode);
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = N_ROUTINE then
  begin
    var LHeader: TTSNode:= ANode.ChildByField('header');
    if not LHeader.IsNull then
    begin
      var LName: string:= Low(LHeader.ChildByField('name'));
      FOwnNames.AddOrSetValue(Copy(LName, LastDelimiter('.', LName) + 1, MaxInt), True);
    end;
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do NoteOwnNames(ANode.NamedChild(I));
end;

procedure TTextOrigin.Read;
begin
  if FRead then Exit;
  FRead:= True;
  FIsTest:= IsTestSource(TEncoding.UTF8.GetString(FSrc));
  if FIsTest then Exit;
  NoteOwnNames(FRoot);
  var LStack: TList<TRoutine>:= TList<TRoutine>.Create;
  try
    Walk(FRoot, nil, LStack);
  finally
    LStack.Free;
  end;
end;

{ The names a declArg / declVar / varDef / varAssignDef node declares: its identifiers before the type. }
procedure TTextOrigin.Declare(const ANode: TTSNode; ARoutine: TRoutine; AIsParam: Boolean);
begin
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    if LChild.NodeType = 'type' then Break;
    if LChild.NodeType = N_IDENT then ARoutine.Names.AddOrSetValue(Low(LChild), AIsParam);
  end;
end;

procedure TTextOrigin.NoteArgs(const ACall: TTSNode; AStack: TList<TRoutine>);
begin
  var LArgs: TTSNode:= ACall.ChildByField('args');
  if LArgs.IsNull or MatchStr(Leaf(ACall.ChildByField('entity')), READING_CALLS) then Exit;
  for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
    if LArgs.NamedChild(I).NodeType = N_IDENT then
      for var LRoutine: TRoutine in AStack do LRoutine.Args.AddOrSetValue(Low(LArgs.NamedChild(I)), True);
end;

procedure TTextOrigin.NoteCode(const AOperand, ALiteral: TTSNode);
var
  LCodes: TCodes;
begin
  var LKey: string:= OperandKey(AOperand);
  var LText: string:= Text(ALiteral);
  if (LKey = '') or (CasesOfLiteral(ALiteral) = BOTH_CASES) then Exit;   { a text without letters tells nothing }
  if not FCodes.TryGetValue(LKey, LCodes) then
  begin
    LCodes:= TCodes.Create;
    FCodes.Add(LKey, LCodes);
  end;
  LCodes.Texts.AddOrSetValue(LText, True);
  LCodes.Cases:= LCodes.Cases * CasesOfLiteral(ALiteral);
end;

{ MatchStr(X, ['a', 'b']) compares exactly as well. }
procedure TTextOrigin.NoteList(const ACall: TTSNode);
begin
  if not MatchStr(Leaf(ACall.ChildByField('entity')), ['matchstr', 'indexstr']) then Exit;
  var LArgs: TTSNode:= ACall.ChildByField('args');
  if LArgs.IsNull or (LArgs.NamedChildCount < 2) or (LArgs.NamedChild(1).NodeType <> N_BRACKETS) then Exit;
  var LList: TTSNode:= LArgs.NamedChild(1);
  for var I: Integer:= 0 to LList.NamedChildCount - 1 do
    if LList.NamedChild(I).NodeType = N_LITERAL then NoteCode(LArgs.NamedChild(0), LList.NamedChild(I));
end;

procedure TTextOrigin.Walk(const ANode: TTSNode; ACurrent: TRoutine; AStack: TList<TRoutine>);
var
  LSame: TList<TRoutine>;
begin
  if ANode.IsNull then Exit;
  var LCurrent: TRoutine:= ACurrent;
  var LType: string:= ANode.NodeType;
  if LType = N_ROUTINE then
  begin
    LCurrent:= TRoutine.Create(ANode);
    FRoutines.Add(LCurrent);
    FByStart.AddOrSetValue(ANode.StartByte, LCurrent);
    AStack.Add(LCurrent);
    var LHeader: TTSNode:= ANode.ChildByField('header');
    if not LHeader.IsNull then
    begin
      var LName: string:= Low(LHeader.ChildByField('name'));
      LName:= Copy(LName, LastDelimiter('.', LName) + 1, MaxInt);
      if not FByName.TryGetValue(LName, LSame) then
      begin
        LSame:= TList<TRoutine>.Create;
        FByName.Add(LName, LSame);
      end;
      LSame.Add(LCurrent);
      if not LHeader.ChildByField('type').IsNull then LCurrent.Names.AddOrSetValue(RESULT_NAME, False);
    end;
  end
  else if Assigned(LCurrent) then
  begin
    if LType = 'declArg' then Declare(ANode, LCurrent, True)
    else if MatchStr(LType, ['declVar', 'varDef', 'varAssignDef']) then Declare(ANode, LCurrent, False)
    else if LType = 'assignment' then
      for var LRoutine: TRoutine in AStack do LRoutine.Writes.Add(ANode)
    else if LType = 'foreach' then
    begin
      var LItem: TTSNode:= ANode.ChildByField('iterator');
      if (not LItem.IsNull) and (LItem.NodeType = 'varAssignDef') and (LItem.NamedChildCount > 1) then LItem:= LItem.NamedChild(1);
      for var LRoutine: TRoutine in AStack do LRoutine.Loops.AddOrSetValue(Low(LItem), ANode.ChildByField('iterable'));
    end
    else if LType = N_CALL then
    begin
      NoteArgs(ANode, AStack);
      NoteList(ANode);
      var LArgs: TTSNode:= ANode.ChildByField('args');
      if (Low(ANode.ChildByField('entity')) = 'exit') and (not LArgs.IsNull) and (LArgs.NamedChildCount = 1) then
        LCurrent.Exits.Add(LArgs.NamedChild(0));
    end
    else if LType = 'exprBinary' then
    begin
      var LOperator: TTSNode:= ANode.ChildByField('operator');
      if (not LOperator.IsNull) and MatchStr(LOperator.NodeType, ['kEq', 'kNeq']) then
      begin
        var LLeft: TTSNode:= ANode.ChildByField('lhs');
        var LRight: TTSNode:= ANode.ChildByField('rhs');
        if LRight.NodeType = N_LITERAL then NoteCode(LLeft, LRight)
        else if LLeft.NodeType = N_LITERAL then NoteCode(LRight, LLeft);
      end;
    end;
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(I), LCurrent, AStack);
  if LType = N_ROUTINE then AStack.Delete(AStack.Count - 1);
end;

{ The innermost routine around AIdent that declares it; nil for a field, a global or a routine name. The declarations of a
  routine stand before its body, so they are known when the body is read. }
function TTextOrigin.DeclaredIn(const AIdent: TTSNode): TRoutine;
begin
  var LName: string:= Low(AIdent);
  var LUp: TTSNode:= AIdent.Parent;
  while not LUp.IsNull do
  begin
    if (LUp.NodeType = N_ROUTINE) and FByStart.TryGetValue(LUp.StartByte, Result) and Result.Names.ContainsKey(LName) then Exit;
    LUp:= LUp.Parent;
  end;
  Result:= nil;
end;

{ Names one variable or one member of one type; '' for an operand that is neither. }
function TTextOrigin.OperandKey(const AOperand: TTSNode): string;
var
  LOwner: string;
begin
  Result:= '';
  if AOperand.IsNull then Exit;
  if AOperand.NodeType = N_IDENT then
  begin
    var LRoutine: TRoutine:= DeclaredIn(AOperand);
    Exit(Low(AOperand) + '@' + (if Assigned(LRoutine) then UIntToStr(LRoutine.Node.StartByte) else ''));
  end;
  if AOperand.NodeType = N_CALL then
  begin
    { the result of a routine of this unit, whatever it is asked for }
    var LCallee: string:= Leaf(AOperand.ChildByField('entity'));
    Exit(if FOwnNames.ContainsKey(LCallee) then LCallee + CALL_KEY else '');
  end;
  if AOperand.NodeType <> N_DOT then Exit;
  if Assigned(FTypeLeaf) and FTypeLeaf(AOperand.ChildByField('lhs'), LOwner) and (LOwner <> '') then
    Exit(LOwner.ToLower + '.' + Low(AOperand.ChildByField('rhs')));
  { an owner of unknown type: the same path inside one routine }
  var LUp: TTSNode:= AOperand.Parent;
  while (not LUp.IsNull) and (LUp.NodeType <> N_ROUTINE) do LUp:= LUp.Parent;
  if not LUp.IsNull then Result:= Low(AOperand) + '@' + UIntToStr(LUp.StartByte);
end;

function TTextOrigin.CasesOfLiteral(const ANode: TTSNode): TLetterCases;
begin
  Result:= [];
  var LText: string:= Text(ANode);
  if LText = LText.ToLower then Include(Result, lcLower);
  if LText = LText.ToUpper then Include(Result, lcUpper);
end;

{ What a variable of ARoutine can hold where AUse stands. }
function TTextOrigin.CasesOfVar(ARoutine: TRoutine; const AName: string; const AUse: TTSNode): TLetterCases;
var
  LLoop: TTSNode;
begin
  Result:= [];
  if ARoutine.Args.ContainsKey(AName) then Exit;   { a call may have written it }
  var LKey: string:= AName + '@' + UIntToStr(ARoutine.Node.StartByte);
  var LIsParam: Boolean;
  if not ARoutine.Names.TryGetValue(AName, LIsParam) then Exit;
  if FBusy.TryGetValue(LKey, Result) then Exit;
  FBusy.Add(LKey, if LIsParam then [] else BOTH_CASES);
  var LCases: TLetterCases:= BOTH_CASES;
  var LSeen: Boolean:= False;
  if ARoutine.Loops.TryGetValue(AName, LLoop) then
  begin
    LSeen:= (not LLoop.IsNull) and (LLoop.NodeType = N_BRACKETS);
    if LSeen then
      for var I: Integer:= 0 to LLoop.NamedChildCount - 1 do LCases:= LCases * CasesOf(LLoop.NamedChild(I))
    else LCases:= [];
  end;
  for var LWrite: TTSNode in ARoutine.Writes do
  begin
    if LCases = [] then Break;
    var LTarget: TTSNode:= LWrite.ChildByField('lhs');
    if (LTarget.NodeType = 'varAssignDef') and (LTarget.NamedChildCount > 1) then LTarget:= LTarget.NamedChild(1);
    if LTarget.NodeType = 'exprSubscript' then LTarget:= LTarget.ChildByField('entity')
    else if LTarget.NodeType <> N_IDENT then Continue;
    if Low(LTarget) <> AName then Continue;
    if LIsParam and not LSeen then
    begin
      { the caller's text is gone only when the first write stands in the routine's own statement list before the use }
      if (LWrite.Parent.NodeType <> 'block') or (LWrite.Parent.Parent.NodeType <> N_ROUTINE)
          or (LWrite.EndByte > AUse.StartByte) then
      begin
        LCases:= [];
        Break;
      end;
      LCases:= CasesOf(LWrite.ChildByField('rhs'));
      FBusy.AddOrSetValue(LKey, BOTH_CASES);
    end
    else LCases:= LCases * CasesOf(LWrite.ChildByField('rhs'));
    LSeen:= True;
  end;
  Result:= if LSeen then LCases else [];
  { a parameter is folded only after its first write, so its answer belongs to this use alone }
  if LIsParam then FBusy.Remove(LKey) else FBusy.AddOrSetValue(LKey, Result);
end;

{ What every routine of that name in the unit returns; nothing for a routine of another unit. }
function TTextOrigin.CasesOfRoutine(const AName: string): TLetterCases;
var
  LSame: TList<TRoutine>;
begin
  Result:= [];
  if not FByName.TryGetValue(AName, LSame) then Exit;
  if FBusy.TryGetValue(AName + '()', Result) then Exit;
  FBusy.Add(AName + '()', BOTH_CASES);
  Result:= BOTH_CASES;
  for var LRoutine: TRoutine in LSame do
  begin
    var LWrites: Boolean:= False;
    for var LWrite: TTSNode in LRoutine.Writes do LWrites:= LWrites or (Low(LWrite.ChildByField('lhs')) = RESULT_NAME);
    if LWrites then Result:= Result * CasesOfVar(LRoutine, RESULT_NAME, LRoutine.Node)
    else if LRoutine.Exits.Count = 0 then Result:= [];
    if LRoutine.Args.ContainsKey(RESULT_NAME) then Result:= [];
    for var LExit: TTSNode in LRoutine.Exits do Result:= Result * CasesOf(LExit);
  end;
  FBusy.AddOrSetValue(AName + '()', Result);
end;

function TTextOrigin.CasesOfName(const AIdent: TTSNode): TLetterCases;
begin
  var LRoutine: TRoutine:= DeclaredIn(AIdent);
  Result:= if Assigned(LRoutine) then CasesOfVar(LRoutine, Low(AIdent), AIdent) else CasesOfRoutine(Low(AIdent));
end;

function TTextOrigin.CasesOfCall(const ACall: TTSNode): TLetterCases;
begin
  Result:= [];
  var LEntity: TTSNode:= ACall.ChildByField('entity');
  var LName: string:= Leaf(LEntity);
  var LArgs: TTSNode:= ACall.ChildByField('args');
  if LEntity.NodeType = N_DOT then
  begin
    if MatchStr(LName, LOWER_MEMBERS) then Exit([lcLower]);
    if MatchStr(LName, UPPER_MEMBERS) then Exit([lcUpper]);
    if MatchStr(LName, PART_MEMBERS) then Exit(CasesOf(LEntity.ChildByField('lhs')));
    if Low(LEntity.ChildByField('lhs')) <> 'self' then Exit;
  end;
  if FByName.ContainsKey(LName) then Result:= CasesOfRoutine(LName)
  else if MatchStr(LName, LOWER_CALLS) then Result:= [lcLower]
  else if MatchStr(LName, UPPER_CALLS) then Result:= [lcUpper]
  else if MatchStr(LName, PART_CALLS) and (not LArgs.IsNull) and (LArgs.NamedChildCount > 0) then Result:= CasesOf(LArgs.NamedChild(0));
end;

function TTextOrigin.CasesOf(const ANode: TTSNode): TLetterCases;
begin
  Result:= [];
  if ANode.IsNull then Exit;
  var LType: string:= ANode.NodeType;
  if LType = N_LITERAL then Result:= CasesOfLiteral(ANode)
  else if LType = N_IDENT then Result:= CasesOfName(ANode)
  else if LType = N_CALL then Result:= CasesOfCall(ANode)
  else if LType = 'exprParens' then
  begin
    if ANode.NamedChildCount = 1 then Result:= CasesOf(ANode.NamedChild(0));
  end
  else if LType = N_DOT then
  begin
    var LName: string:= Leaf(ANode);
    if MatchStr(LName, LOWER_MEMBERS) then Result:= [lcLower]
    else if MatchStr(LName, UPPER_MEMBERS) then Result:= [lcUpper]
    else if MatchStr(LName, PART_MEMBERS) then Result:= CasesOf(ANode.ChildByField('lhs'));
  end
  else if LType = 'exprIf' then Result:= CasesOf(ANode.ChildByField('then')) * CasesOf(ANode.ChildByField('else'))
  else if (LType = 'exprBinary') and (ANode.ChildByField('operator').NodeType = 'kAdd') then
    Result:= CasesOf(ANode.ChildByField('lhs')) * CasesOf(ANode.ChildByField('rhs'));
end;

{ True when the operand, something assigned to the variable it names, or the routine of this unit it calls reads text the
  program did not make, or when that routine cuts a piece out of a text and leaves its letter case as it was. }
function TTextOrigin.FromOutside(const ANode: TTSNode): Boolean;
var
  LSame: TList<TRoutine>;
begin
  var LOutside: TRegEx:= TRegEx.Create(OUTSIDE_TEXT);
  var LCuts: TRegEx:= TRegEx.Create(CUT_TEXT);
  var LFolds: TRegEx:= TRegEx.Create(FOLDS_TEXT);
  Result:= LOutside.IsMatch(Text(ANode));
  if (not Result) and (ANode.NodeType = N_CALL) and FByName.TryGetValue(Leaf(ANode.ChildByField('entity')), LSame) then
    for var LCallee: TRoutine in LSame do
    begin
      var LBody: string:= Text(LCallee.Node);
      if LOutside.IsMatch(LBody) or (LCuts.IsMatch(LBody) and not LFolds.IsMatch(LBody)) then Exit(True);
    end;
  if Result or (ANode.NodeType <> N_IDENT) then Exit;
  var LRoutine: TRoutine:= DeclaredIn(ANode);
  if not Assigned(LRoutine) then Exit;
  var LName: string:= Low(ANode);
  for var LWrite: TTSNode in LRoutine.Writes do
  begin
    var LTarget: TTSNode:= LWrite.ChildByField('lhs');
    if (LTarget.NodeType = 'varAssignDef') and (LTarget.NamedChildCount > 1) then LTarget:= LTarget.NamedChild(1);
    if (Low(LTarget) = LName) and LOutside.IsMatch(Text(LWrite.ChildByField('rhs'))) then Exit(True);
  end;
end;

function TTextOrigin.IsClosedCode(const AOperand, ALiteral: TTSNode): Boolean;
var
  LCodes: TCodes;
begin
  if ALiteral.NodeType <> N_LITERAL then Exit(False);
  if TRegEx.IsMatch(Text(ALiteral), SWITCH_LITERAL) then Exit(True);
  Result:= FCodes.TryGetValue(OperandKey(AOperand), LCodes) and (LCodes.Texts.Count >= MIN_CODES) and (LCodes.Cases <> [])
    and not FromOutside(AOperand);
end;

{ `S.ToLower = S`, `LowerCase(S) = S`: asks whether S is folded already; SameText would always say yes. }
function TTextOrigin.IsOwnFold(const AFolded, APlain: TTSNode): Boolean;
begin
  Result:= False;
  var LName: string:= Low(APlain);
  var LNode: TTSNode:= AFolded;
  if LNode.NodeType = N_CALL then
  begin
    var LArgs: TTSNode:= LNode.ChildByField('args');
    LNode:= LNode.ChildByField('entity');
    if MatchStr(Low(LNode), LOWER_CALLS) or MatchStr(Low(LNode), UPPER_CALLS) then
      Exit((not LArgs.IsNull) and (LArgs.NamedChildCount = 1) and (Low(LArgs.NamedChild(0)) = LName));
  end;
  if LNode.NodeType = N_DOT then
    Result:= (MatchStr(Leaf(LNode), LOWER_MEMBERS) or MatchStr(Leaf(LNode), UPPER_MEMBERS)) and (Low(LNode.ChildByField('lhs')) = LName);
end;

function TTextOrigin.IsExactByDesign(const ALeft, ARight: TTSNode): Boolean;
begin
  Read;
  if FIsTest then Exit(True);
  Result:= (CasesOf(ALeft) * CasesOf(ARight) <> []) or IsClosedCode(ALeft, ARight) or IsClosedCode(ARight, ALeft)
    or IsOwnFold(ALeft, ARight) or IsOwnFold(ARight, ALeft);
end;

end.
