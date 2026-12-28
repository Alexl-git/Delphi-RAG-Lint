unit DRagLint.V290.HandOver;

{ Write, then signal: a thread stores a value in a unit-level variable and then sets an event, posts a message or queues a method.
  The signal orders the two threads, so a reader that waits for it first needs no lock. }

interface

uses
  TreeSitter
  , DRagLint.V151.Api
  , DRagLint.V151.THRB.Support
  ;

/// <summary>True when a write of thread code is handed over by a signal and every reader waits for that signal.</summary>
/// <param name="ACtx">The file being linted; needs a project index.</param>
/// <param name="AFile">The parsed unit; not owned.</param>
/// <param name="ARoutine">The routine that holds the write.</param>
/// <param name="ARoot">The Execute that started the thread; it and ARoutine read their own value.</param>
/// <param name="AWrite">The written identifier, a unit-level variable of the unit.</param>
/// <returns>False when the routine gives no signal after its last write of the variable, when one reader does not wait for that
/// signal, when nothing reads the variable, and when the index has no references of the unit.</returns>
/// <remarks>Signals: X.SetEvent, SetEvent(X), ReleaseSemaphore(X, ..), PostMessage(H, Msg, ..), Queue, ForceQueue and Synchronize. A reader
/// waits with X.WaitFor or WaitForSingleObject(X, ..): with no limit in a statement before the read, or in a condition that
/// tests for the signalled state. It also counts as waiting inside the message method of Msg and inside the queued method.
/// X is a unit-level variable, or a field when the reader is a method of the same class. A routine that the thread calls
/// again before the reader took the value is not seen.</remarks>
function IsHandedOver(const ACtx: TV151FileCtx; const AFile: TThrbFile; const ARoutine, ARoot, AWrite: TTSNode): Boolean;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Collections
  , DRagLint.Core.Model
  ;

const
  N_ROUTINE = 'defProc';
  N_LAMBDA = 'lambda';
  N_CALL = 'exprCall';
  N_IDENT = 'identifier';
  F_HEADER = 'header';
  F_NAME = 'name';
  F_CONDITION = 'condition';
  F_THEN = 'then';
  IMPLEMENTATION_ONLY = 'implementation';
  LISTS: array[0..1] of string = ('block', 'statements');
  IFS: array[0..1] of string = ('if', 'ifElse');
  LOOPS: array[0..3] of string = ('while', 'repeat', 'for', 'foreach');
  QUEUES: array[0..5] of string = ('queue', 'forcequeue', 'synchronize', 'tthread.queue', 'tthread.forcequeue', 'tthread.synchronize');
  RE_EVENT = '^(?:self\.)?(\w+)\.setevent(?:\(\))?;?$|^(?:winapi\.windows\.|windows\.)?(?:setevent|releasesemaphore)\((?:self\.)?(\w+)(?:\.handle)?[,)]';
  RE_MESSAGE = '^(?:winapi\.windows\.|windows\.)?postmessage\([^,]*,(\w+),';
  RE_GUARD = '^(?:assigned\((?:self\.)?(\w+)\)|(?:self\.)?(\w+)<>nil)$';
  { %s: the event, with or without Self }
  RE_WAIT = '(?:(?:self\.)?%0:s\.waitfor(?:\([^()]*\))?|(?:winapi\.windows\.|windows\.)?waitforsingleobject\((?:self\.)?%0:s(?:\.handle)?,[^()]*\))';
  RE_WAIT_FOREVER = '^(?:(?:self\.)?%0:s\.waitfor(?:\((?:infinite)?\))?|(?:winapi\.windows\.|windows\.)?waitforsingleobject\((?:self\.)?%0:s(?:\.handle)?,infinite\));?$';
  RE_SIGNALLED = '(?:twaitresult\.)?(?:wrsignaled|wait_object_0)';

type
  TSignalKind = (sgEvent, sgMessage, sgQueue);

  { What the thread does after the write. }
  TSignal = record
    Kind: TSignalKind;
    Name: string;  // the event, the message constant or the queued method, lower case; '' for an anonymous method
    Node: TTSNode;
  end;

function Squeezed(const AFile: TThrbFile; const ANode: TTSNode): string;
begin
  Result:= TRegEx.Replace(LowerCase(AFile.Text(ANode)), '\s+', '');
