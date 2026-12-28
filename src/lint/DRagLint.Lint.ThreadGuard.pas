unit DRagLint.Lint.ThreadGuard;

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , DRagLint.Lint.RefTypeRules
  ;

type
  /// <summary>Answers for a thread body without a try..except of its own: can an exception leave it, and does anybody look at the
  /// exception the thread keeps?</summary>
  /// <remarks>Every True is proved from the source and the index; whatever is not known answers False. Reads other units through
  /// TAstParseCache. Not thread-safe; make one for each file and free it.</remarks>
  TThreadGuard = class
  private type
    { One parsed unit. }
    TView = record
      Path  : string ;
      Src   : TBytes ;
      Root  : TTSNode;
      FileId: Int64  ;
      function Text(const N: TTSNode): string;
    end;
  private
    FStore  : ISymbolStore;
    FLibrary: ISymbolStore;
    FOwn    : TView;
    FBusy   : TList<Int64>;  { the routines on the way down }
    FImports: TDictionary<string, Boolean>;  { name -> Windows declares it }
    FReaders: TObjectDictionary<Int64, TExprTypeReader>;
    function ViewOf(AFileId: Int64; out AView: TView): Boolean;
    function ReaderOf(const AView: TView): TExprTypeReader;
    function Quiet(const AView: TView; const N: TTSNode): Boolean;
    function QuietKids(const AView: TView; const N: TTSNode): Boolean;
    function QuietTry(const AView: TView; const ATry: TTSNode): Boolean;
    function QuietCall(const AView: TView; const ACall: TTSNode): Boolean;
    function QuietName(const AView: TView; const AName: TTSNode; ACalled: Boolean): Boolean;
    function QuietForeign(const AView: TView; const AName: TTSNode; ACalled: Boolean; AWithUnit: Boolean = False): Boolean;
    function QuietRoutine(const ARoutine: TSymbol): Boolean;
    function IsPlainArray(const AView: TView; const AName: TTSNode): Boolean;
    function IsWindowsCall(const AName: string): Boolean;
    function IsWaitObject(const AView: TView; const AReceiver: TTSNode): Boolean;
    function Installs(const AView: TView; const N: TTSNode; const AClass, AHandler: string): Boolean;
    function Reads(const AView: TView; const N: TTSNode; const AClass: string; const AViews: TArray<TView>): Boolean;
    function IsThe(const AView: TView; const AType, AClass: string): Boolean;
  public
    /// <summary>Opens the unit with the threads.</summary>
    /// <param name="AFile">The unit.</param>
    /// <param name="AStore">The index of the project; nil makes every answer False but the one for an empty body.</param>
    /// <param name="AFileId">The unit's id in AStore.</param>
    /// <param name="ALibrary">The platform library; may be nil.</param>
    constructor Create(const AFile: string; const AStore: ISymbolStore; AFileId: Int64; const ALibrary: ISymbolStore);
    /// <summary>Frees the readers.</summary>
    destructor Destroy; override;
    /// <summary>Can no exception leave the body?</summary>
    /// <param name="ABody">The block of the Execute method or of the anonymous method.</param>
    /// <returns>True when the body holds only plain statements, Windows calls that report by a result, waits for events, and calls of
    /// routines that catch every exception themselves or hold nothing else either.</returns>
    /// <remarks>A nil object, a full memory and a wrong pointer are not looked for.</remarks>
    function Contained(const ABody: TTSNode): Boolean;
    /// <summary>Does the program look at FatalException of the threads of a class?</summary>
    /// <param name="AClass">The thread class of the unit, any case.</param>
    /// <returns>True when a method of the class, an OnTerminate handler given to one of its objects, or code with a variable of
    /// the class reads the property. Another thread class of the unit does not count.</returns>
    function Watched(const AClass: string): Boolean;
  end;

implementation

uses
  System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.StrUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.InReach
  , DRagLint.Lint.QueryRules
  ;

