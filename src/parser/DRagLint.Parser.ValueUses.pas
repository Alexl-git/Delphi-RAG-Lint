unit DRagLint.Parser.ValueUses;

/// <summary>Where a named value is passed on, stored or tested: the value_uses rows of one file.</summary>
/// <remarks>A reference says that a name is read. These rows say what for: argument of a call, right side of an assignment, case label,
/// comparison. The name is not resolved here, so locals and routine names have rows as well; a reader starts from the references of the
/// constant it asks about.</remarks>

interface

uses
  System.SysUtils,
  TreeSitter,
  DRagLint.Core.Model;

/// <summary>Reads the uses out of the tree.</summary>
/// <param name="pRoot">Root of the parsed file.</param>
/// <param name="pSource">The bytes it was parsed from.</param>
/// <returns>One row per name, in source order; a name used in two ways keeps the inner one.</returns>
function HarvestValueUses(const pRoot: TTSNode; const pSource: TBytes): TArray<TValueUseRow>;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Core.Encoding;

const
  { a value inside one of these is still the same value }
  CASTS: array[0..16] of string = ('ord', 'byte', 'shortint', 'word', 'smallint', 'integer', 'cardinal', 'longint', 'longword', 'int64', 'uint64',
    'nativeint', 'nativeuint', 'dword', 'uint', 'uint32', 'int32');
  POSITION_SHIFT = 32;

type
  TValueUseCollector = class
  strict private
    FSource: TBytes;
    FSeen: TDictionary<Int64, Integer>;
    FRows: TList<TValueUseRow>;
    function TextOf(const pNode: TTSNode): string;
    function LeafOf(const pNode: TTSNode): TTSNode;
    function IsCast(const pCall: TTSNode): Boolean;
    procedure Add(const pName, pSite: TTSNode; pUse: TValueUse);
    procedure AddValues(const pNode, pSite: TTSNode; pUse: TValueUse);
    procedure AddLabels(const pNode, pSite: TTSNode; pUse: TValueUse);
    procedure AddArguments(const pArgs, pSite: TTSNode; pUse: TValueUse);
    procedure AddAssignment(const pNode: TTSNode);
    procedure AddComparison(const pNode: TTSNode);
    procedure AddAttributes(const pNode: TTSNode);
    procedure AddRecordConst(const pNode: TTSNode);
  public
    constructor Create(const pSource: TBytes);
    destructor Destroy; override;
    procedure Visit(const pNode: TTSNode);
    function Rows: TArray<TValueUseRow>;
  end;

constructor TValueUseCollector.Create(const pSource: TBytes);
begin
  inherited Create;
  FSource:= pSource;
  FSeen:= TDictionary<Int64, Integer>.Create;
  FRows:= TList<TValueUseRow>.Create;
end;

destructor TValueUseCollector.Destroy;
begin
  FRows.Free;
  FSeen.Free;
  inherited;
end;

function TValueUseCollector.TextOf(const pNode: TTSNode): string;
begin
  Result:= TEncoding.UTF8.GetString(FSource, Integer(pNode.StartByte), Integer(pNode.EndByte) - Integer(pNode.StartByte));
end;

{ The last name of X, A.X, A[I], A(I) or P^. }
function TValueUseCollector.LeafOf(const pNode: TTSNode): TTSNode;
begin
  Result:= pNode;
  while not Result.IsNull and (Result.NodeType <> 'identifier') do
    if Result.NodeType = 'exprDot' then
      Result:= Result.ChildByField('rhs')
    else if (Result.NodeType = 'exprSubscript') or (Result.NodeType = 'exprCall') then
      Result:= Result.ChildByField('entity')
    else if (Result.NodeType = 'exprDeref') or (Result.NodeType = 'exprParens') then
      Result:= Result.NamedChild(0)
    else if Result.NodeType = 'exprUnary' then
      Result:= Result.ChildByField('operand')
    else
      Result:= Default(TTSNode);
