unit DRagLint.Query.Flow.Fields;

{ 2.8 -- what a value given to a dataset field runs: OnValidate, OnChange, OnSetText, and OnDataChange of the data sources.

  The field is a component (`qryItemsAmount.AsFloat:= 1`), or it is named by its dataset: `qryItems.FieldByName('Amount')`,
  `qryItems['Amount']`, both also inside `with qryItems do`. Only a persistent field of a form file has handlers. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Types
  , DRagLint.Query.Flow.Scope
  , DRagLint.Query.Flow.Events
  , DRagLint.Query.Flow.LifeCycle
  ;

type
  /// <summary>Finds what field values run.</summary>
  /// <remarks>Not thread-safe. Reads the index and the sources, never writes them.</remarks>
  TFlowFields = class
  strict private
    FScope: TFlowScope;
    FPaths: TCallPaths;
    FEvents: TFlowEvents;
    FLifeCycle: TFlowLifeCycle;
    function IsNamed(ARoutine: TPathRoutine; const ANode: TTSNode; out AField: TFlowFieldRef): Boolean;
    function FieldAt(ARoutine: TPathRoutine; const ANode: TTSNode): TFlowFieldRef;
    procedure AddWrite(ARoutine: TPathRoutine; const AField: TFlowFieldRef; const AName: string; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
    procedure AddWrites(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>);
    procedure AddReads(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>);
  public
    /// <summary>Creates the finder.</summary>
    /// <param name="AScope">Types and names; must outlive this object.</param>
    /// <param name="AEvents">The event handlers of the project; must outlive this object.</param>
    /// <param name="ALifeCycle">Knows which object is a dataset; must outlive this object.</param>
    constructor Create(AScope: TFlowScope; AEvents: TFlowEvents; ALifeCycle: TFlowLifeCycle);
    /// <summary>Adds what the field values a routine sets and shows run.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <param name="ABase">Fills place and condition of a link.</param>
    /// <param name="ALinks">Receives the links.</param>
    procedure AddLinks(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>);
    /// <summary>Adds what `Clear` of a field runs.</summary>
    /// <param name="ARoutine">The routine that calls.</param>
    /// <param name="ACall">The call; another one adds nothing.</param>
    /// <param name="ANode">Its place in the parse tree.</param>
    /// <param name="ABase">A link with Line, Col and Condition filled.</param>
    /// <param name="ALinks">Receives the links.</param>
    procedure AddCall(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TPathNode; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the node kinds this unit reads; there is one table of them
  ;

const
  N_SUBSCRIPT = 'exprSubscript';
  QUOTE = '''';
  P_AS = 'As';
  P_VALUE = 'Value';
  P_TEXT = 'Text';
  P_FIELD_VALUES = 'FieldValues';
  P_FIELDS = 'Fields';
  M_CLEAR = 'Clear';
  M_FIELD_BY_NAME: array[0..1] of string = ('FieldByName', 'FindField');
  SHOWN_PROPS: array[0..1] of string = ('DisplayText', P_TEXT);
  E_VALIDATE = 'OnValidate';
  E_CHANGE = 'OnChange';
  E_SET_TEXT = 'OnSetText';
  E_GET_TEXT = 'OnGetText';
  E_DATA_CHANGE = 'OnDataChange';

constructor TFlowFields.Create(AScope: TFlowScope; AEvents: TFlowEvents; ALifeCycle: TFlowLifeCycle);
begin
  inherited Create;
  FScope:= AScope;
  FPaths:= AScope.Paths;
  FEvents:= AEvents;
  FLifeCycle:= ALifeCycle;
end;

{ A field that is named by its dataset. }
function TFlowFields.IsNamed(ARoutine: TPathRoutine; const ANode: TTSNode; out AField: TFlowFieldRef): Boolean;
begin
  AField:= Default(TFlowFieldRef);
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull or not MatchStr(LNode.NodeType, [V210_CALL, N_SUBSCRIPT]) then Exit(False);
  var LIsCall: Boolean:= LNode.NodeType = V210_CALL;
  var LEntity: TTSNode:= V210Unwrap(LNode.ChildByField(V210_F_ENTITY));
  var LArgs: TArray<TTSNode>:= V210Args(LNode);
  if LEntity.IsNull or (Length(LArgs) <> 1) then Exit(False);
  var LIsDot: Boolean:= LEntity.NodeType = V210_DOT;
  var LName: string:= FScope.Text(ARoutine, if LIsDot then LEntity.ChildByField(V210_F_RHS) else LEntity);
  var LByNumber: Boolean:= not LIsCall and SameText(LName, P_FIELDS);
  var LByMember: Boolean:= if LIsCall then MatchText(LName, M_FIELD_BY_NAME) else LByNumber or SameText(LName, P_FIELD_VALUES);
  if LIsCall and not LByMember then Exit(False);
  { qryItems['Amount'] names the dataset itself }
  var LReceiver: TTSNode:= if not LByMember then LEntity else if LIsDot then LEntity.ChildByField(V210_F_LHS) else Default(TTSNode);
  Result:= FLifeCycle.DataSetAt(ARoutine, LReceiver, LNode, AField.DataSet);
  AField.Shown:= FScope.Text(ARoutine, LArgs[0]);
  { qryItems.Params[0]: no field, a field is found by its name }
  if not LIsCall and not LByNumber and CharInSet(AField.Shown.Chars[0], ['0'..'9']) then Exit(False);
  if not LByNumber and AField.Shown.StartsWith(QUOTE) and AField.Shown.EndsWith(QUOTE) then AField.FieldName:= AField.Shown.DeQuotedString;
end;

function TFlowFields.FieldAt(ARoutine: TPathRoutine; const ANode: TTSNode): TFlowFieldRef;
var
  LValue: TTSNode;
begin
  if IsNamed(ARoutine, ANode, Result) then Exit;
  Result:= Default(TFlowFieldRef);
  Result.Component:= ANode;
  { F:= qryItems.FieldByName('Amount') }
  var LField: TFlowFieldRef;
  if (V210Unwrap(ANode).NodeType = V210_IDENT) and FScope.OnlyValue(ARoutine, FScope.Text(ARoutine, ANode), LValue) and
    IsNamed(ARoutine, LValue, LField) then Result:= LField;
end;

procedure TFlowFields.AddWrite(ARoutine: TPathRoutine; const AField: TFlowFieldRef; const AName: string; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
begin
  var LLink: TFlowLink:= ABase;
  LLink.Kind:= fkData;
  LLink.Via:= AName;
  { a handler of OnSetText takes the text over }
  if SameText(AName, P_TEXT) and (FEvents.AddFieldEvents(ARoutine, AField, [E_SET_TEXT], False, LLink, ALinks) <> feNone) then Exit;
  FEvents.AddFieldEvents(ARoutine, AField, [E_VALIDATE, E_CHANGE], True, LLink, ALinks);
end;

procedure TFlowFields.AddWrites(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>);
var
  LLocal: TFlowLocal;
  LField: TFlowFieldRef;
begin
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(FPaths.Body(ARoutine), V210_ASSIGN, LNodes);
    for var LNode: TTSNode in LNodes do
    begin
      var LLeft: TTSNode:= V210Unwrap(LNode.ChildByField(V210_F_LHS));
      if LLeft.IsNull or FPaths.IsDead(ARoutine, LNode) then Continue;
      if IsNamed(ARoutine, LLeft, LField) then
      begin
        AddWrite(ARoutine, LField, P_FIELD_VALUES, ABase(fkData, LNode), ALinks);
        Continue;
      end;
      var LIsDot: Boolean:= LLeft.NodeType = V210_DOT;
      var LName: string:= FScope.Text(ARoutine, if LIsDot then LLeft.ChildByField(V210_F_RHS) else LLeft);
      if not (StartsText(P_AS, LName) or MatchText(LName, [P_VALUE, P_TEXT])) then Continue;
      var LOwner: TTSNode:= Default(TTSNode);
      if LIsDot then LOwner:= LLeft.ChildByField(V210_F_LHS)
      else if (LLeft.NodeType = V210_IDENT) and not FScope.FindLocal(ARoutine, LName, LLocal) then
      begin
        { with qryItemsAmount do Value:= 1 }
        var LWiths: TArray<TTSNode>:= FScope.WithsAround(ARoutine, LLeft);
        if LWiths <> nil then LOwner:= LWiths[0];
      end;
      if not LOwner.IsNull then AddWrite(ARoutine, FieldAt(ARoutine, LOwner), LName, ABase(fkData, LNode), ALinks);
    end;
  finally
    LNodes.Free;
  end;
end;

{ S:= qryItemsNote.DisplayText }
procedure TFlowFields.AddReads(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>);
begin
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(FPaths.Body(ARoutine), V210_DOT, LNodes);
    for var LNode: TTSNode in LNodes do
    begin
      var LName: string:= FScope.Text(ARoutine, LNode.ChildByField(V210_F_RHS));
      if not MatchText(LName, SHOWN_PROPS) or FPaths.IsDead(ARoutine, LNode) or
        not LNode.Parent.IsNull and (LNode.Parent.NodeType = V210_ASSIGN) and V210Same(LNode.Parent.ChildByField(V210_F_LHS), LNode) then Continue;
      var LLink: TFlowLink:= ABase(fkData, LNode);
      LLink.Via:= LName;
      FEvents.AddFieldEvents(ARoutine, FieldAt(ARoutine, LNode.ChildByField(V210_F_LHS)), [E_GET_TEXT], False, LLink, ALinks);
    end;
  finally
    LNodes.Free;
  end;
end;

procedure TFlowFields.AddLinks(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>);
begin
  if FEvents.IsUsed(E_CHANGE) or FEvents.IsUsed(E_VALIDATE) or FEvents.IsUsed(E_SET_TEXT) or FEvents.IsUsed(E_DATA_CHANGE) then
    AddWrites(ARoutine, ABase, ALinks);
  if FEvents.IsUsed(E_GET_TEXT) then AddReads(ARoutine, ABase, ALinks);
end;

procedure TFlowFields.AddCall(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TPathNode; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
begin
  if not SameText(ACall.Name, M_CLEAR) or (ACall.TargetId <> 0) then Exit;
  var LDot: TTSNode:= ANode.Node.Parent;
  if LDot.IsNull or (LDot.NodeType <> V210_DOT) or not V210Same(LDot.ChildByField(V210_F_RHS), ANode.Node) then Exit;
  AddWrite(ARoutine, FieldAt(ARoutine, LDot.ChildByField(V210_F_LHS)), M_CLEAR, ABase, ALinks);
end;

end.