const
  MAX_DEPTH  = 4;   { calls below the thread body }
  MAX_VIEWS  = 40;  { units that name the thread class }
  FATAL      = 'fatalexception';
  ON_END     = 'onterminate';
  THREAD     = 'tthread';
  { Windows routines and language routines that report by a result, and members of TThread that only set or read a flag. }
  QUIET_CALLS: array[0..68] of string = (
    'sleep', 'sleepex', 'postmessage', 'postmessagew', 'postthreadmessage', 'waitforsingleobject', 'waitforsingleobjectex',
    'waitformultipleobjects', 'waitformultipleobjectsex', 'msgwaitformultipleobjects', 'setevent', 'resetevent', 'pulseevent',
    'closehandle', 'getlasterror', 'setlasterror', 'gettickcount', 'gettickcount64', 'getcurrentprocess', 'getcurrentthread',
    'getcurrentthreadid', 'getcurrentprocessid', 'getexitcodeprocess', 'getexitcodethread', 'terminateprocess', 'exitprocess',
    'outputdebugstring', 'queryperformancecounter', 'coinitialize', 'coinitializeex', 'couninitialize', 'namethreadfordebugging',
    'terminate', 'inc', 'dec', 'sizeof', 'assigned', 'ord', 'exit', 'readfile', 'writefile', 'createevent', 'connectnamedpipe',
    'disconnectnamedpipe', 'length', 'high', 'low', 'setlength', 'move', 'fillchar', 'zeromemory', 'copymemory', 'chr', 'succ', 'pred',
    'abs', 'min', 'max', 'trim', 'pos', 'copy', 'inttostr', 'sametext', 'comparetext', 'lowercase', 'uppercase', 'odd', 'break', 'continue');
  QUIET_NAMES: array[0..12] of string = (
    'terminated', 'freeonterminate', 'returnvalue', 'threadid', 'result', 'self', 'true', 'false', 'nil', 'exit', 'break', 'continue',
    'mainthreadid');
  QUIET_CASTS: array[0..11] of string = (
    'pchar', 'pwidechar', 'pansichar', 'integer', 'cardinal', 'dword', 'thandle', 'wparam', 'lparam', 'nativeint', 'nativeuint', 'pointer');
  QUIET_UNITS: array[0..5] of string = ('winapi.windows', 'windows', 'winapi.activex', 'activex', 'system.classes', 'classes');
  POSTS      : array[0..1] of string = ('queue', 'forcequeue');
  WAITS      : array[0..7] of string = ('setevent', 'resetevent', 'waitfor', 'enter', 'leave', 'acquire', 'release', 'tryenter');
  WAIT_TYPES : array[0..4] of string = ('tevent', 'tsimpleevent', 'tlightweightevent', 'tsemaphore', 'tcriticalsection');
  FLAG_CLASSES: array[0..1] of string = ('TInterlocked', 'TMonitor');
  PLAIN_ARRAYS = '^(?:packed)?(?:array\b|tbytes$|tarray<|string$|ansistring$|rawbytestring$|unicodestring$|pchar$|pansichar$|pbyte$)';
  WINDOWS_UNIT = '\winapi.';
  { what runs code nobody sees in the source, or raises by itself }
  LOUD_NODES : array[0..8] of string = ('raise', 'asm', 'with', 'foreach', 'exprDeref', 'exprTpl', 'inherited', 'ERROR', 'exprBrackets');
  PLAIN_NODES: array[0..12] of string = ('lambda', 'defProc', 'typeref', 'type', 'comment', 'literalNumber', 'literalString',
    'literalChar', 'declVars', 'declConsts', 'label', 'goto', 'pp');
  ROUTINES   = [skProcedure, skFunction, skMethod];
  VARIABLES  = [skField, skVarDecl, skLocalVar, skParam];
  FIXED_NAMES = [skConstDecl, skEnumValue, skClass, skRecord, skEnum, skTypeAlias, skInterface, skUnit, skClassRef];

function LeafOf(const AText: string): string;
begin
  Result:= LowerCase(AText.Substring(AText.LastIndexOf('.') + 1).Trim);
end;