end;

function TValueUseCollector.IsCast(const pCall: TTSNode): Boolean;
begin
  var Entity:= pCall.ChildByField('entity');
  Result:= not Entity.IsNull and (Entity.NodeType = 'identifier') and MatchText(TextOf(Entity), CASTS);
end;

procedure TValueUseCollector.Add(const pName, pSite: TTSNode; pUse: TValueUse);
begin
  if pName.IsNull then
    Exit;
  var Row:= Default(TValueUseRow);
  Row.Line:= Integer(pName.StartPoint.row) + 1;
  Row.Col:= Utf8ByteColToCharCol(FSource, pName.StartByte, pName.StartPoint.column) + 1;
  Row.Use:= pUse;
  if not pSite.IsNull then
  begin
    Row.SiteLine:= Integer(pSite.StartPoint.row) + 1;
    Row.SiteCol:= Utf8ByteColToCharCol(FSource, pSite.StartByte, pSite.StartPoint.column) + 1;
  end;
  var Key:= (Int64(Row.Line) shl POSITION_SHIFT) or Row.Col;
  var At: Integer;
  if FSeen.TryGetValue(Key, At) then
    FRows[At]:= Row
  else
    FSeen.Add(Key, FRows.Add(Row));
end;

{ The names pNode can be the value of: a name, one in parentheses, a cast, each branch of an if expression, each element of a set or array. }
procedure TValueUseCollector.AddValues(const pNode, pSite: TTSNode; pUse: TValueUse);
begin
  if pNode.IsNull then
    Exit;
  var Kind:= pNode.NodeType;
  if (Kind = 'identifier') or (Kind = 'exprDot') then
    Add(LeafOf(pNode), pSite, pUse)
  else if Kind = 'exprUnary' then
    { @Handler }
    Add(LeafOf(pNode), pSite, pUse)
  else if (Kind = 'exprParens') or (Kind = 'exprBrackets') then
    for var I:= 0 to pNode.NamedChildCount - 1 do
      AddValues(pNode.NamedChild(I), pSite, pUse)
  else if Kind = 'exprIf' then
  begin
    AddValues(pNode.ChildByField('then'), pSite, pUse);
    AddValues(pNode.ChildByField('else'), pSite, pUse);
  end
  else if (Kind = 'exprCall') and IsCast(pNode) then
    AddArguments(pNode.ChildByField('args'), pSite, pUse);
end;

{ Labels of a case, or the elements of a set: single values, and ranges whose inner values count as well. }
procedure TValueUseCollector.AddLabels(const pNode, pSite: TTSNode; pUse: TValueUse);
begin
  for var I:= 0 to pNode.NamedChildCount - 1 do
  begin
    var Item:= pNode.NamedChild(I);
    if (Item.NodeType = 'range') and (Item.NamedChildCount = 2) then
    begin
      Add(LeafOf(Item.NamedChild(0)), pSite, vuRangeFirst);
      Add(LeafOf(Item.NamedChild(1)), pSite, vuRangeLast);
    end
    else
      AddValues(Item, pSite, pUse);
  end;
end;

procedure TValueUseCollector.AddArguments(const pArgs, pSite: TTSNode; pUse: TValueUse);
begin
  if pArgs.IsNull then
    Exit;
  var Use:= pUse;
  if Use = vuArgument then
    for var I:= 0 to pArgs.NamedChildCount - 1 do
      if pArgs.NamedChild(I).NodeType = 'lambda' then
        Use:= vuHandlerArgument;
  for var I:= 0 to pArgs.NamedChildCount - 1 do
  begin
    var Arg:= pArgs.NamedChild(I);
    if Arg.NodeType = 'exprArgNamed' then
      Arg:= Arg.ChildByField('value');
    AddValues(Arg, pSite, Use);
  end;
end;

