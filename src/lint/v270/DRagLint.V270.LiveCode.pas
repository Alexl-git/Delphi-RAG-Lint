unit DRagLint.V270.LiveCode;

{ 2.7 -- code that never runs, for the call-path rules: the part of an `if` that a constant condition excludes, the body of
  `while False`, and the statements after Exit, raise, Break, Continue, Abort or Halt in the same block.

  A condition is constant when it is built from True, False, whole numbers compared with = or <>, constants of the project
  with a literal True or False, not, and, or. A name counts as a constant only when every declaration of that name in the
  index is a constant with the same value; a local variable or a field of the same name makes it unknown. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>What is known about a condition before the program runs.</summary>
  TPathTruth = (ptUnknown, ptNever, ptAlways);

  /// <summary>The parts of an `if` statement or an `if` expression; a missing part is a null node.</summary>
  TPathBranch = record
    Condition: TTSNode;
    ThenPart: TTSNode;
    ElsePart: TTSNode;
    /// <summary>Reads the parts.</summary>
    /// <param name="ANode">An if, ifElse or exprIf node.</param>
    /// <returns>All parts null when the node has fewer than a condition and one part.</returns>
    class function Make(const ANode: TTSNode): TPathBranch; static;
  end;

  /// <summary>Tells which statements of a routine can never run.</summary>
  /// <remarks>Not thread-safe. Reads the index, never writes it.</remarks>
  TLiveCode = class
  strict private
    FStore: ISymbolStore;
    FConstants: TDictionary<string, TPathTruth>;
    FBooleans: TDictionary<string, Boolean>;   // names of constants that are True or False somewhere; nil = not read yet
    function IsBooleanName(const AName: string): Boolean;
    function ConstantOf(const APath, AName: string): TPathTruth;
    function Binary(const APath: string; const ASource: TBytes; const ANode: TTSNode): TPathTruth;
  public
    /// <summary>Creates the reader.</summary>
    /// <param name="AStore">The index that holds the constants of the project.</param>
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    /// <summary>The value of a condition when it is the same in every run.</summary>
    /// <param name="APath">The file of that text; a constant counts when this file can see it.</param>
    /// <param name="ASource">The text the node was parsed from.</param>
    /// <param name="ACondition">The condition; may be a null node.</param>
    /// <returns>ptUnknown when it depends on anything but constants.</returns>
    function Truth(const APath: string; const ASource: TBytes; const ACondition: TTSNode): TPathTruth;
    /// <summary>Whether a part of a statement is excluded by the statement's constant condition.</summary>
    /// <param name="APath">The file of that text; a constant counts when this file can see it.</param>
    /// <param name="ASource">The text the nodes were parsed from.</param>
    /// <param name="AParent">Any node.</param>
    /// <param name="AChild">A direct child of AParent.</param>
    /// <returns>True for the excluded part of an `if` and for the body of `while False`.</returns>
    function IsExcluded(const APath: string; const ASource: TBytes; const AParent, AChild: TTSNode): Boolean;
    /// <summary>Where the statements begin that no way leads to.</summary>
    /// <param name="ASource">The text the node was parsed from.</param>
    /// <param name="AList">Any node; only a statement list has such statements.</param>
    /// <returns>Index of the first named child after a jump; NamedChildCount when there is none, or when a label follows.</returns>
    class function DeadFrom(const ASource: TBytes; const AList: TTSNode): Integer; static;
  end;

const
  /// <summary>Node types of a statement or expression with a condition and one or two parts.</summary>
  PATH_BRANCHES: array[0..2] of string = ('if', 'ifElse', 'exprIf');
  /// <summary>Node types of a list of statements.</summary>
  PATH_LISTS: array[0..2] of string = ('block', 'statements', 'exceptionElse');

implementation

uses
  DRagLint.Analysis.Cfg,
  DRagLint.Lint.InReach,
  System.StrUtils
  , Data.DB
  , FireDAC.Comp.Client
  , DRagLint.Storage.SQLite
  , DRagLint.Core.Model
  , DRagLint.V151.CMP.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  F_THEN = 'then';
  F_ELSE = 'else';
  F_OPERATOR = 'operator';
  N_WHILE = 'while';
  N_RAISE = 'raise';
  N_LABEL = 'label';
  K_TRUE = 'kTrue';
  K_FALSE = 'kFalse';
  K_NOT = 'kNot';
  K_AND = 'kAnd';
  K_OR = 'kOr';
  K_EQUAL = 'kEq';
  K_DIFFERENT = 'kNeq';
  WORD_TRUE = 'True';
  WORD_FALSE = 'False';
  JUMPS: array[0..4] of string = ('exit', 'break', 'continue', 'abort', 'halt');
  { A or B is decided by one ptAlways, A and B by one ptNever }
  OPPOSITE: array[TPathTruth] of TPathTruth = (ptUnknown, ptAlways, ptNever);

{ ---------- TPathBranch ---------- }

class function TPathBranch.Make(const ANode: TTSNode): TPathBranch;
begin
  Result.Condition:= ANode.ChildByField(V210_F_CONDITION);
  Result.ThenPart:= ANode.ChildByField(F_THEN);
  Result.ElsePart:= OwnElse(ANode);
  if not (Result.Condition.IsNull or Result.ThenPart.IsNull) then Exit;
  { exprIf does not name its parts; the keywords between them are named children }
  Result:= Default(TPathBranch);
  var LParts: TArray<TTSNode>:= V210Children(ANode);
  if Length(LParts) < 2 then Exit;
  Result.Condition:= LParts[0];
  Result.ThenPart:= LParts[1];
  if Length(LParts) > 2 then Result.ElsePart:= LParts[2];
end;

{ ---------- TLiveCode ---------- }

constructor TLiveCode.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  FConstants:= TDictionary<string, TPathTruth>.Create;
end;

destructor TLiveCode.Destroy;
begin
  FBooleans.Free;
  FConstants.Free;
  inherited Destroy;
end;

{ Whether some constant of that name is True or False. Read once: a condition is mostly a variable, and the lookup of a name like
  Enabled reads thousands of symbols of a library. }
function TLiveCode.IsBooleanName(const AName: string): Boolean;
const
  SQL_BOOLEANS = 'SELECT DISTINCT lower(name) FROM symbols WHERE kind = ''const'' AND (rtrim(signature) LIKE ''%true'' OR rtrim(signature) LIKE ''%false'')';
  ESCAPED = '&';
begin
  if FBooleans = nil then
  begin
    FBooleans:= TDictionary<string, Boolean>.Create;
    var LQuery: TFDQuery:= TFDQuery.Create(nil);
    try
      LQuery.Connection:= (FStore as TSQLiteSymbolStore).GetConnection;
      LQuery.FetchOptions.Unidirectional:= True;
      LQuery.Open(SQL_BOOLEANS);
      while not LQuery.Eof do
      begin
        FBooleans.AddOrSetValue(LQuery.Fields[0].AsString, True);
        LQuery.Next;
      end;
    finally
      LQuery.Free;
    end;
  end;
  Result:= FBooleans.ContainsKey(LowerCase(AName.TrimLeft([ESCAPED])));
end;

{ The value of a constant that the file APath can see. }
function TLiveCode.ConstantOf(const APath, AName: string): TPathTruth;
begin
  if not IsBooleanName(AName) then Exit(ptUnknown);
  var LKey: string:= LowerCase(APath + '|' + AName);
  if FConstants.TryGetValue(LKey, Result) then Exit;
  Result:= ptUnknown;
  for var LSymbol: TSymbol in BareInReach(FStore, FStore.FindFileIdByPath(APath), FStore.FindSymbolsByNameAnyCase(AName)) do
  begin
    var LValue: TPathTruth:= ptUnknown;
    if LSymbol.Kind = skConstDecl then
    begin
      var LText: string:= Trim(Copy(LSymbol.Signature, Pos('=', LSymbol.Signature) + 1, MaxInt));
      if SameText(LText, WORD_TRUE) then LValue:= ptAlways
      else if SameText(LText, WORD_FALSE) then LValue:= ptNever;
    end;
    if (LValue = ptUnknown) or ((Result <> ptUnknown) and (Result <> LValue)) then
    begin
      Result:= ptUnknown;
      Break;
    end;
    Result:= LValue;
  end;
  FConstants.Add(LKey, Result);
end;

function TLiveCode.Binary(const APath: string; const ASource: TBytes; const ANode: TTSNode): TPathTruth;
var
  LLeftValue, LRightValue: Int64;
begin
  Result:= ptUnknown;
  var LOperator: TTSNode:= ANode.ChildByField(F_OPERATOR);
  if LOperator.IsNull then Exit;
  var LType: string:= LOperator.NodeType;
  var LLeft: TTSNode:= ANode.ChildByField(V210_F_LHS);
  var LRight: TTSNode:= ANode.ChildByField(V210_F_RHS);
  if (LType = K_AND) or (LType = K_OR) then
  begin
    var LDecides: TPathTruth:= if LType = K_AND then ptNever else ptAlways;
    var LA: TPathTruth:= Truth(APath, ASource, LLeft);
    var LB: TPathTruth:= Truth(APath, ASource, LRight);
    if (LA = LDecides) or (LB = LDecides) then Exit(LDecides);
    if (LA <> ptUnknown) and (LB <> ptUnknown) then Result:= OPPOSITE[LDecides];
  end
  else if ((LType = K_EQUAL) or (LType = K_DIFFERENT)) and CmpIntLiteral(CmpText(ASource, V210Unwrap(LLeft)), LLeftValue) and
    CmpIntLiteral(CmpText(ASource, V210Unwrap(LRight)), LRightValue) then
    Result:= if (LLeftValue = LRightValue) = (LType = K_EQUAL) then ptAlways else ptNever;
end;

function TLiveCode.Truth(const APath: string; const ASource: TBytes; const ACondition: TTSNode): TPathTruth;
begin
  Result:= ptUnknown;
  var LNode: TTSNode:= V210Unwrap(ACondition);
  if LNode.IsNull then Exit;
  var LType: string:= LNode.NodeType;
  if LType = K_TRUE then Result:= ptAlways
  else if LType = K_FALSE then Result:= ptNever
  else if LType = V210_IDENT then Result:= ConstantOf(APath, CmpText(ASource, LNode))
  else if LType = V210_BINARY then Result:= Binary(APath, ASource, LNode)
  else if (LType = V210_UNARY) and (LNode.NamedChildCount = 2) and (LNode.NamedChild(0).NodeType = K_NOT) then
    Result:= OPPOSITE[Truth(APath, ASource, LNode.NamedChild(1))];
end;

function TLiveCode.IsExcluded(const APath: string; const ASource: TBytes; const AParent, AChild: TTSNode): Boolean;
begin
  Result:= False;
  if AParent.NodeType = N_WHILE then
    Exit(V210Same(AParent.ChildByField(V210_F_BODY), AChild) and
      (Truth(APath, ASource, AParent.ChildByField(V210_F_CONDITION)) = ptNever));
  if not MatchStr(AParent.NodeType, PATH_BRANCHES) then Exit;
  var LBranch: TPathBranch:= TPathBranch.Make(AParent);
  if V210Same(LBranch.ThenPart, AChild) then Result:= Truth(APath, ASource, LBranch.Condition) = ptNever
  else if V210Same(LBranch.ElsePart, AChild) then Result:= Truth(APath, ASource, LBranch.Condition) = ptAlways;
end;

{ Exit, raise and the like as a statement of their own. }
function IsJump(const ASource: TBytes; const ANode: TTSNode): Boolean;
begin
  if ANode.NodeType = N_RAISE then Exit(True);
  var LName: TTSNode:= if (ANode.NodeType = V210_STATEMENT) and (ANode.NamedChildCount > 0) then ANode.NamedChild(0) else ANode;
  if LName.NodeType = V210_CALL then LName:= LName.ChildByField(V210_F_ENTITY);
  Result:= not LName.IsNull and (LName.NodeType = V210_IDENT) and MatchText(CmpText(ASource, LName), JUMPS);
end;

class function TLiveCode.DeadFrom(const ASource: TBytes; const AList: TTSNode): Integer;
begin
  Result:= Integer(AList.NamedChildCount);
  if not MatchStr(AList.NodeType, PATH_LISTS) then Exit;
  var LJump: Integer:= Result;
  for var I: Integer:= 0 to Result - 1 do
  begin
    var LNode: TTSNode:= AList.NamedChild(I);
    if LNode.NodeType = N_LABEL then Exit;
    if (LJump = Result) and IsJump(ASource, LNode) then LJump:= I + 1;
  end;
  Result:= LJump;
end;

end.