{ The defProc around N; a null node at unit level. }
function RoutineOf(const N: TTSNode): TTSNode;
begin
  Result:= N;
  while not Result.IsNull and (Result.NodeType <> 'defProc') do Result:= Result.Parent;
end;

{ The routine whose header stands in a line. }
function RoutineAtLine(const N: TTSNode; ALine: Integer): TTSNode;
begin
  Result:= Default(TTSNode);
  if (Integer(N.StartPoint.Row) + 1 > ALine) or (Integer(N.EndPoint.Row) + 1 < ALine) then Exit;
  if (N.NodeType = 'defProc') and (Integer(N.StartPoint.Row) + 1 = ALine) then Exit(N);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
  begin
    Result:= RoutineAtLine(N.NamedChild(I), ALine);
    if not Result.IsNull then Exit;
  end;
end;

function HoldsRaise(const N: TTSNode): Boolean;
begin
  if N.NodeType = 'raise' then Exit(True);
  Result:= False;
  if N.NodeType = 'lambda' then Exit;
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if HoldsRaise(N.NamedChild(I)) then Exit(True);
end;

function TThreadGuard.TView.Text(const N: TTSNode): string;
begin
  if N.IsNull then Exit('');
  Result:= TEncoding.UTF8.GetString(Src, Integer(N.StartByte), Integer(N.EndByte) - Integer(N.StartByte));
end;

constructor TThreadGuard.Create(const AFile: string; const AStore: ISymbolStore; AFileId: Int64; const ALibrary: ISymbolStore);
begin
  inherited Create;
  FStore  := AStore;
  FLibrary:= ALibrary;
  FBusy   := TList<Int64>.Create;
  FImports:= TDictionary<string, Boolean>.Create;
  FReaders:= TObjectDictionary<Int64, TExprTypeReader>.Create([doOwnsValues]);
  var Parsed: TParsedFile:= TAstParseCache.Get(AFile);
  FOwn.Path  := AFile;
  FOwn.Src   := Parsed.Src;
  FOwn.FileId:= AFileId;
  if Parsed.Tree <> nil then FOwn.Root:= Parsed.Tree.RootNode;
end;

destructor TThreadGuard.Destroy;
begin
  FReaders.Free;
  FImports.Free;
  FBusy.Free;
  inherited Destroy;
end;

function TThreadGuard.ViewOf(AFileId: Int64; out AView: TView): Boolean;
begin
  AView:= FOwn;
  if AFileId = FOwn.FileId then Exit(not FOwn.Root.IsNull);
  AView:= Default(TView);
  AView.Path:= FStore.GetFilePath(AFileId);
  Result:= (AView.Path <> '') and FileExists(AView.Path);
  if not Result then Exit;
  var Parsed: TParsedFile:= TAstParseCache.Get(AView.Path);
  if Parsed.Tree = nil then Exit(False);
  AView.Src   := Parsed.Src;
  AView.Root  := Parsed.Tree.RootNode;
  AView.FileId:= AFileId;
end;

function TThreadGuard.ReaderOf(const AView: TView): TExprTypeReader;
begin
  if FReaders.TryGetValue(AView.FileId, Result) then Exit;
  Result:= TExprTypeReader.Create(FStore, FLibrary, AView.FileId, AView.Src);
  FReaders.Add(AView.FileId, Result);
end;

function TThreadGuard.Contained(const ABody: TTSNode): Boolean;
begin
  if ABody.IsNull then Exit(False);
  FBusy.Clear;
  Result:= Quiet(FOwn, ABody);
end;

function TThreadGuard.QuietKids(const AView: TView; const N: TTSNode): Boolean;
begin
  Result:= True;
  if N.IsNull then Exit;  { a call without arguments }
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if not Quiet(AView, N.NamedChild(I)) then Exit(False);
end;