procedure TValueUseCollector.AddAssignment(const pNode: TTSNode);
begin
  var Target:= pNode.ChildByField('lhs');
  if Target.IsNull then
    Exit;
  var Site:= LeafOf(Target);
  AddValues(pNode.ChildByField('rhs'), Site, vuAssigned);
end;

procedure TValueUseCollector.AddComparison(const pNode: TTSNode);
begin
  var Op:= pNode.ChildByField('operator');
  if Op.IsNull then
    Exit;
  if (Op.NodeType = 'kEq') or (Op.NodeType = 'kNeq') then
  begin
    AddValues(pNode.ChildByField('lhs'), Op, vuCompared);
    AddValues(pNode.ChildByField('rhs'), Op, vuCompared);
  end
  else if Op.NodeType = 'kIn' then
  begin
    var Elements:= pNode.ChildByField('rhs');
    if not Elements.IsNull and (Elements.NodeType = 'exprBrackets') then
      AddLabels(Elements, Op, vuCompared);
  end;
end;

{ [Command(cmdLoad)] on a method or class: the site is the name of what carries the attribute. }
procedure TValueUseCollector.AddAttributes(const pNode: TTSNode);
begin
  var Site:= pNode.Parent;
  if not Site.IsNull then
  begin
    var Name:= Site.ChildByField('name');
    if not Name.IsNull then
      Site:= Name;
  end;
  for var I:= 0 to pNode.NamedChildCount - 1 do
    if pNode.NamedChild(I).NodeType = 'exprCall' then
      AddArguments(pNode.NamedChild(I).ChildByField('args'), Site, vuAttribute);
end;

{ (Command: cmdLoad; Handler: DoLoad) in a table: the record is the site of all its values. }
procedure TValueUseCollector.AddRecordConst(const pNode: TTSNode);
begin
  for var I:= 0 to pNode.NamedChildCount - 1 do
  begin
    var Field:= pNode.NamedChild(I);
    if (Field.NodeType = 'recInitializerField') and (Field.NamedChildCount >= 2) then
      AddValues(Field.NamedChild(Field.NamedChildCount - 1), pNode, vuTable);
  end;
end;

procedure TValueUseCollector.Visit(const pNode: TTSNode);
begin
  var Kind:= pNode.NodeType;
  if Kind = 'rttiAttributes' then
  begin
    AddAttributes(pNode);
    Exit;
  end;
  if (Kind = 'assignment') or (Kind = 'varAssignDef') then
    AddAssignment(pNode)
  else if Kind = 'exprBinary' then
    AddComparison(pNode)
  else if Kind = 'caseLabel' then
    AddLabels(pNode, Default(TTSNode), vuCaseLabel)
  else if Kind = 'recInitializer' then
    AddRecordConst(pNode)
  else if (Kind = 'exprCall') and not IsCast(pNode) then
    AddArguments(pNode.ChildByField('args'), LeafOf(pNode), vuArgument)
  else if Kind = 'exprSubscript' then
    AddArguments(pNode.ChildByField('args'), LeafOf(pNode), vuIndex);
  for var I:= 0 to pNode.NamedChildCount - 1 do
    Visit(pNode.NamedChild(I));
end;

function TValueUseCollector.Rows: TArray<TValueUseRow>;
begin
  Result:= FRows.ToArray;
  TArray.Sort<TValueUseRow>(Result, TComparer<TValueUseRow>.Construct(
    function(const pLeft, pRight: TValueUseRow): Integer
    begin
      Result:= pLeft.Line - pRight.Line;
      if Result = 0 then
        Result:= pLeft.Col - pRight.Col;
    end));
end;

function HarvestValueUses(const pRoot: TTSNode; const pSource: TBytes): TArray<TValueUseRow>;
begin
  var Collector:= TValueUseCollector.Create(pSource);
  try
    Collector.Visit(pRoot);
    Result:= Collector.Rows;
  finally
    Collector.Free;
  end;
end;

end.
