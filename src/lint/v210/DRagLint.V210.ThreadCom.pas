unit DRagLint.V210.ThreadCom;

{ COM is initialised per thread. The VCL does it for the main thread only, so a worker that creates a COM object without
  CoInitialize gets EOleSysError "CoInitialize has not been called". }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a COM object created in a worker thread that never initialises COM.</summary>
  RULE_THREAD_COM_NO_INIT = 'thread-com-without-coinitialize';

/// <summary>Finds a COM object, an ADO component or an MSXML document created in TThread.Execute or in the body of
/// TThread.CreateAnonymousThread, in a unit that never initialises COM.</summary>
/// <param name="AUnit">The parsed unit; an index proves threads that descend from a class of another unit.</param>
/// <returns>One finding per creation. Silent when the unit mentions CoInitialize, CoInitializeEx or OleInitialize anywhere, when
/// Execute calls inherited, inside an anonymous method of Execute, and for XML documents when the unit names a DOM vendor.</returns>
function CheckThreadCom(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Lint.RefTypeRules
  , DRagLint.V151.CMP.Support
  ;

const
  N_CALL = 'exprCall';
  F_ENTITY = 'entity';
  THREAD_CLASS = 'TThread';
  METHOD_PARTS = 2;
  COM_CALLS: array[0..4] of string = ('createoleobject', 'createcomobject', 'createremotecomobject', 'getactiveoleobject', 'cocreateinstance');
  XML_CALLS: array[0..2] of string = ('loadxmldocument', 'loadxmldata', 'newxmldocument');
  ADO_CLASSES: array[0..5] of string = ('tadoconnection', 'tadoquery', 'tadotable', 'tadostoredproc', 'tadocommand', 'tadodataset');
  MSG_COM = '%s uses COM in a worker thread, and this unit never calls CoInitialize: the call raises EOleSysError. ' +
    'Call CoInitialize(nil) at the start of the thread and CoUninitialize at its end';

{ True when the call creates a COM object; AXml when it is an XML document, which another DOM vendor may serve. }
function CreatesCom(AUnit: TBugShapeUnit; const ACall: TTSNode; out AXml: Boolean): Boolean;
begin
  var LEntity: TTSNode:= ACall.ChildByField(F_ENTITY);
  var LName: string:= CmpLeaf(AUnit.Key(LEntity));
  AXml:= MatchStr(LName, XML_CALLS);
  Result:= AXml or MatchStr(LName, COM_CALLS);
  if Result or (LName <> 'create') or (LEntity.NodeType <> 'exprDot') then Exit;
  var LClass: string:= CmpLeaf(AUnit.Key(LEntity.ChildByField('lhs')));
  AXml:= LClass = 'txmldocument';
  Result:= AXml or MatchStr(LClass, ADO_CLASSES);
end;

{ True when AClass, lower case, is declared here as a direct thread or is a thread in the index. }
function IsThread(AUnit: TBugShapeUnit; const AClass: string): Boolean;
begin
  for var LClass: TTSNode in AUnit.Nodes('declClass') do
  begin
    var LParent: TTSNode:= TBugShapeUnit.ChildOfType(LClass, 'typeref');
    if (AUnit.ClassKey(LClass) = AClass) and (not LParent.IsNull) and SameText(CmpLeaf(AUnit.Key(LParent)), THREAD_CLASS) then Exit(True);
  end;
  Result:= AUnit.Reader.Ready and (AUnit.Reader.Descends(AClass, THREAD_CLASS) = tdYes);
end;

{ True for the method `TFoo.Execute` of a thread class that does not call inherited. }
function IsThreadBody(AUnit: TBugShapeUnit; const ARoutine: TTSNode): Boolean;
begin
  var LHeader: TTSNode:= TBugShapeUnit.ChildOfType(ARoutine, 'declProc');
  if LHeader.IsNull then Exit(False);
  var LName: TTSNode:= TBugShapeUnit.ChildOfType(LHeader, 'genericDot');
  if LName.IsNull then Exit(False);
  var LParts: TArray<string>:= AUnit.Key(LName).Split(['.']);
  Result:= (Length(LParts) = METHOD_PARTS) and (LParts[1] = 'execute') and IsThread(AUnit, LParts[0])
    and not AUnit.Key(TBugShapeUnit.ChildOfType(ARoutine, 'block')).Contains('inherited');
end;

{ True when the call runs in a worker thread: directly in Execute, or in the method given to CreateAnonymousThread. }
function InWorker(AUnit: TBugShapeUnit; const ACall: TTSNode): Boolean;
begin
  var LNode: TTSNode:= ACall.Parent;
  while not LNode.IsNull do
  begin
    if LNode.NodeType = 'defProc' then Exit(IsThreadBody(AUnit, LNode));
    if LNode.NodeType = 'lambda' then
    begin
      LNode:= LNode.Parent;
      if LNode.NodeType = 'exprArgs' then LNode:= LNode.Parent;
      Exit((LNode.NodeType = N_CALL) and (CmpLeaf(AUnit.Key(LNode.ChildByField(F_ENTITY))) = 'createanonymousthread'));
    end;
    LNode:= LNode.Parent;
  end;
  Result:= False;
end;

function CheckThreadCom(AUnit: TBugShapeUnit): TArray<TLintFinding>;
var
  LXml: Boolean;
begin
  Result:= nil;
  for var LCall: TTSNode in AUnit.Nodes(N_CALL) do
  begin
    if not (CreatesCom(AUnit, LCall, LXml) and InWorker(AUnit, LCall)) then Continue;
    if AUnit.SourceHas('coinitialize') or AUnit.SourceHas('oleinitialize') then Exit(nil);
    if LXml and (AUnit.SourceHas('domvendor') or AUnit.SourceHas('omnixml') or AUnit.SourceHas('adomxml')) then Continue;
    Result:= Result + [AUnit.Finding(RULE_THREAD_COM_NO_INIT, LCall, Format(MSG_COM, [AUnit.Text(LCall.ChildByField(F_ENTITY))]))];
  end;
end;

end.