function TThreadGuard.Quiet(const AView: TView; const N: TTSNode): Boolean;  // dl:ok too-many-exit-points@4967 -- REVIEWED 2026-12-27 R3: one exit per kind of node or per reason; joined they would be one condition nobody can read
begin
  if N.IsNull then Exit(True);
  var Kind: string:= N.NodeType;
  if MatchStr(Kind, PLAIN_NODES) then Exit(True);
  if MatchStr(Kind, LOUD_NODES) then Exit(False);
  if Kind = 'identifier' then Exit(QuietName(AView, N, {ACalled=}False));
  if Kind = 'exprCall' then Exit(QuietCall(AView, N));
  if Kind = 'try' then Exit(QuietTry(AView, N));
  if (Kind = 'statement') and (N.NamedChildCount = 1) and MatchStr(N.NamedChild(0).NodeType, ['identifier', 'exprDot']) then
    Exit(QuietCall(AView, N.NamedChild(0)));
  if Kind = 'exprDot' then
    Exit(MatchText(AView.Text(N.ChildByField('lhs')), QUIET_UNITS) and QuietForeign(AView, N.ChildByField('rhs'), {ACalled=}False, {AWithUnit=}True)
      or Quiet(AView, N.ChildByField('lhs')) and QuietName(AView, N.ChildByField('rhs'), {ACalled=}False));
  if Kind = 'exprSubscript' then
    Exit(IsPlainArray(AView, N.ChildByField('entity')) and QuietKids(AView, N.ChildByField('args')));
  if MatchStr(Kind, ['exprBinary', 'exprUnary'])
    and MatchStr(N.ChildByField('operator').NodeType, ['kDiv', 'kMod', 'kFdiv', 'kAs', 'kHat', 'kIn']) then Exit(False);
  if MatchStr(Kind, ['varAssignDef', 'varDef', 'constInline']) then Exit(N.NamedChildCount <= 2);
  Result:= QuietKids(AView, N);
end;

{ A try..except keeps everything in when it catches every class and no handler raises; a try..finally keeps nothing in. }
function TThreadGuard.QuietTry(const AView: TView; const ATry: TTSNode): Boolean;
const
  ALL_CLASSES = '^on\s+(?:\w+\s*:\s*)?(?:System\.)?(?:SysUtils\.)?(?:Exception|TObject)\s+do\b';
begin
  var Handles: Boolean:= False;
  var Typed: Boolean:= False;
  var Every: Boolean:= False;
  var CatchesAll: TRegEx:= TRegEx.Create(ALL_CLASSES, [roIgnoreCase]);
  for var I: Integer:= 0 to ATry.ChildCount - 1 do
  begin
    var Kid: TTSNode:= ATry.Child(I);
    if Kid.NodeType = 'kExcept' then Handles:= True;
    if not Handles or not Kid.IsNamed then Continue;
    if HoldsRaise(Kid) then Exit(False);
    if Kid.NodeType = 'exceptionHandler' then
    begin
      Typed:= True;
      Every:= Every or CatchesAll.IsMatch(AView.Text(Kid));
    end
    else if Kid.NodeType = 'exceptionElse' then Every:= True;
  end;
  Result:= Handles and (Every or not Typed) or QuietKids(AView, ATry);
end;

{ ACall is an exprCall, or the name of a call without parentheses. }
function TThreadGuard.QuietCall(const AView: TView; const ACall: TTSNode): Boolean;  // dl:ok too-many-exit-points@c5d7 -- REVIEWED 2026-12-27 R3: one exit per kind of node or per reason; joined they would be one condition nobody can read
begin
  var Callee: TTSNode:= ACall;
  var Args: TTSNode:= Default(TTSNode);
  if ACall.NodeType = 'exprCall' then
  begin
    Callee:= ACall.ChildByField('entity');
    Args:= ACall.ChildByField('args');
  end;
  if Callee.NodeType = 'identifier' then
    Exit((MatchText(AView.Text(Callee), POSTS) and QuietForeign(AView, Callee, True)) or QuietName(AView, Callee, True) and QuietKids(AView, Args));
  if Callee.NodeType <> 'exprDot' then Exit(False);
  var Receiver: TTSNode:= Callee.ChildByField('lhs');
  var Member: TTSNode:= Callee.ChildByField('rhs');
  if MatchText(AView.Text(Receiver), ['TThread', 'Self']) and QuietForeign(AView, Member, True) then
    Exit(MatchText(AView.Text(Member), POSTS) or QuietKids(AView, Args));  { what is queued runs in the main thread }
  if MatchText(AView.Text(Receiver), FLAG_CLASSES) then Exit(QuietKids(AView, Args));
  if MatchText(AView.Text(Receiver), QUIET_UNITS) then Exit(QuietForeign(AView, Member, {ACalled=}True, {AWithUnit=}True) and QuietKids(AView, Args));
  if MatchText(AView.Text(Member), WAITS) and IsWaitObject(AView, Receiver) then Exit(Quiet(AView, Receiver) and QuietKids(AView, Args));
  Result:= Quiet(AView, Receiver) and QuietName(AView, Member, True) and QuietKids(AView, Args);