end;

function IsInside(const ANode, AOuter: TTSNode): Boolean;
begin
  Result:= (not AOuter.IsNull) and (ANode.StartByte >= AOuter.StartByte) and (ANode.EndByte <= AOuter.EndByte);
end;

{ The routine or anonymous method around ANode. }
function CodeAround(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.Parent;
  while not Result.IsNull and not MatchStr(Result.NodeType, [N_ROUTINE, N_LAMBDA]) do Result:= Result.Parent;
end;

function RoutineName(const AFile: TThrbFile; const ARoutine: TTSNode): string;
begin
  Result:= if ARoutine.NodeType = N_ROUTINE then AFile.Canon(ARoutine.ChildByField(F_HEADER).ChildByField(F_NAME)) else '';
end;

{ The first group of a match that is not empty. }
function FirstGroup(const AText, APattern: string): string;
begin
  Result:= '';
  var LMatch: TMatch:= TRegEx.Match(AText, APattern);
  for var I: Integer:= 1 to LMatch.Groups.Count - 1 do
    if LMatch.Groups[I].Length > 0 then Exit(LMatch.Groups[I].Value);
end;

{ Queue, ForceQueue or Synchronize; Name stays '' for an anonymous method. }
function ReadQueue(const AFile: TThrbFile; var ASignal: TSignal): Boolean;
begin
  if (ASignal.Node.NodeType <> N_CALL) or not MatchStr(AFile.Canon(ASignal.Node.ChildByField('entity')), QUEUES) then Exit(False);
  var LArgs: TTSNode:= ASignal.Node.ChildByField('args');
  if LArgs.IsNull or (LArgs.NamedChildCount = 0) then Exit(False);
  ASignal.Kind:= sgQueue;
  var LLast: TTSNode:= LArgs.NamedChild(LArgs.NamedChildCount - 1);
  if LLast.NodeType <> N_LAMBDA then ASignal.Name:= ThrbLeaf(AFile.Canon(LLast));
  Result:= True;
end;

{ True for a statement that gives a signal, also behind `if Assigned(X) then`. }
function ReadSignal(const AFile: TThrbFile; const AStatement: TTSNode; out ASignal: TSignal): Boolean;
begin
  ASignal:= Default(TSignal);
  if AStatement.NodeType = 'if' then
  begin
    var LGuard: string:= FirstGroup(Squeezed(AFile, AStatement.ChildByField(F_CONDITION)), RE_GUARD);
    Exit((LGuard <> '') and ReadSignal(AFile, AStatement.ChildByField(F_THEN), ASignal) and (ASignal.Kind = sgEvent) and (ASignal.Name = LGuard));
  end;
  if (AStatement.NodeType <> 'statement') or (AStatement.NamedChildCount = 0) then Exit(False);
  ASignal.Node:= AStatement.NamedChild(0);
  var LText: string:= Squeezed(AFile, AStatement);
  ASignal.Name:= FirstGroup(LText, RE_EVENT);
  if ASignal.Name <> '' then Exit(True);
  ASignal.Kind:= sgMessage;
  ASignal.Name:= FirstGroup(LText, RE_MESSAGE);
  Result:= (ASignal.Name <> '') or ReadQueue(AFile, ASignal);
end;

{ True when AIdent is the target of an assignment. }
function IsWritten(const AIdent: TTSNode): Boolean;
begin
  var LParent: TTSNode:= AIdent.Parent;
  Result:= (LParent.NodeType = 'assignment') and ThrbSameNode(LParent.ChildByField('lhs'), AIdent);
end;

{ The signal after AWrite in the same statement list, when the routine writes the variable for the last time before it. }
function SignalAfter(const AFile: TThrbFile; const ARoutine, AWrite: TTSNode; out ASignal: TSignal): Boolean;
begin
  Result:= False;
  ASignal:= Default(TSignal);
  var LStatement: TTSNode:= AWrite;
  while not LStatement.IsNull and not MatchStr(LStatement.Parent.NodeType, LISTS) do LStatement:= LStatement.Parent;
  if LStatement.IsNull then Exit;
  var LOuter: TTSNode:= LStatement.Parent;
  while not LOuter.IsNull and (LOuter.StartByte > ARoutine.StartByte) do
  begin
    if MatchStr(LOuter.NodeType, LOOPS) then Exit; { the next round writes again }
    LOuter:= LOuter.Parent;
  end;
  var LList: TTSNode:= LStatement.Parent;
  for var I: Integer:= 0 to LList.NamedChildCount - 1 do
    if (LList.NamedChild(I).StartByte >= LStatement.EndByte) and ReadSignal(AFile, LList.NamedChild(I), ASignal) then
    begin
      Result:= True;
      Break;
    end;
  if not Result then Exit;
  var LName: string:= AFile.Canon(AWrite);
  for var LNode: TTSNode in AFile.Nodes do
    if (LNode.NodeType = N_IDENT) and (LNode.StartByte > ASignal.Node.StartByte) and IsInside(LNode, ARoutine) and (AFile.Canon(LNode) = LName) and IsWritten(LNode) then Exit(False);
end;

function IsLeaving(const AFile: TThrbFile; const ABranch: TTSNode): Boolean;
begin
  Result:= TRegEx.IsMatch(Squeezed(AFile, ABranch), '^(?:begin)?(?:exit(?:\(.*\))?|raise.*?);?(?:end;?)?$');
end;

{ True when code before ARead waits for AEvent, on every way to it. }
function WaitsBefore(const AFile: TThrbFile; const ARead: TTSNode; const AEvent: string): Boolean;

  function IsTest(const AIf: TTSNode; const AOperator: string): Boolean;
  begin
    Result:= MatchStr(AIf.NodeType, IFS)
      and TRegEx.IsMatch(Squeezed(AFile, AIf.ChildByField(F_CONDITION)), '^' + Format(RE_WAIT, [AEvent]) + AOperator + RE_SIGNALLED + '$');
  end;

begin
  Result:= False;
  var LNode: TTSNode:= ARead;
  while not LNode.IsNull and not MatchStr(LNode.NodeType, [N_ROUTINE, N_LAMBDA]) do
  begin
    var LParent: TTSNode:= LNode.Parent;
    if LParent.IsNull then Exit;
    if IsTest(LParent, '=') and IsInside(LNode, LParent.ChildByField(F_THEN)) then Exit(True);
    if MatchStr(LParent.NodeType, LISTS) then
      for var I: Integer:= 0 to LParent.NamedChildCount - 1 do
      begin
        var LBefore: TTSNode:= LParent.NamedChild(I);
        if LBefore.StartByte >= LNode.StartByte then Break;
        if (LBefore.NodeType = 'statement') and TRegEx.IsMatch(Squeezed(AFile, LBefore), Format(RE_WAIT_FOREVER, [AEvent])) then Exit(True);
        if (LBefore.NodeType = 'if') and IsTest(LBefore, '<>') and IsLeaving(AFile, LBefore.ChildByField(F_THEN)) then Exit(True);
      end;
    LNode:= LParent;
  end;
end;

{ True when the class of the method ARoutine declares it with `message AMessage`. }
function HandlesMessage(const AFile: TThrbFile; const ARoutine: TTSNode; const AMessage: string): Boolean;
begin
  Result:= False;
  var LName: string:= RoutineName(AFile, ARoutine);
  for var LNode: TTSNode in AFile.Nodes do
  begin
    if (LNode.NodeType <> 'declProc') or (AFile.Canon(LNode.ChildByField(F_NAME)) <> ThrbLeaf(LName)) then Continue;
    var LType: TTSNode:= LNode.Parent;
    while not LType.IsNull and (LType.NodeType <> 'declType') do LType:= LType.Parent;
    if not LType.IsNull and (AFile.Canon(LType.ChildByField(F_NAME)) = ThrbLeaf(ThrbReceiver(LName))) then
      Exit(EndsStr('message' + AMessage + ';', Squeezed(AFile, LNode)));
  end;
end;

{ True when an own name of the code around ANode hides AName. }
function IsHidden(const AFile: TThrbFile; const ANode: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  var LNames: TList<string>:= TList<string>.Create;
  try
    var LCode: TTSNode:= CodeAround(ANode);
    while not LCode.IsNull do
    begin
      ThrbDeclaredNames(AFile, LCode, LNames);
      LCode:= CodeAround(LCode);
    end;
    Result:= LNames.Contains(AName);
  finally
    LNames.Free;
  end;
end;

{ True when ARead of AReader comes after ASignal, which ARoutine of AFile gives. }
function ReadsAfter(const AFile, AReader: TThrbFile; const ASignal: TSignal; const ARoutine, ARead: TTSNode): Boolean;
begin
  var LCode: TTSNode:= CodeAround(ARead);
  if LCode.IsNull then Exit(False);
  case ASignal.Kind of
    sgMessage:
      Result:= HandlesMessage(AReader, LCode, ASignal.Name);
    sgQueue:
      Result:= (AFile = AReader) and (if ASignal.Name = '' then IsInside(ARead, ASignal.Node) else ThrbLeaf(RoutineName(AFile, LCode)) = ASignal.Name);
  else
    { a field belongs to one object: only a method of the same class can wait for it }
    var LIsSameEvent: Boolean:= if AFile.IsGlobal(ASignal.Name) then (AFile = AReader) or not AReader.IsGlobal(ASignal.Name)
      else (AFile = AReader) and (ThrbReceiver(RoutineName(AReader, LCode)) <> '')
        and (ThrbReceiver(RoutineName(AReader, LCode)) = ThrbReceiver(RoutineName(AFile, ARoutine)));
    Result:= LIsSameEvent and not IsHidden(AReader, ARead, ASignal.Name) and WaitsBefore(AReader, ARead, ASignal.Name);
  end;
end;

{ The other files that name the variable; False when the index keeps no references, so nobody can tell. }
function OtherFiles(const ACtx: TV151FileCtx; const AName: string; out AFileIds: TArray<Int64>): Boolean;
begin
  AFileIds:= nil;
  var LIsPublic: Boolean:= True;
  for var LSymbol: TSymbol in ACtx.Store.FindSymbolsByFile(ACtx.Path) do
    if (LSymbol.Kind = skVarDecl) and SameText(LSymbol.Name, AName) and SameText(LSymbol.Section, IMPLEMENTATION_ONLY) then LIsPublic:= False;
  if not LIsPublic then Exit(True);
  Result:= False;
  for var LRef: TReference in ACtx.Store.FindRefsNamingInFiles(ACtx.Store.GetAllFileIds, [AName]) do
    if LRef.FileId = ACtx.FileId then Result:= True
    else if not TArray.Contains<Int64>(AFileIds, LRef.FileId) then AFileIds:= AFileIds + [LRef.FileId];
end;

function IsHandedOver(const ACtx: TV151FileCtx; const AFile: TThrbFile; const ARoutine, ARoot, AWrite: TTSNode): Boolean;
var
  LSignal: TSignal;
  LName: string;
  LReads: Integer;

  { False when a read of AReader does not wait. }
  function AllWait(const AReader: TThrbFile): Boolean;
  begin
    for var LNode: TTSNode in AReader.Nodes do
    begin
      if (LNode.NodeType <> N_IDENT) or (AReader.Canon(LNode) <> LName) or IsWritten(LNode) or MatchStr(LNode.Parent.NodeType, ['declVar', 'varDef']) then Continue;
      var LCode: TTSNode:= CodeAround(LNode);
      if IsHidden(AReader, LNode, LName) then Continue;
      if (AReader = AFile) and not LCode.IsNull and (ThrbSameNode(LCode, ARoutine) or ThrbSameNode(LCode, ARoot)) then Continue;
      Inc(LReads);
      if not ReadsAfter(AFile, AReader, LSignal, ARoutine, LNode) then Exit(False);
    end;
    Result:= True;
  end;

begin
  Result:= False;
  var LFileIds: TArray<Int64>;
  if not SignalAfter(AFile, ARoutine, AWrite, LSignal) then Exit;
  LName:= AFile.Canon(AWrite);
  LReads:= 0;
  if not AllWait(AFile) or not OtherFiles(ACtx, LName, LFileIds) then Exit;
  for var LFileId: Int64 in LFileIds do
  begin
    var LReader: TThrbFile:= TThrbFile.Create(ACtx.Store.GetFilePath(LFileId), ACtx.Store, LFileId, ACtx.LibStore);
    try
      if not LReader.Ok then Exit;
      { a variable of its own with the same name }
      if not LReader.IsGlobal(LName) and not AllWait(LReader) then Exit;
    finally
      LReader.Free;
    end;
  end;
  Result:= LReads > 0;
end;

end.
