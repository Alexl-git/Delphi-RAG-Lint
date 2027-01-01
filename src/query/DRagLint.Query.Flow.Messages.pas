unit DRagLint.Query.Flow.Messages;

{ 2.7 -- the message links of `drag-lint flow`: PostMessage, SendMessage, Perform and SetTimer with a constant number, to
  the methods declared with `message <the same value>`.

  The number is compared by value: wm_User+6, WM_USER + 6 and $0406 are one message. The window decides which class
  receives it: Handle is Self, X.Handle is the type of X, a local variable is the one expression it gets. In that class the
  nearest declaration runs; a project class below the declared type may be the real one, so its handler is listed with
  low confidence. When the window is only known at run time, a line says so and every handler of the number is listed
  with low confidence. A number the project has no handler for is only counted. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.V270.CallPaths
  , DRagLint.V270.ConstValue
  , DRagLint.V270.Support
  , DRagLint.Query.Flow.Types
  , DRagLint.Query.Flow.Scope
  ;

const
  /// <summary>Most low-confidence candidates listed for one place; the others are counted in a line.</summary>
  FLOW_MAX_CANDIDATES = 8;

type
  /// <summary>Finds the receivers of window messages.</summary>
  /// <remarks>Not thread-safe. Reads the index and the sources, never writes them.</remarks>
  TFlowMessages = class
  strict private type
    THandler = record
      RoutineId: Int64;
      ClassId: Int64;
      Key: string;           // the value, or the text when the value is not known
      Text: string;          // as the method declares it
    end;
    TWindow = record
      Known: Boolean;
      Sure: Boolean;         // False: read through a local variable, or beside a `with` of unknown type
      Owner: TFlowType;
      ProcId: Int64;         // the method handed to AllocateHWnd; 0 = the window of a control
      Shown: string;
    end;
    { AllocateHWnd(Proc) in a method of a class }
    TAllocated = record
      ClassId: Int64;
      ProcId: Int64;
    end;
  strict private
    FScope: TFlowScope;
    FPaths: TCallPaths;
    FReader: TIndexReader;
    FConsts: TConstReader;
    FHandlers: TList<THandler>;
    FNames: TDictionary<string, string>;      // lower-case Windows name -> 'i:<value>'
    FAllocated: TArray<TAllocated>;
    procedure LoadAllocated;
    function MethodNamed(ARoutine: TPathRoutine; const ANode: TTSNode): Int64;
    procedure TakeOwnWindow(var AWindow: TWindow);
    function CallWindow(ARoutine: TPathRoutine; const ACall: TTSNode; AHops: Integer): TWindow;
    function WindowsOf(ARoutine: TPathRoutine; const ANode: TTSNode; AHops: Integer): TArray<TWindow>;
    function NumbersOf(ARoutine: TPathRoutine; const ANode: TTSNode): TArray<string>;
    function ConnectProc(const ABase: TFlowLink; const AWindow: TWindow; const AKey: string; ALinks: TList<TFlowLink>): Boolean;
    procedure LoadHandlers;
    function MissingName(AName: string): string;
    function KeyOf(const AText: string; AFileId: Int64; out AIsValue: Boolean): string;
    function IsVariable(ARoutine: TPathRoutine; const ANode: TTSNode): Boolean;
    function OwnerOfBare(ARoutine: TPathRoutine; const ANode: TTSNode): TWindow;
    function WindowOf(ARoutine: TPathRoutine; const ANode: TTSNode; AHops: Integer): TWindow;
    function WndProcOf(AClassId: Int64; const AKey: string): Int64;
    function CandidatesOf(const AWindow: TWindow; const AKey: string; const ASkip: TArray<Int64>): TArray<Int64>;
    procedure AddCandidates(const ABase: TFlowLink; const AIds: TArray<Int64>; const ANote: string; ALinks: TList<TFlowLink>);
    function NameOf(ARoutineId: Int64): string;
    function Connect(const ABase: TFlowLink; const AWindow: TWindow; const AKey: string; ALinks: TList<TFlowLink>): Boolean;
  public
    /// <summary>Reads the message methods of the project.</summary>
    /// <param name="AScope">Types and names; must outlive this object.</param>
    constructor Create(AScope: TFlowScope);
    destructor Destroy; override;
    /// <summary>Adds the links of one call when it sends a message or starts a window timer.</summary>
    /// <param name="ARoutine">The routine that calls.</param>
    /// <param name="ACall">The call; one that is bound to a project routine is not looked at.</param>
    /// <param name="ANode">Its place in the parse tree.</param>
    /// <param name="ABase">A link with Line, Col and Condition filled.</param>
    /// <param name="ALinks">Receives the links.</param>
    /// <param name="AOutside">Receives a message without a handler in the project.</param>
    /// <returns>False when the call is something else.</returns>
    function TryLinks(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TPathNode; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>; var AOutside: TFlowOutside): Boolean;
    /// <summary>The handler that `inherited` reaches from a message method.</summary>
    /// <param name="ARoutineId">Symbol id of the message method.</param>
    /// <returns>The nearest handler of the same number in an ancestor of the project; 0 when there is none.</returns>
    function InheritedHandler(ARoutineId: Int64): Int64;
    /// <summary>The message method of a class for one number.</summary>
    /// <param name="AClassId">Symbol id of the class.</param>
    /// <param name="AKey">The number as `i:15`.</param>
    /// <returns>The nearest one in the class or its ancestors; 0 when there is none.</returns>
    function HandlerIn(AClassId: Int64; const AKey: string): Int64;
    /// <summary>The message a method is declared for, as a start without a sender in the project.</summary>
    /// <param name="ARoutineId">Symbol id of a routine.</param>
    /// <param name="AHasSender">The project has a place that sends it.</param>
    /// <param name="AOrigin">Receives the message.</param>
    /// <returns>False for a routine that is no message method, and when the project sends a number that Windows does not.</returns>
    function OriginOf(ARoutineId: Int64; AHasSender: Boolean; out AOrigin: TFlowOrigin): Boolean;
    /// <summary>Whether any class of the project has a message method for a number.</summary>
    /// <param name="AKey">The number as `i:15`.</param>
    /// <returns>False when none has.</returns>
    function IsHandled(const AKey: string): Boolean;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.Model
  , DRagLint.V151.CMP.Support
  , DRagLint.V210.Ast
  ;

type
  TSend = record
    Name: string;
    WindowArg: Integer;
    MessageArg: Integer;
    ArgCount: Integer;
    Time: TFlowTime;
  end;
  TWindowsMessage = record
    Name: string;
    Value: Integer;
  end;

const
  NO_ARG = -1;
  MAX_HOPS = 4;       { H1:= H2; H2:= X.Handle }
  VALUE_MARK = 'i:';
  PERFORM = 'Perform';
  SET_TIMER = 'SetTimer';
  TIMER_ARGS = 4;
  TIMER_ARG_MS = 2;
  TIMER_ARG_PROC = 3;
  WM_TIMER_KEY = 'i:275';
  WORD_NIL = 'nil';
  WORD_APPLICATION = 'Application';
  WINDOW_NAMES: array[0..1] of string = ('Handle', 'WindowHandle');
  HANDLE_CASTS: array[0..4] of string = ('HWND', 'THandle', 'Integer', 'LongInt', 'Cardinal');
  WINDOWS_UNITS: array[0..1] of string = ('Windows', 'Winapi.Windows');
  { a class whose chain leaves the project here has no window of its own }
  NO_WINDOW: array[0..5] of string = ('TObject', 'TPersistent', 'TInterfacedObject', 'TDataModule', 'TThread', 'TCollectionItem');
  { a value declared as one of these can hold any window class of the project }
  WIDE_TYPES: array[0..5] of string = ('TObject', 'TComponent', 'TControl', 'TWinControl', 'TCustomControl', 'TScrollingWinControl');
  FORM_TYPES: array[0..1] of string = ('TForm', 'TCustomForm');
  WND_PROC = 'WndProc';
  { WM_USER + 6 }
  MESSAGE_NAMES = '(?i)\b[a-z]+_\w+(\s*\+\s*\$?\w+)?';
  DISPATCHES = '(?i)\bDispatch\s*\(';
  ALLOCATE = 'AllocateHWnd';
  { a class that has a window only when it makes one itself }
  OWN_WINDOW: array[0..3] of string = ('', 'TObject', 'TComponent', 'TPersistent');
  FIND_WINDOWS: array[0..2] of string = ('FindWindow', 'FindWindowA', 'FindWindowW');
  NO_HANDLES: array[0..2] of string = ('0', 'INVALID_HANDLE_VALUE', 'HWND(0)');
  QUOTE = '''';
  DOT = '.';
  MAX_NUMBERS = 4;
  WM_USER_VALUE = $0400;
  SQL_ALLOCATED = 'SELECT enclosing_symbol_id, start_line, start_col FROM refs WHERE name_text = ''AllocateHWnd'' COLLATE NOCASE AND enclosing_symbol_id IS NOT NULL';

  SENDS: array[0..12] of TSend = (
    (Name: 'PostMessage'; WindowArg: 0; MessageArg: 1; ArgCount: 4; Time: ftPosted),
    (Name: 'PostMessageA'; WindowArg: 0; MessageArg: 1; ArgCount: 4; Time: ftPosted),
    (Name: 'PostMessageW'; WindowArg: 0; MessageArg: 1; ArgCount: 4; Time: ftPosted),
    (Name: 'SendMessage'; WindowArg: 0; MessageArg: 1; ArgCount: 4; Time: ftInside),
    (Name: 'SendMessageA'; WindowArg: 0; MessageArg: 1; ArgCount: 4; Time: ftInside),
    (Name: 'SendMessageW'; WindowArg: 0; MessageArg: 1; ArgCount: 4; Time: ftInside),
    (Name: 'SendNotifyMessage'; WindowArg: 0; MessageArg: 1; ArgCount: 4; Time: ftInside),
    (Name: 'SendMessageTimeout'; WindowArg: 0; MessageArg: 1; ArgCount: 7; Time: ftInside),
    (Name: 'SendMessageCallback'; WindowArg: 0; MessageArg: 1; ArgCount: 6; Time: ftInside),
    (Name: 'SendStructMessage'; WindowArg: 0; MessageArg: 1; ArgCount: 4; Time: ftInside),
    (Name: 'SendTextMessage'; WindowArg: 0; MessageArg: 1; ArgCount: 4; Time: ftInside),
    (Name: 'PostThreadMessage'; WindowArg: NO_ARG; MessageArg: 1; ArgCount: 4; Time: ftPosted),
    (Name: PERFORM; WindowArg: NO_ARG; MessageArg: 0; ArgCount: 3; Time: ftInside));
  POST_THREAD = 'PostThreadMessage';
  TO_WINDOW = '%s to %s';

  { Messages.pas, for a project indexed without the VCL (Delphi 5). Any other name is compared as text. }
  WINDOWS_MESSAGES: array[0..73] of TWindowsMessage = (
    (Name: 'WM_NULL'; Value: $0000), (Name: 'WM_CREATE'; Value: $0001), (Name: 'WM_DESTROY'; Value: $0002),
    (Name: 'WM_MOVE'; Value: $0003), (Name: 'WM_SIZE'; Value: $0005), (Name: 'WM_ACTIVATE'; Value: $0006),
    (Name: 'WM_SETFOCUS'; Value: $0007), (Name: 'WM_KILLFOCUS'; Value: $0008), (Name: 'WM_ENABLE'; Value: $000A),
    (Name: 'WM_SETREDRAW'; Value: $000B), (Name: 'WM_SETTEXT'; Value: $000C), (Name: 'WM_GETTEXT'; Value: $000D),
    (Name: 'WM_GETTEXTLENGTH'; Value: $000E), (Name: 'WM_PAINT'; Value: $000F), (Name: 'WM_CLOSE'; Value: $0010),
    (Name: 'WM_QUERYENDSESSION'; Value: $0011), (Name: 'WM_QUIT'; Value: $0012), (Name: 'WM_ERASEBKGND'; Value: $0014),
    (Name: 'WM_SYSCOLORCHANGE'; Value: $0015), (Name: 'WM_ENDSESSION'; Value: $0016), (Name: 'WM_SHOWWINDOW'; Value: $0018),
    (Name: 'WM_ACTIVATEAPP'; Value: $001C), (Name: 'WM_FONTCHANGE'; Value: $001D), (Name: 'WM_TIMECHANGE'; Value: $001E),
    (Name: 'WM_CANCELMODE'; Value: $001F), (Name: 'WM_SETCURSOR'; Value: $0020), (Name: 'WM_MOUSEACTIVATE'; Value: $0021),
    (Name: 'WM_GETMINMAXINFO'; Value: $0024), (Name: 'WM_NEXTDLGCTL'; Value: $0028), (Name: 'WM_SETFONT'; Value: $0030),
    (Name: 'WM_WINDOWPOSCHANGING'; Value: $0046), (Name: 'WM_WINDOWPOSCHANGED'; Value: $0047),
    (Name: 'WM_COPYDATA'; Value: $004A), (Name: 'WM_NOTIFY'; Value: $004E), (Name: 'WM_HELP'; Value: $0053),
    (Name: 'WM_CONTEXTMENU'; Value: $007B), (Name: 'WM_NCDESTROY'; Value: $0082), (Name: 'WM_NCHITTEST'; Value: $0084),
    (Name: 'WM_NCPAINT'; Value: $0085), (Name: 'WM_NCACTIVATE'; Value: $0086), (Name: 'WM_GETDLGCODE'; Value: $0087),
    (Name: 'WM_NCLBUTTONDOWN'; Value: $00A1), (Name: 'WM_KEYDOWN'; Value: $0100), (Name: 'WM_KEYUP'; Value: $0101),
    (Name: 'WM_CHAR'; Value: $0102), (Name: 'WM_SYSKEYDOWN'; Value: $0104), (Name: 'WM_SYSKEYUP'; Value: $0105),
    (Name: 'WM_SYSCHAR'; Value: $0106), (Name: 'WM_COMMAND'; Value: $0111), (Name: 'WM_SYSCOMMAND'; Value: $0112),
    (Name: 'WM_TIMER'; Value: $0113), (Name: 'WM_HSCROLL'; Value: $0114), (Name: 'WM_VSCROLL'; Value: $0115),
    (Name: 'WM_INITMENU'; Value: $0116), (Name: 'WM_INITMENUPOPUP'; Value: $0117), (Name: 'WM_MOUSEMOVE'; Value: $0200),
    (Name: 'WM_LBUTTONDOWN'; Value: $0201), (Name: 'WM_LBUTTONUP'; Value: $0202), (Name: 'WM_LBUTTONDBLCLK'; Value: $0203),
    (Name: 'WM_RBUTTONDOWN'; Value: $0204), (Name: 'WM_RBUTTONUP'; Value: $0205), (Name: 'WM_RBUTTONDBLCLK'; Value: $0206),
    (Name: 'WM_MOUSEWHEEL'; Value: $020A), (Name: 'WM_DEVICECHANGE'; Value: $0219), (Name: 'WM_DROPFILES'; Value: $0233),
    (Name: 'WM_CUT'; Value: $0300), (Name: 'WM_COPY'; Value: $0301), (Name: 'WM_PASTE'; Value: $0302),
    (Name: 'WM_CLEAR'; Value: $0303), (Name: 'WM_UNDO'; Value: $0304), (Name: 'WM_HOTKEY'; Value: $0312),
    (Name: 'WM_USER'; Value: $0400), (Name: 'WM_APP'; Value: $8000), (Name: 'CM_BASE'; Value: $B000));

  SQL_HANDLERS =
    'SELECT s.id, s.parent_id, s.name, f.path, s.start_line, s.end_line, s.file_id FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'WHERE '' '' || COALESCE(s.directives, '''') || '' '' LIKE ''% message %'' ORDER BY s.id';
  { the directive may stand on the line below the parameter list }
  EXTRA_LINES = 2;
  DIRECTIVE = '(?is)\b%s\b\s*(?:\([^)]*\))?[^;]*;.*?\bmessage\s+([^;]+);';

  { messages to the controls of Windows: a list box, an edit, a tool bar .. }
  CONTROL_MESSAGES: array[0..15] of string = ('EM_', 'LVM_', 'TVM_', 'CB_', 'LB_', 'BM_', 'TB_', 'TCM_', 'PBM_', 'SB_', 'HDM_', 'STM_', 'TTM_',
    'UDM_', 'RB_', 'TBM_');

  NOTE_WINDOW = 'the window is only known at run time: %s';
  NOTE_NUMBER = 'the message number is only known at run time';
  NOTE_VALUE = 'the value of the message number is not in the index';
  NOTE_THREAD = 'posted to a thread, not to a window';
  NOTE_CALLBACK = 'the timer calls %s';
  NOTE_CANDIDATE = 'candidate: handles this number';
  NOTE_BELOW = 'candidate: only when the window is of this class';
  NOTE_MORE = '%d more handlers of this number';
  NOTE_WNDPROC = 'WndProc names this message';
  NOTE_PROC = 'the window procedure names this message';
  NOTE_PROC_SILENT = 'candidate: the window procedure does not name this message';
  NOTE_ONE_WINDOW = 'one of %d windows %s can hold';
  NOTE_ONE_NUMBER = 'one of %d numbers %s can hold';
  NOTE_HELD = 'the number comes from %s';
  NOTE_WINDOWS = 'sent by Windows';
  NOTE_NO_SENDER = 'no sender found in the project';

{ Whether "no handler" can be said: the value is known, or the name is one of Windows' own controls. }
function IsJudged(const AKey: string): Boolean;
begin
  Result:= AKey.StartsWith(VALUE_MARK);
  for var LPrefix: string in CONTROL_MESSAGES do Result:= Result or StartsText(LPrefix, AKey);
end;

constructor TFlowMessages.Create(AScope: TFlowScope);
begin
  inherited Create;
  FScope:= AScope;
  FPaths:= AScope.Paths;
  FReader:= TIndexReader.Create(FPaths.Ctx.Store);
  FConsts:= TConstReader.Create(FPaths.Ctx.Store, FPaths.Ctx.LibStore);
  FConsts.OnMissing:= MissingName;
  FHandlers:= TList<THandler>.Create;
  FNames:= TDictionary<string, string>.Create;
  for var LMessage: TWindowsMessage in WINDOWS_MESSAGES do
    FNames.Add(LowerCase(LMessage.Name), VALUE_MARK + IntToStr(LMessage.Value));
  LoadHandlers;
  LoadAllocated;
end;

destructor TFlowMessages.Destroy;
begin
  FNames.Free;
  FHandlers.Free;
  FConsts.Free;
  FReader.Free;
  inherited Destroy;
end;

{ The value of a name the index does not know in this spelling: a project constant in another case, or a name of Windows. }
function TFlowMessages.MissingName(AName: string): string;
begin
  for var LSymbol: TSymbol in FPaths.Ctx.Store.FindSymbolsByNameOfKinds(AName, [skConstDecl], True) do
    if (LSymbol.Name <> AName) and FConsts.TryValue(LSymbol.Name, LSymbol.FileId, '', Result) then Exit;
  if not FNames.TryGetValue(LowerCase(AName), Result) then Result:= '';
end;

function TFlowMessages.KeyOf(const AText: string; AFileId: Int64; out AIsValue: Boolean): string;
begin
  AIsValue:= FConsts.TryValue(AText, AFileId, '', Result) and Result.StartsWith(VALUE_MARK);
  if not AIsValue then Result:= LowerCase(AText.Replace(' ', ''));
end;

procedure TFlowMessages.LoadHandlers;
begin
  PathQuery(FPaths.Ctx, SQL_HANDLERS,
    procedure(ARow: TArray<string>)
    var
      LHandler: THandler;
      LIsValue: Boolean;
    begin
      var LFrom: Integer:= StrToInt(ARow[4]);
      var LMatch: TMatch:= TRegEx.Match(FReader.TextOf(ARow[3]).CodeOf(LFrom, StrToInt(ARow[5]) + EXTRA_LINES),
        Format(DIRECTIVE, [TRegEx.Escape(ARow[2])]));
      if not LMatch.Success then Exit;
      LHandler.RoutineId:= StrToInt64(ARow[0]);
      LHandler.ClassId:= StrToInt64Def(ARow[1], 0);
      LHandler.Text:= Trim(LMatch.Groups[1].Value);
      LHandler.Key:= KeyOf(LHandler.Text, StrToInt64(ARow[6]), LIsValue);
      FHandlers.Add(LHandler);
    end);
end;

{ The method an expression names: WndMethod, Self.WndMethod, FOwner.WndMethod. }
function TFlowMessages.MethodNamed(ARoutine: TPathRoutine; const ANode: TTSNode): Int64;
var
  LMember: TFlowMember;
begin
  Result:= 0;
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull then Exit;
  var LClass: Int64:= FScope.ClassOf(ARoutine.Id);
  if LNode.NodeType = V210_DOT then
  begin
    LClass:= FScope.TypeOf(ARoutine, LNode.ChildByField(V210_F_LHS)).ClassId;
    LNode:= LNode.ChildByField(V210_F_RHS);
  end;
  if (LNode.NodeType = V210_IDENT) and FScope.FindMember(LClass, FScope.Text(ARoutine, LNode), LMember) then Result:= LMember.Id;
end;

procedure TFlowMessages.LoadAllocated;
begin
  PathQuery(FPaths.Ctx, SQL_ALLOCATED,
    procedure(ARow: TArray<string>)
    var
      LRoutine: TPathRoutine;
      LRow: TAllocated;
    begin
      if not FPaths.Find(StrToInt64(ARow[0]), LRoutine) then Exit;
      var LNode: TTSNode:= FPaths.NodeAt(LRoutine, StrToInt(ARow[1]), StrToInt(ARow[2]));
      if LNode.IsNull then Exit;
      var LArgs: TArray<TTSNode>:= PathArgsOf(LNode);
      if Length(LArgs) <> 1 then Exit;
      LRow.ClassId:= FScope.ClassOf(LRoutine.Id);
      LRow.ProcId:= MethodNamed(LRoutine, LArgs[0]);
      FAllocated:= FAllocated + [LRow];
    end);
end;

{ Handle of a class that is no control: the window it makes itself, when it makes one kind only. }
procedure TFlowMessages.TakeOwnWindow(var AWindow: TWindow);
begin
  if (AWindow.Owner.ClassId = 0) or not MatchText(FScope.OutsideOf(AWindow.Owner.ClassId), OWN_WINDOW) then Exit;
  var LProcs: TArray<Int64>:= nil;
  for var LRow: TAllocated in FAllocated do
    if FScope.DescendsFrom(AWindow.Owner.ClassId, LRow.ClassId) and not TArray.Contains<Int64>(LProcs, LRow.ProcId) then LProcs:= LProcs + [LRow.ProcId];
  if Length(LProcs) = 1 then AWindow.ProcId:= LProcs[0];
end;

function TFlowMessages.NameOf(ARoutineId: Int64): string;
var
  LRoutine: TPathRoutine;
begin
  Result:= if FPaths.Find(ARoutineId, LRoutine) then LRoutine.Name else FPaths.Ctx.Store.GetSymbolById(ARoutineId).QualifiedName;
end;

{ The object behind a bare Handle or Perform: the innermost `with` object that has a window, else Self. }
function TFlowMessages.OwnerOfBare(ARoutine: TPathRoutine; const ANode: TTSNode): TWindow;
begin
  Result:= Default(TWindow);
  Result.Sure:= True;
  for var LEntity: TTSNode in FScope.WithsAround(ARoutine, ANode) do
  begin
    var LType: TFlowType:= FScope.TypeOf(ARoutine, LEntity);
    var LLeaf: string:= if LType.ClassId <> 0 then FScope.OutsideOf(LType.ClassId) else LType.Name;
    if (LType.ClassId <> 0) and not MatchText(LLeaf, NO_WINDOW) or CmpIsKnownControl(LowerCase(LLeaf)) then
    begin
      Result.Known:= True;
      Result.Owner:= LType;
      Exit;
    end;
    { TQuery has a Handle as well: nobody can tell without the library }
    if not (CmpIsKnownComponent(LowerCase(LLeaf)) or MatchText(LLeaf, NO_WINDOW)) then Result.Sure:= False;
  end;
  Result.Owner.ClassId:= FScope.ClassOf(ARoutine.Id);
  Result.Owner.Name:= FScope.ClassName(Result.Owner.ClassId);
  Result.Known:= Result.Owner.ClassId <> 0;
  TakeOwnWindow(Result);
end;

{ HWND(X), AllocateHWnd(Proc), FindWindow('TfrmMain', nil) }
function TFlowMessages.CallWindow(ARoutine: TPathRoutine; const ACall: TTSNode; AHops: Integer): TWindow;
begin
  Result:= Default(TWindow);
  Result.Shown:= FScope.Text(ARoutine, ACall);
  var LArgs: TArray<TTSNode>:= V210Args(ACall);
  if LArgs = nil then Exit;
  var LName: string:= FScope.Text(ARoutine, ACall.ChildByField(V210_F_ENTITY));
  LName:= LName.Substring(LName.LastIndexOf(DOT) + 1);
  if (Length(LArgs) = 1) and MatchText(LName, HANDLE_CASTS) then Exit(WindowOf(ARoutine, LArgs[0], AHops + 1));
  if (Length(LArgs) = 1) and SameText(LName, ALLOCATE) then
  begin
    Result.ProcId:= MethodNamed(ARoutine, LArgs[0]);
    Result.Known:= Result.ProcId <> 0;
    Result.Sure:= True;
    Result.Owner.ClassId:= FScope.ClassOf(Result.ProcId);
    Result.Owner.Name:= FScope.ClassName(Result.Owner.ClassId);
    Exit;
  end;
  if not MatchText(LName, FIND_WINDOWS) then Exit;
  var LClass: string:= FScope.Text(ARoutine, LArgs[0]);
  if not LClass.StartsWith(QUOTE) then Exit;
  Result.Owner:= FScope.TypeNamed(LClass.DeQuotedString, 0);
  Result.Known:= Result.Owner.ClassId <> 0;
end;

{ The windows an expression can mean: one, or each a field or a unit variable gets somewhere in the project. }
function TFlowMessages.WindowsOf(ARoutine: TPathRoutine; const ANode: TTSNode; AHops: Integer): TArray<TWindow>;
var
  LLocal: TFlowLocal;
begin
  var LNode: TTSNode:= V210Unwrap(ANode);
  Result:= [Default(TWindow)];
  if LNode.IsNull or (AHops > MAX_HOPS) then Exit;
  var LShown: string:= FScope.Text(ARoutine, LNode);
  var LName: TTSNode:= if LNode.NodeType = V210_DOT then LNode.ChildByField(V210_F_RHS) else LNode;
  if (LName.NodeType <> V210_IDENT) or MatchText(FScope.Text(ARoutine, LName), WINDOW_NAMES) or
    V210Same(LName, LNode) and FScope.FindLocal(ARoutine, LShown, LLocal) then
  begin
    Result:= [WindowOf(ARoutine, LNode, AHops)];
    Exit;
  end;
  Result:= nil;
  for var LWrite: TFlowWrite in FScope.WritesOf(ARoutine, LName) do
  begin
    var LFound: TArray<TWindow>:= [Default(TWindow)];
    if not LWrite.Value.IsNull then
    begin
      if MatchText(FScope.Text(LWrite.Routine, LWrite.Value), NO_HANDLES) then Continue;
      LFound:= WindowsOf(LWrite.Routine, LWrite.Value, AHops + 1);
    end;
    for var LWindow: TWindow in LFound do
    begin
      var LIsNew: Boolean:= True;
      for var LOld: TWindow in Result do
        LIsNew:= LIsNew and not ((LOld.ProcId = LWindow.ProcId) and (LOld.Owner.ClassId = LWindow.Owner.ClassId) and SameText(LOld.Owner.Name, LWindow.Owner.Name));
      if LIsNew then Result:= Result + [LWindow];
    end;
  end;
  { one place that cannot be read: it can be any window }
  var LIsKnown: Boolean:= Result <> nil;
  for var LWindow: TWindow in Result do LIsKnown:= LIsKnown and LWindow.Known;
  if not LIsKnown then Result:= [Default(TWindow)];
  for var I: Integer:= 0 to High(Result) do
  begin
    Result[I].Shown:= LShown;
    { a window of its own is made once; the handle of a form can belong to an older one }
    Result[I].Sure:= Result[I].Sure and (Result[I].ProcId <> 0) and (Length(Result) = 1);
  end;
end;

function TFlowMessages.WindowOf(ARoutine: TPathRoutine; const ANode: TTSNode; AHops: Integer): TWindow;
var
  LLocal: TFlowLocal;
  LValue: TTSNode;
begin
  Result:= Default(TWindow);
  Result.Sure:= True;
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull or (AHops > MAX_HOPS) then Exit;
  Result.Shown:= FScope.Text(ARoutine, LNode);
  if (LNode.NodeType = V210_DOT) and MatchText(FScope.Text(ARoutine, LNode.ChildByField(V210_F_RHS)), WINDOW_NAMES) then
  begin
    Result.Owner:= FScope.TypeOf(ARoutine, LNode.ChildByField(V210_F_LHS));
    if not Result.Owner.Known and SameText(FScope.Text(ARoutine, LNode.ChildByField(V210_F_LHS)), WORD_APPLICATION) then
      Result.Owner.Name:= 'TApplication';
    Result.Known:= Result.Owner.Known;
    TakeOwnWindow(Result);
  end
  else if LNode.NodeType = V210_CALL then Result:= CallWindow(ARoutine, LNode, AHops)
  else if LNode.NodeType = V210_DOT then
  begin
    var LWindows: TArray<TWindow>:= WindowsOf(ARoutine, LNode, AHops + 1);
    if Length(LWindows) = 1 then Result:= LWindows[0];
  end
  else if LNode.NodeType = V210_IDENT then
    if FScope.FindLocal(ARoutine, Result.Shown, LLocal) then
    begin
      if LLocal.IsParam or (LLocal.RoutineId <> ARoutine.Id) or not FScope.OnlyValue(ARoutine, Result.Shown, LValue) then Exit;
      var LShown: string:= Result.Shown;
      Result:= WindowOf(ARoutine, LValue, AHops + 1);
      Result.Sure:= False;
      Result.Shown:= LShown;
    end
    else if MatchText(Result.Shown, WINDOW_NAMES) then
    begin
      var LShown: string:= Result.Shown;
      Result:= OwnerOfBare(ARoutine, LNode);
      Result.Shown:= LShown;
    end
    else
    begin
      var LWindows: TArray<TWindow>:= WindowsOf(ARoutine, LNode, AHops + 1);
      if Length(LWindows) = 1 then Result:= LWindows[0];
    end;
end;

{ The WndProc of a class or an ancestor when its body names the message. }
function TFlowMessages.WndProcOf(AClassId: Int64; const AKey: string): Int64;
var
  LMember: TFlowMember;
  LRoutine: TPathRoutine;
  LIsValue: Boolean;
begin
  Result:= 0;
  var LNames: TRegEx:= TRegEx.Create(MESSAGE_NAMES);
  var LFrom: Int64:= AClassId;
  while FScope.FindMember(LFrom, WND_PROC, LMember) do
  begin
    if FPaths.Find(LMember.Id, LRoutine) then
      for var LMatch: TMatch in LNames.Matches(FScope.Text(LRoutine, FPaths.Body(LRoutine))) do
        if KeyOf(LMatch.Value, FScope.FileIdOf(LRoutine), LIsValue) = AKey then Exit(LMember.Id);
    var LChain: TArray<Int64>:= FScope.ChainOf(LMember.ClassId);
    if Length(LChain) < 2 then Exit;
    LFrom:= LChain[1];
  end;
end;

{ The handlers of a number that run when the window is not exactly of the declared class. }
function TFlowMessages.CandidatesOf(const AWindow: TWindow; const AKey: string; const ASkip: TArray<Int64>): TArray<Int64>;
begin
  Result:= nil;
  for var LHandler: THandler in FHandlers do
  begin
    if (LHandler.Key <> AKey) or TArray.Contains<Int64>(ASkip, LHandler.RoutineId) then Continue;
    var LOutside: string:= FScope.OutsideOf(LHandler.ClassId);
    var LFits: Boolean:= if AWindow.Owner.ClassId <> 0 then
      (LHandler.ClassId <> AWindow.Owner.ClassId) and FScope.DescendsFrom(LHandler.ClassId, AWindow.Owner.ClassId)
      else MatchText(AWindow.Owner.Name, WIDE_TYPES) or SameText(AWindow.Owner.Name, LOutside) or
        MatchText(AWindow.Owner.Name, FORM_TYPES) and EndsText('Form', LOutside);
    if LFits or not AWindow.Known then Result:= Result + [LHandler.RoutineId];
  end;
end;

procedure TFlowMessages.AddCandidates(const ABase: TFlowLink; const AIds: TArray<Int64>; const ANote: string; ALinks: TList<TFlowLink>);
begin
  var LLink: TFlowLink:= ABase;
  LLink.Confidence:= fcLow;
  LLink.Note:= ANote;
  for var I: Integer:= 0 to High(AIds) do
  begin
    if I = FLOW_MAX_CANDIDATES then
    begin
      LLink.Confidence:= fcUnknown;
      LLink.IsRest:= True;
      LLink.TargetId:= 0;
      LLink.Target:= '';
      LLink.Note:= Format(NOTE_MORE, [Length(AIds) - FLOW_MAX_CANDIDATES]);
      ALinks.Add(LLink);
      Exit;
    end;
    LLink.TargetId:= AIds[I];
    LLink.Target:= NameOf(AIds[I]);
    ALinks.Add(LLink);
  end;
end;

{ The window of an AllocateHWnd: its procedure sees each message; Dispatch in it runs the message methods of its class. }
function TFlowMessages.ConnectProc(const ABase: TFlowLink; const AWindow: TWindow; const AKey: string; ALinks: TList<TFlowLink>): Boolean;
var
  LRoutine: TPathRoutine;
  LIsValue: Boolean;
begin
  Result:= False;
  if not FPaths.Find(AWindow.ProcId, LRoutine) then Exit;
  var LText: string:= FScope.Text(LRoutine, FPaths.Body(LRoutine));
  var LLink: TFlowLink:= ABase;
  LLink.Confidence:= if AWindow.Sure then fcHigh else fcMedium;
  LLink.TargetId:= 0;
  for var LMatch: TMatch in TRegEx.Matches(LText, MESSAGE_NAMES) do
    if KeyOf(LMatch.Value, FScope.FileIdOf(LRoutine), LIsValue) = AKey then LLink.TargetId:= AWindow.ProcId;
  if LLink.TargetId <> 0 then
  begin
    if LLink.Note = '' then LLink.Note:= NOTE_PROC;
  end
  else if TRegEx.IsMatch(LText, DISPATCHES) then LLink.TargetId:= HandlerIn(FScope.ClassOf(AWindow.ProcId), AKey)
  else
  begin
    AddCandidates(ABase, [AWindow.ProcId], NOTE_PROC_SILENT, ALinks);
    Exit(True);
  end;
  Result:= LLink.TargetId <> 0;
  if not Result then Exit;
  LLink.Target:= NameOf(LLink.TargetId);
  ALinks.Add(LLink);
end;

{ False: the project has no handler for this number and window. }
function TFlowMessages.Connect(const ABase: TFlowLink; const AWindow: TWindow; const AKey: string; ALinks: TList<TFlowLink>): Boolean;
begin
  Result:= True;
  var LLink: TFlowLink:= ABase;
  if not AWindow.Known then
  begin
    { whatever the window is: no code of the project waits for this number }
    if IsJudged(AKey) and (CandidatesOf(AWindow, AKey, nil) = nil) then Exit(False);
    LLink.Confidence:= fcUnknown;
    LLink.Note:= Format(NOTE_WINDOW, [AWindow.Shown]);
    ALinks.Add(LLink);
    AddCandidates(ABase, CandidatesOf(AWindow, AKey, nil), NOTE_CANDIDATE, ALinks);
    Exit;
  end;
  if AWindow.ProcId <> 0 then Exit(ConnectProc(ABase, AWindow, AKey, ALinks));
  LLink.Confidence:= if AWindow.Sure then fcHigh else fcMedium;
  LLink.TargetId:= HandlerIn(AWindow.Owner.ClassId, AKey);
  if LLink.TargetId = 0 then
  begin
    LLink.TargetId:= WndProcOf(AWindow.Owner.ClassId, AKey);
    LLink.Confidence:= fcMedium;
    LLink.Note:= NOTE_WNDPROC;
  end;
  var LBelow: TArray<Int64>:= CandidatesOf(AWindow, AKey, [LLink.TargetId]);
  if LLink.TargetId <> 0 then
  begin
    LLink.Target:= NameOf(LLink.TargetId);
    ALinks.Add(LLink);
  end;
  Result:= (LLink.TargetId <> 0) or (LBelow <> nil);
  AddCandidates(ABase, LBelow, NOTE_BELOW, ALinks);
end;

{ A number held by a variable, a field or a parameter; anything else the reader could not evaluate is a constant whose
  value is not in the index. }
function TFlowMessages.IsVariable(ARoutine: TPathRoutine; const ANode: TTSNode): Boolean;
var
  LLocal: TFlowLocal;
  LMember: TFlowMember;
begin
  if ANode.NodeType <> V210_IDENT then
  begin
    Result:= (ANode.NodeType = V210_CALL) or (ANode.NodeType = V210_DOT);
    for var LPart: TTSNode in V210Children(ANode) do Result:= Result or IsVariable(ARoutine, LPart);
    Exit;
  end;
  var LName: string:= FScope.Text(ARoutine, ANode);
  Result:= FScope.FindLocal(ARoutine, LName, LLocal) or FScope.FindMember(FScope.ClassOf(ARoutine.Id), LName, LMember) or
    FScope.IsGlobal(LName);
end;

{ The constants a local variable gets; nil when one of its values is no constant, or a routine can change it. }
function TFlowMessages.NumbersOf(ARoutine: TPathRoutine; const ANode: TTSNode): TArray<string>;
var
  LLocal: TFlowLocal;
  LIsValue: Boolean;
begin
  Result:= nil;
  if ANode.NodeType <> V210_IDENT then Exit;
  var LName: string:= FScope.Text(ARoutine, ANode);
  if not FScope.FindLocal(ARoutine, LName, LLocal) or LLocal.IsParam or (LLocal.RoutineId <> ARoutine.Id) then Exit;
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    { the whole routine: one nested in it can assign the variable as well }
    V210Collect(FPaths.Body(ARoutine).Parent, V210_IDENT, LNodes);
    for var LNode: TTSNode in LNodes do
    begin
      if not SameText(FScope.Text(ARoutine, LNode), LName) then Continue;
      var LUp: TTSNode:= LNode.Parent;
      if (LUp.NodeType = V210_ASSIGN) and V210Same(LUp.ChildByField(V210_F_LHS), LNode) then
      begin
        var LKey: string:= KeyOf(FScope.Text(ARoutine, LUp.ChildByField(V210_F_RHS)), FScope.FileIdOf(ARoutine), LIsValue);
        if not LIsValue then Exit(nil);
        if not MatchStr(LKey, Result) then Result:= Result + [LKey];
        Continue;
      end;
      while not (LUp.IsNull or MatchStr(LUp.NodeType, [V210_CALL, V210_ASSIGN, V210_STATEMENT, V210_ROUTINE])) do LUp:= LUp.Parent;
      if LUp.IsNull or (LUp.NodeType <> V210_CALL) then Continue;
      { an argument of anything but a send can be a var parameter }
      var LCalled: string:= FScope.Text(ARoutine, LUp.ChildByField(V210_F_ENTITY));
      var LIsSend: Boolean:= False;
      for var LSend: TSend in SENDS do LIsSend:= LIsSend or SameText(LSend.Name, LCalled.Substring(LCalled.LastIndexOf(DOT) + 1));
      if not LIsSend then Exit(nil);
    end;
  finally
    LNodes.Free;
  end;
  if Length(Result) > MAX_NUMBERS then Result:= nil;
end;

function TFlowMessages.OriginOf(ARoutineId: Int64; AHasSender: Boolean; out AOrigin: TFlowOrigin): Boolean;
var
  LValue: Integer;
begin
  Result:= False;
  AOrigin:= Default(TFlowOrigin);
  for var LHandler: THandler in FHandlers do
  begin
    if LHandler.RoutineId <> ARoutineId then Continue;
    var LIsWindows: Boolean:= TryStrToInt(LHandler.Key.Replace(VALUE_MARK, ''), LValue) and (LValue < WM_USER_VALUE);
    AOrigin.Kind:= fkMessage;
    AOrigin.Name:= LHandler.Text;
    AOrigin.HandlerId:= ARoutineId;
    AOrigin.DelayMs:= FLOW_NO_DELAY;
    AOrigin.Note:= if LIsWindows then NOTE_WINDOWS else NOTE_NO_SENDER;
    Exit(LIsWindows or not AHasSender);
  end;
end;

function TFlowMessages.TryLinks(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TPathNode; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>; var AOutside: TFlowOutside): Boolean;
var
  LSend: TSend;
  LIsValue: Boolean;
  LMs: Int64;
begin
  Result:= False;
  if ACall.TargetId <> 0 then Exit;
  var LArgs: TArray<TTSNode>:= PathArgsOf(ANode.Node);
  var LLink: TFlowLink:= ABase;
  LLink.Kind:= fkMessage;
  var LIsApi: Boolean:= (ACall.Receiver = '') or MatchText(ACall.Receiver, WINDOWS_UNITS);
  if LIsApi and SameText(ACall.Name, SET_TIMER) and (Length(LArgs) = TIMER_ARGS) then
  begin
    LLink.Kind:= fkTimer;
    LLink.Time:= ftDelayed;
    LLink.Via:= SET_TIMER;
    if CmpIntLiteral(KeyOf(FScope.Text(ARoutine, LArgs[TIMER_ARG_MS]), FScope.FileIdOf(ARoutine), LIsValue).Replace(VALUE_MARK, ''), LMs) then
      LLink.DelayMs:= LMs;
    var LProc: string:= FScope.Text(ARoutine, LArgs[TIMER_ARG_PROC]);
    if SameText(LProc, WORD_NIL) then
    begin
      var LIsSet: Boolean:= False;
      for var LOne: TWindow in WindowsOf(ARoutine, LArgs[0], 0) do LIsSet:= Connect(LLink, LOne, WM_TIMER_KEY, ALinks) or LIsSet;
      if not LIsSet then TFlowOutside.Add(AOutside.Messages, SET_TIMER);
    end
    else
    begin
      LLink.Confidence:= fcUnknown;
      LLink.Note:= Format(NOTE_CALLBACK, [LProc]);
      ALinks.Add(LLink);
    end;
    Exit(True);
  end;
  for LSend in SENDS do
  begin
    var LIsPerform: Boolean:= LSend.Name = PERFORM;
    if not SameText(ACall.Name, LSend.Name) or (Length(LArgs) <> LSend.ArgCount) or not (LIsApi or LIsPerform) then Continue;
    LLink.Time:= LSend.Time;
    LLink.Via:= FScope.Text(ARoutine, LArgs[LSend.MessageArg]);
    var LKey: string:= KeyOf(LLink.Via, FScope.FileIdOf(ARoutine), LIsValue);
    LLink.Confidence:= fcUnknown;
    var LRunTime: Boolean:= not LIsValue and IsVariable(ARoutine, V210Unwrap(LArgs[LSend.MessageArg]));
    var LKeys: TArray<string>:= [LKey];
    var LIsHeld: Boolean:= LRunTime;
    if LRunTime then
    begin
      LKeys:= NumbersOf(ARoutine, V210Unwrap(LArgs[LSend.MessageArg]));
      LRunTime:= LKeys = nil;
      if not LRunTime then LLink.Note:= if Length(LKeys) = 1 then Format(NOTE_HELD, [LLink.Via]) else Format(NOTE_ONE_NUMBER, [Length(LKeys), LLink.Via]);
    end;
    if LRunTime or (LSend.Name = POST_THREAD) then
    begin
      LLink.Note:= if LRunTime then NOTE_NUMBER else NOTE_THREAD;
      ALinks.Add(LLink);
      Exit(True);
    end;
    var LWindow: TWindow:= Default(TWindow);
    var LWindows: TArray<TWindow>:= nil;
    if not LIsPerform then LWindows:= WindowsOf(ARoutine, LArgs[LSend.WindowArg], 0)
    else if ACall.Receiver = '' then LWindow:= OwnerOfBare(ARoutine, ANode.Node)
    else
    begin
      LWindow.Sure:= True;
      LWindow.Shown:= ACall.Receiver;
      LWindow.Owner:= FScope.TypeOf(ARoutine, ANode.Node.Parent.ChildByField(V210_F_LHS));
      LWindow.Known:= LWindow.Owner.Known;
    end;
    if LIsPerform then LWindows:= [LWindow];
    LWindow:= LWindows[0];
    if Length(LWindows) > 1 then LLink.Note:= Format(NOTE_ONE_WINDOW, [Length(LWindows), LWindow.Shown]);
    var LIsConnected: Boolean:= False;
    for var LEach: string in LKeys do
      for var LOne: TWindow in LWindows do
      begin
        { a number out of a variable is never high }
        var LUsed: TWindow:= LOne;
        LUsed.Sure:= LOne.Sure and not LIsHeld;
        LIsConnected:= Connect(LLink, LUsed, LEach, ALinks) or LIsConnected;
      end;
    if LIsConnected then Exit(True);
    LKey:= LKeys[0];
    if IsJudged(LKey) then TFlowOutside.Add(AOutside.Messages, Format(TO_WINDOW, [LLink.Via, if LWindow.Known then LWindow.Owner.Name else LWindow.Shown]))
    else
    begin
      LLink.Note:= NOTE_VALUE;
      ALinks.Add(LLink);
    end;
    Exit(True);
  end;
end;

function TFlowMessages.HandlerIn(AClassId: Int64; const AKey: string): Int64;
begin
  Result:= 0;
  for var LClass: Int64 in FScope.ChainOf(AClassId) do
  begin
    for var LHandler: THandler in FHandlers do
      if (LHandler.ClassId = LClass) and (LHandler.Key = AKey) then Result:= LHandler.RoutineId;
    if Result <> 0 then Exit;
  end;
end;

function TFlowMessages.IsHandled(const AKey: string): Boolean;
begin
  Result:= False;
  for var LHandler: THandler in FHandlers do Result:= Result or (LHandler.Key = AKey);
end;

function TFlowMessages.InheritedHandler(ARoutineId: Int64): Int64;
begin
  Result:= 0;
  for var LOwn: THandler in FHandlers do
    if LOwn.RoutineId = ARoutineId then
    begin
      var LChain: TArray<Int64>:= FScope.ChainOf(LOwn.ClassId);
      for var I: Integer:= 1 to High(LChain) do
        for var LHandler: THandler in FHandlers do
          if (LHandler.ClassId = LChain[I]) and (LHandler.Key = LOwn.Key) then Exit(LHandler.RoutineId);
      Exit;
    end;
end;

end.