end;

{ An array, a string or a buffer: an index that is out of bounds is not looked for. A list raises for a wrong index. }
function TThreadGuard.IsPlainArray(const AView: TView; const AName: TTSNode): Boolean;
begin
  if AName.NodeType <> 'identifier' then Exit(False);
  var Declared: string;
  if not DeclaredInRoutine(AView.Root, AView.Src, AName.StartByte, AView.Text(AName), Declared) then
  begin
    if FStore = nil then Exit(False);
    var Ref: TReference:= FStore.FindReferenceAt(AView.FileId, Integer(AName.StartPoint.Row) + 1, TAstParseCache.CharCol(AView.Path, AName.StartPoint));
    if Ref.SymbolId = 0 then Exit(False);
    var Meant: TSymbol:= FStore.GetSymbolById(Ref.SymbolId);
    if Meant.Kind not in VARIABLES then Exit(False);
    Declared:= Meant.Signature;
  end;
  Result:= TRegEx.IsMatch(TRegEx.Replace(Declared, '^[^:]*:|\s+', ''), PLAIN_ARRAYS, [roIgnoreCase]);
end;

{ An import of the Windows units: it reports by a result. A safecall import raises. }
function TThreadGuard.IsWindowsCall(const AName: string): Boolean;
begin
  if FLibrary = nil then Exit(False);
  if FImports.TryGetValue(LowerCase(AName), Result) then Exit;
  Result:= False;
  for var Known: TSymbol in FLibrary.FindSymbolsByExactName(AName) do
    if (Known.Kind in ROUTINES) and ContainsText(Known.Directives, 'external') and not ContainsText(Known.Directives, 'safecall') then
      Result:= Result or ContainsText(FLibrary.GetFilePath(Known.FileId), WINDOWS_UNIT);
  FImports.Add(LowerCase(AName), Result);
end;

function TThreadGuard.IsWaitObject(const AView: TView; const AReceiver: TTSNode): Boolean;
begin
  var Leaf: string;
  Result:= (FStore <> nil) and ReaderOf(AView).Ready and ReaderOf(AView).TypeLeafOf(AReceiver, Leaf) and MatchText(Leaf, WAIT_TYPES);
end;

function TThreadGuard.QuietName(const AView: TView; const AName: TTSNode; ACalled: Boolean): Boolean;
begin
  if AName.NodeType <> 'identifier' then Exit(False);
  var Name: string:= AView.Text(AName);
  var Declared: string;
  var Behind: Boolean:= (AName.Parent.NodeType = 'exprDot') and (AName.Parent.ChildByField('rhs').StartByte = AName.StartByte);
  if not Behind and DeclaredInRoutine(AView.Root, AView.Src, AName.StartByte, Name, Declared) then Exit(not ACalled);
  if FStore = nil then Exit(False);
  var Ref: TReference:= FStore.FindReferenceAt(AView.FileId, Integer(AName.StartPoint.Row) + 1, TAstParseCache.CharCol(AView.Path, AName.StartPoint));
  if (Ref.SymbolId = 0) or not SameText(Ref.NameText, Name) then Exit(QuietForeign(AView, AName, ACalled));
  var Meant: TSymbol:= FStore.GetSymbolById(Ref.SymbolId);
  if Meant.Kind in ROUTINES then Exit(QuietRoutine(Meant));
  Result:= (Meant.Kind in FIXED_NAMES) or ((Meant.Kind in VARIABLES) and not ACalled);
end;

{ A name the project does not declare: only the listed ones are known. A name in capitals is a constant of Windows. }
function TThreadGuard.QuietForeign(const AView: TView; const AName: TTSNode; ACalled: Boolean; AWithUnit: Boolean): Boolean;
begin
  if FStore = nil then Exit(False);
  var Name: string:= AView.Text(AName);
  Result:= if ACalled then MatchText(Name, QUIET_CALLS) or MatchText(Name, QUIET_CASTS) or MatchText(Name, POSTS) or IsWindowsCall(Name)
    else MatchText(Name, QUIET_NAMES) or MatchText(Name, QUIET_CALLS) or IsWindowsCall(Name) or TRegEx.IsMatch(Name, '^(?:[A-Z][A-Z0-9]*_?[A-Z0-9_]+|wr[A-Z]\w+)$');
  if not Result or AWithUnit then Exit;  { Windows.Sleep is never a routine of the project }
  for var Own: TSymbol in BareInReach(FStore, AView.FileId, FStore.FindSymbolsByExactName(Name)) do
    if Own.Kind in ROUTINES + [skProperty] then Exit(False);
end;

function TThreadGuard.QuietRoutine(const ARoutine: TSymbol): Boolean;  // dl:ok too-many-exit-points@5c80 -- REVIEWED 2026-12-27 R3: one exit per kind of node or per reason; joined they would be one condition nobody can read
begin
  if ARoutine.IsVirtual or ContainsText(ARoutine.Directives, 'abstract') then Exit(False);  { another class may run }
  { a library of the project may call back into it (a compressor with a stream): only Windows itself is known }
  if ContainsText(ARoutine.Directives, 'external') then Exit(IsWindowsCall(ARoutine.Name));
  if ARoutine.ImplStartLine = 0 then Exit(False);
  if FBusy.Contains(ARoutine.Id) then Exit(True);  { a circle adds nothing }
  if FBusy.Count >= MAX_DEPTH then Exit(False);
  var View: TView;
  if not ViewOf(if ARoutine.ImplFileId > 0 then ARoutine.ImplFileId else ARoutine.FileId, View) then Exit(False);
  var Def: TTSNode:= RoutineAtLine(View.Root, ARoutine.ImplStartLine);
  if Def.IsNull or not SameText(LeafOf(View.Text(Def.ChildByField('header').ChildByField('name'))), ARoutine.Name) then Exit(False);
  FBusy.Add(ARoutine.Id);
  try
    var Body: TTSNode:= Def.ChildByField('body');
    Result:= not Body.IsNull and Quiet(View, Body);
  finally
    FBusy.Delete(FBusy.Count - 1);
  end;
end;

{ AType is AClass, or an ancestor of it below TThread. }
function TThreadGuard.IsThe(const AView: TView; const AType, AClass: string): Boolean;
begin
  if SameText(AType, AClass) then Exit(True);
  Result:= (AType <> '') and not SameText(AType, THREAD) and (ReaderOf(AView).Descends(AClass, AType) = tdYes);
end;

{ Does code under N give AHandler to OnTerminate of an object of AClass? }
function TThreadGuard.Installs(const AView: TView; const N: TTSNode; const AClass, AHandler: string): Boolean;
begin
  if N.NodeType = 'assignment' then
  begin
    var Target: TTSNode:= N.ChildByField('lhs');
    if (LeafOf(AView.Text(Target)) = ON_END) and (LeafOf(AView.Text(N.ChildByField('rhs'))) = AHandler) then
    begin
      var Leaf: string;
      if Target.NodeType = 'exprDot' then
        Exit(ReaderOf(AView).TypeLeafOf(Target.ChildByField('lhs'), Leaf) and IsThe(AView, Leaf, AClass));
      var Up: TTSNode:= N.Parent;
      while not Up.IsNull and not MatchStr(Up.NodeType, ['with', 'defProc']) do Up:= Up.Parent;
      if Up.IsNull then Exit(False);
      if Up.NodeType = 'with' then Exit(TRegEx.IsMatch(AView.Text(Up), '^with\s+' + TRegEx.Escape(AClass) + '\s*\.\s*Create\b', [roIgnoreCase]));
      var Owner: string:= AView.Text(Up.ChildByField('header').ChildByField('name'));
      Exit(Owner.Contains('.') and IsThe(AView, LeafOf(Owner.Substring(0, Owner.LastIndexOf('.'))), AClass));
    end;
  end;
  Result:= False;
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if Installs(AView, N.NamedChild(I), AClass, AHandler) then Exit(True);
end;

{ Does code under N read FatalException of a thread of AClass? }
function TThreadGuard.Reads(const AView: TView; const N: TTSNode; const AClass: string; const AViews: TArray<TView>): Boolean;  // dl:ok too-many-exit-points@8b26 -- REVIEWED 2026-12-27 R3: one exit per kind of node or per reason; joined they would be one condition nobody can read
begin
  if (N.NodeType = 'identifier') and (LowerCase(AView.Text(N)) = FATAL) then
  begin
    var Routine: TTSNode:= RoutineOf(N);
    if Routine.IsNull then Exit(False);
    var Name: string:= AView.Text(Routine.ChildByField('header').ChildByField('name'));
    if (N.Parent.NodeType <> 'exprDot') or SameText(AView.Text(N.Parent.ChildByField('lhs')), 'Self') then
      Exit(Name.Contains('.') and IsThe(AView, LeafOf(Name.Substring(0, Name.LastIndexOf('.'))), AClass));
    var Receiver: TTSNode:= N.Parent.ChildByField('lhs');
    var Leaf: string:= '';
    var Cast: TMatch:= TRegEx.Match(AView.Text(Receiver), '^(?:\(\s*\w+\s+as\s+([\w.]+)\s*\)|([\w.]+)\(\s*\w+\s*\))$', [roIgnoreCase]);
    if Cast.Success then Leaf:= LeafOf(Cast.Groups[Cast.Groups.Count - 1].Value)
    else if not ReaderOf(AView).TypeLeafOf(Receiver, Leaf) then Exit(False);
    if IsThe(AView, Leaf, AClass) then Exit(True);
    if not SameText(Leaf, THREAD) then Exit(False);
    for var View: TView in AViews do
      if Installs(View, View.Root, AClass, LeafOf(Name)) then Exit(True);
    Exit(False);
  end;
  Result:= False;
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if Reads(AView, N.NamedChild(I), AClass, AViews) then Exit(True);
end;

function TThreadGuard.Watched(const AClass: string): Boolean;
begin
  Result:= False;
  if (FStore = nil) or FOwn.Root.IsNull or not ReaderOf(FOwn).Ready then Exit;
  var Views: TArray<TView>:= [FOwn];
  var Known: TList<Int64>:= TList<Int64>.Create;
  try
    Known.Add(FOwn.FileId);
    for var Cls: TSymbol in FStore.FindSymbolsByExactName(AClass) do
      if (Cls.Kind = skClass) and (Cls.FileId = FOwn.FileId) then
        for var Ref: TReference in FStore.FindReferencesTo(Cls.Id) do
          if not Known.Contains(Ref.FileId) and (Known.Count < MAX_VIEWS) then
          begin
            Known.Add(Ref.FileId);
            var View: TView;
            if ViewOf(Ref.FileId, View) then Views:= Views + [View];
          end;
  finally
    Known.Free;
  end;
  for var View: TView in Views do
    if ContainsText(TEncoding.UTF8.GetString(View.Src), FATAL) and Reads(View, View.Root, AClass, Views) then Exit(True);
end;

end.