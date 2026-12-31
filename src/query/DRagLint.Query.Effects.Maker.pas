unit DRagLint.Query.Effects.Maker;

/// <summary>2.14 LAZYFIX314: does making an object change something outside of the new object?</summary>
/// <remarks>The stored effect fact of a constructor says "writes its own fields" and "a part is not known" for TStringList.Create and
/// for a constructor that puts Self into a global list alike. This unit reads the code that runs when the object is made and tells
/// the second from the first. It adds nothing to an index.</remarks>

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>Reads everything that runs in the new object while it is made: the constructor, the inherited ones, the methods they
  /// call on the object, AfterConstruction, and the constructors of the objects made on the way.</summary>
  /// <remarks>In doubt the answer is "outside". Not thread-safe. The stores belong to the caller.</remarks>
  TMakerCheck = class  // dl:ok high-response@a489 -- one worklist walk over two indexes; its helpers share the queue and the class chain
  strict private type
    TPlace = record
      Store : ISymbolStore;
      Symbol: TSymbol;
      Chain : Integer;      { position in FChains; -1: a routine without an object of its own }
      IsFixed: Boolean;     { the arguments of the making call hold nothing of anybody else }
    end;
    TRoot = (rtInside, rtParam, rtType, rtRoutine, rtOutside, rtUnknown);
    TCallRow = record
      Name, Receiver, Target: string;
      EdgeTo: Int64;
      IsCertain: Boolean;
      Line, Col: Integer;
    end;
    TCallee = record
      Store    : ISymbolStore;
      Symbol   : TSymbol;     { Id = 0: in no index }
      Receiver : string;      { without a leading Self }
      Arguments: Integer;     { -1: not known }
      IsFixed, IsRaised: Boolean;
    end;
  strict private
    FStore  : ISymbolStore;
    FLibrary: ISymbolStore;
    FSources: TDictionary<string, TArray<string>>;
    FChains : TObjectList<TList<TPlace>>;
    FNext   : TQueue<TPlace>;
    FSeen   : TDictionary<string, Boolean>;
    FUnread : string; { why '' proves nothing }
    function BodyOf(const APlace: TPlace; out ALines: TArray<string>): Boolean;
    function LinesOf(const APath: string): TArray<string>;
    function LibraryAncestors(const APath, AName: string; AIsGeneric: Boolean): TArray<TSymbol>;
    function CallsOf(const APlace: TPlace): TArray<TCallRow>;
    procedure AddClass(const AStore: ISymbolStore; const AClass: TSymbol; AChain: TList<TPlace>);
    function NewChain(const AStore: ISymbolStore; const AClass: TSymbol): Integer;
    procedure Enqueue(const AStore: ISymbolStore; const ARoutine: TSymbol; AChain: Integer; AIsFixed: Boolean);
    function EnqueueNamed(const AName, ASignature: string; AArguments, AChain: Integer; AIsFixed: Boolean): Boolean;
    function IsOfChain(const ARoutine: TSymbol; const AStore: ISymbolStore; AChain: Integer): Boolean;
    procedure EnqueueMaker(const AStore: ISymbolStore; const AMaker, AClass: TSymbol; AIsFixed: Boolean);
    function RootKind(const APlace: TPlace; const ABody, ARoot: string): TRoot;
    function IsOwnField(const APlace: TPlace; const ABody, AName: string): Boolean;
    function HandsOutSelf(const APlace: TPlace; const ABody: string): string;
    function AssignsOutside(const APlace: TPlace; const ABody: string): string;
    function CalleeOf(const APlace: TPlace; const ABody: string; const ALines: TArray<string>; const ACall: TCallRow): TCallee;
    function FollowsOwn(const APlace: TPlace; const ACall: TCallRow; const ACallee: TCallee): Boolean;
    procedure FollowStatic(const APlace: TPlace; const ACallee: TCallee);
    class function IsHarmless(const ACall: TCallRow; const ACalls: TArray<TCallRow>; const ACallee: TCallee): Boolean; static;
    function JudgeCall(const APlace: TPlace; const ABody: string; const ALines: TArray<string>; const ACall: TCallRow; const ACalls: TArray<TCallRow>): string;
    function Judge(const APlace: TPlace): string;
  public
    /// <summary>Opens the check over the indexes of a run.</summary>
    /// <param name="AStore">The project index.</param>
    /// <param name="ALibrary">The library index, or nil.</param>
    constructor Create(const AStore, ALibrary: ISymbolStore);
    /// <summary>Frees what was read; the stores stay open.</summary>
    destructor Destroy; override;
    /// <summary>The first thing that making an object of the class changes or can be reached by outside of the object.</summary>
    /// <param name="AStore">The index that holds AClass and AMakers: one of the two of Create.</param>
    /// <param name="AClass">The class that is made.</param>
    /// <param name="AMakerStore">The index that holds AMakers.</param>
    /// <param name="AMakers">The constructors the call may run; nil: none is known by name.</param>
    /// <param name="AIsFixed">True when the arguments of the call are constants or belong to the caller alone (see ArgumentsAreFixed).</param>
    /// <param name="AUnread">Out: '' when the source of all of it was read; else what is missing, and an empty result proves nothing.</param>
    /// <returns>A text that names the routine and what it does; '' when nothing was found.</returns>
    /// <remarks>Reported: a write of a global or class variable, a call on an object the new one does not hold unless that call is
    /// proved to change nothing, and Self (or one of its methods) given to other code. A parameter that gets Self counts only when
    /// AIsFixed is False: with nil as the owner nobody gets it.</remarks>
    function Outside(const AStore: ISymbolStore; const AClass: TSymbol; const AMakerStore: ISymbolStore; const AMakers: TArray<TSymbol>;
      AIsFixed: Boolean; out AUnread: string): string;
    /// <summary>What a call of a method writes into its object, when the object is of the class that declares the method.</summary>
    /// <param name="AStore">The index that holds AMethods.</param>
    /// <param name="AMethods">The methods the call may run.</param>
    /// <returns>A text that names the routine and the write; '' when none was found, which proves nothing.</returns>
    /// <remarks>The stored fact of a virtual method, and of each caller of one, is "not known". An override in a class below may do
    /// otherwise: for a refactoring that has to leave a call where it is when it probably changes something.</remarks>
    function WritesObject(const AStore: ISymbolStore; const AMethods: TArray<TSymbol>): string;
    /// <summary>Are the arguments of a call constants, or names the caller owns?</summary>
    /// <param name="AText">Source from the first character behind the called name, comments and strings blanked.</param>
    /// <param name="AOwn">The names the caller owns.</param>
    /// <returns>True also for a call without arguments. False when the list does not end in AText.</returns>
    class function ArgumentsAreFixed(const AText: string; const AOwn: TArray<string>): Boolean; static;
    /// <summary>How many arguments a call has.</summary>
    /// <param name="AText">Source from the first character behind the called name, comments and strings blanked.</param>
    /// <returns>-1 when the list does not end in AText.</returns>
    class function ArgumentCount(const AText: string): Integer; static;
    /// <summary>Can a routine be called with so many arguments?</summary>
    /// <param name="ASignature">Signature text as the index stores it.</param>
    /// <param name="ACount">The number of arguments; -1: not known.</param>
    /// <returns>True also when ACount is -1.</returns>
    class function TakesArguments(const ASignature: string; ACount: Integer): Boolean; static;
  end;

/// <summary>The other half of a lock call: Leave for Enter, Enter for Leave.</summary>
/// <param name="AName">A method name.</param>
/// <returns>'' for a name that takes or gives back no lock.</returns>
function LockPartner(const AName: string): string;

/// <summary>A type name without its type arguments: `TList&lt;TPair&lt;A,B&gt;&gt;.Create` -> `TList.Create`.</summary>
/// <param name="AText">Source text of a name.</param>
/// <returns>AText when it has none.</returns>
function WithoutTypeArgs(const AText: string): string;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Classes
  , System.RegularExpressions
  , FireDAC.Stan.Param // dl:unit FireDAC.Stan.Param accepted -- TFDParam.AsLargeInt is inline: dcc expands it only with the declaring unit in uses (H2443)
  , FireDAC.Comp.Client
  , DRagLint.Core.Encoding
  , DRagLint.Analysis.Purity
  , DRagLint.Query.Effects
  , DRagLint.Storage.SQLite
  ;

const
  { more routines than this are not followed }
  MAX_ROUTINES = 400;
  LOCK_TAKE: array[0..7] of string = ('Enter', 'Acquire', 'Lock', 'LockList', 'BeginRead', 'BeginWrite', 'ReadLock', 'WriteLock');
  LOCK_GIVE: array[0..7] of string = ('Leave', 'Release', 'Unlock', 'UnlockList', 'EndRead', 'EndWrite', 'ReadUnlock', 'WriteUnlock');
  ROUTINES = [skFunction, skProcedure, skMethod, skConstructor, skDestructor];
  FIELDS = [skField, skVarDecl]; { the index calls a field of a `private var` section a variable }
  ROOT_CLASS = 'TObject';
  { what the RTL calls on each new object }
  RUN_BY_RTL: array[0..1] of string = ('NewInstance', 'AfterConstruction');
  WORD_SELF = 'self';
  WORD_INHERITED = 'inherited';
  PROVEN_FREE = 1;
  RX_TYPE_ARGS = '<[^<>]*>';
  RX_IDENT = '\b[a-z_]\w*';
  SQL_CALLS = 'SELECT r.name_text, COALESCE(r.receiver_text, ''''), COALESCE(r.external_target, ''''), COALESCE(e.target_symbol_id, 0), r.start_line, r.start_col, COALESCE(e.confidence, '''') ' +
    'FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id WHERE r.enclosing_symbol_id = :id ' +
    'AND (r.kind = ''call'' OR r.external_kind = ''parenless-call'' OR EXISTS (SELECT 1 FROM symbols s WHERE s.id = e.target_symbol_id AND s.name = r.name_text COLLATE NOCASE)) ' +
    'ORDER BY r.start_line, r.start_col, r.id';

function LockPartner(const AName: string): string;
begin
  Result:= '';
  for var LPair: Integer:= 0 to High(LOCK_TAKE) do
    if SameText(AName, LOCK_TAKE[LPair]) then Exit(LOCK_GIVE[LPair])
    else if SameText(AName, LOCK_GIVE[LPair]) then Exit(LOCK_TAKE[LPair]);
end;

function WithoutTypeArgs(const AText: string): string;
begin
  Result:= AText;
  while TRegEx.IsMatch(Result, RX_TYPE_ARGS) do Result:= TRegEx.Replace(Result, RX_TYPE_ARGS, '');
end;

{ Stands the field declared on a line in a `class var` section? The nearest line above that opens a section or declares a member decides. }
function IsClassVariable(const ALines: TArray<string>; ALine: Integer): Boolean;
begin
  var LClassVar: TRegEx:= TRegEx.Create('\bclass\s+(var|threadvar)\b', [roIgnoreCase]);
  var LOpens: TRegEx:= TRegEx.Create('^\s*(strict\s+)?(private|protected|public|published|automated|var|threadvar|const|type)\b|=\s*(packed\s+)?class\b' +
    '|^\s*(class\s+)?(procedure|function|constructor|destructor|property|operator)\b', [roIgnoreCase]);
  for var LLine: Integer:= ALine downto 1 do
  begin
    var LText: string:= MaskLinePreservingColumns(ALines[LLine - 1]);
    if LClassVar.IsMatch(LText) then Exit(True);
    if LOpens.IsMatch(LText) then Exit(False);
  end;
  Result:= False;
end;

function ParameterCount(const ASignature: string): Integer;
var
  LParam: TSignatureParam;
begin
  Result:= 0;
  while SignatureParam(ASignature, Result, LParam) do
  begin
    if LParam.Name = '' then Exit;
    Inc(Result);
  end;
end;

{ Have two signatures the same parameter types? The names may differ, and a type may be named with its unit. }
function SameParameters(const ALeft, ARight: string): Boolean;
var
  LLeft, LRight: TSignatureParam;

  function Leaf(const AType: string): string;
  begin
    Result:= AType;
    if Pos('=', Result) > 0 then Result:= Copy(Result, 1, Pos('=', Result) - 1);
    Result:= TRegEx.Replace(Result, '\w+\.|\s', '');
  end;

begin
  if ParameterCount(ALeft) <> ParameterCount(ARight) then Exit(False);
  for var LAt: Integer:= 0 to ParameterCount(ALeft) - 1 do
  begin
    SignatureParam(ALeft, LAt, LLeft);
    SignatureParam(ARight, LAt, LRight);
    if not SameText(Leaf(LLeft.TypeName), Leaf(LRight.TypeName)) then Exit(False);
  end;
  Result:= True;
end;

{ ---- TMakerCheck ---- }

constructor TMakerCheck.Create(const AStore, ALibrary: ISymbolStore);
begin
  inherited Create;
  FStore  := AStore;
  FLibrary:= ALibrary;
  FSources:= TDictionary<string, TArray<string>>.Create;
  FChains := TObjectList<TList<TPlace>>.Create;
  FNext   := TQueue<TPlace>.Create;
  FSeen   := TDictionary<string, Boolean>.Create;
end;

destructor TMakerCheck.Destroy;
begin
  FSeen.Free;
  FNext.Free;
  FChains.Free;
  FSources.Free;
  inherited Destroy;
end;

{ The lines of a source file; nil when it is not there. }
function TMakerCheck.LinesOf(const APath: string): TArray<string>;
begin
  if FSources.TryGetValue(APath, Result) then Exit;
  Result:= nil;
  try
    if (APath <> '') and FileExists(APath) then Result:= ReadSourceFileLines(APath);
  except
    on EStreamError do Result:= nil; { a locked file: what it holds is not known }
  end;
  FSources.Add(APath, Result);
end;

{ The lines of a routine, comments and strings blanked, columns kept. }
function TMakerCheck.BodyOf(const APlace: TPlace; out ALines: TArray<string>): Boolean;
var
  LInBrace, LInParen: Boolean;
begin
  ALines:= nil;
  var LAll: TArray<string>:= LinesOf(APlace.Store.GetFilePath(if APlace.Symbol.ImplFileId > 0 then APlace.Symbol.ImplFileId else APlace.Symbol.FileId));
  if (APlace.Symbol.ImplStartLine < 1) or (APlace.Symbol.ImplEndLine > Length(LAll)) then Exit(False);
  LInBrace:= False;
  LInParen:= False;
  for var LLine: Integer:= APlace.Symbol.ImplStartLine to APlace.Symbol.ImplEndLine do
    ALines:= ALines + [MaskLineKeepingColumns(LAll[LLine - 1], LInBrace, LInParen)];
  { the file must still hold the routine there }
  Result:= (ALines <> nil) and ContainsText(ALines[0], APlace.Symbol.Name);
end;

function TMakerCheck.CallsOf(const APlace: TPlace): TArray<TCallRow>;
begin
  Result:= nil;
  if APlace.Store is not TSQLiteSymbolStore then
  begin
    FUnread:= 'there is no index';
    Exit;
  end;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= TSQLiteSymbolStore(APlace.Store).GetConnection;
    LQuery.SQL.Text:= SQL_CALLS;
    LQuery.ParamByName('id').AsLargeInt:= APlace.Symbol.Id;
    LQuery.Open;
    while not LQuery.Eof do
    begin
      var LCall: TCallRow;
      LCall.Name:= LQuery.Fields[0].AsString;
      LCall.Receiver:= WithoutTypeArgs(LQuery.Fields[1].AsString);
      LCall.Target:= LQuery.Fields[2].AsString;
      LCall.EdgeTo:= LQuery.Fields[3].AsLargeInt;
      LCall.Line:= LQuery.Fields[4].AsInteger;
      LCall.Col:= LQuery.Fields[5].AsInteger;
      LCall.IsCertain:= LQuery.Fields[6].AsString = 'certain';
      Result:= Result + [LCall];
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

{ The classes and interfaces of the library with this name, of the units the file names when there is one. }
function TMakerCheck.LibraryAncestors(const APath, AName: string; AIsGeneric: Boolean): TArray<TSymbol>;
begin
  Result:= nil;
  if not Assigned(FLibrary) then Exit;
  var LNamed: TArray<TSymbol>:= nil;
  var LText: string:= string.Join(#10, LinesOf(APath));
  for var LFound: TSymbol in FLibrary.FindSymbolsByNameAnyCase(AName) do
  begin
    if LFound.Kind not in [skClass, skInterface] then Continue;
    if (LFound.GenericParams <> '') <> AIsGeneric then Continue;
    Result:= Result + [LFound];
    var LUnit: string:= Copy(LFound.QualifiedName, 1, Length(LFound.QualifiedName) - Length(LFound.Name) - 1);
    { `Contnrs` stands for System.Contnrs }
    if TRegEx.IsMatch(LText, '(?<![\w.])(' + TRegEx.Escape(LUnit) + '|' + Copy(LUnit, LastDelimiter('.', LUnit) + 1, MaxInt) + ')\s*[,;]', [roIgnoreCase]) then LNamed:= LNamed + [LFound];
  end;
  if LNamed <> nil then Result:= LNamed;
end;

{ A class and its ancestors, those of a project class in the library too. }
procedure TMakerCheck.AddClass(const AStore: ISymbolStore; const AClass: TSymbol; AChain: TList<TPlace>);
begin
  var LPlace: TPlace:= Default(TPlace);
  LPlace.Store:= AStore;
  LPlace.Symbol:= AClass;
  AChain.Add(LPlace);
  for var LEdge: TTypeAncestor in AStore.GetTransitiveAncestors(AClass.Id) do
  begin
    if LEdge.SymbolId > 0 then
    begin
      LPlace.Symbol:= AStore.GetSymbolById(LEdge.SymbolId);
      if LPlace.Symbol.Kind = skClass then AChain.Add(LPlace)
      else if LPlace.Symbol.Kind <> skInterface then FUnread:= LEdge.Name + ' is no class';
      Continue;
    end;
    var LLeaf: string:= WithoutTypeArgs(LEdge.Name);
    LLeaf:= Copy(LLeaf, LastDelimiter('.', LLeaf) + 1, MaxInt);
    if SameText(LLeaf, ROOT_CLASS) then Continue;
    var LFound: TArray<TSymbol>:= if AStore = FStore then LibraryAncestors(AStore.GetFilePath(AClass.FileId), LLeaf, LEdge.TypeArgs <> '') else nil;
    if Length(LFound) > 1 then FUnread:= 'which ' + LEdge.Name + ' is its ancestor is not certain'
    else if LFound = nil then FUnread:= 'the ancestor ' + LEdge.Name + ' is in no index of this run'
    else if LFound[0].Kind = skClass then AddClass(FLibrary, LFound[0], AChain);
  end;
end;

function TMakerCheck.NewChain(const AStore: ISymbolStore; const AClass: TSymbol): Integer;
begin
  for Result:= 0 to FChains.Count - 1 do
    if (FChains[Result][0].Store = AStore) and (FChains[Result][0].Symbol.Id = AClass.Id) then Exit;
  Result:= FChains.Add(TList<TPlace>.Create);
  if AClass.Kind <> skClass then FUnread:= AClass.Name + ' is no class';
  AddClass(AStore, AClass, FChains[Result]);
end;

procedure TMakerCheck.Enqueue(const AStore: ISymbolStore; const ARoutine: TSymbol; AChain: Integer; AIsFixed: Boolean);
begin
  if not FSeen.TryAdd(Format('%d|%d|%d|%d', [Ord(AStore = FStore), ARoutine.Id, AChain, Ord(AIsFixed)]), True) then Exit;
  if FSeen.Count > MAX_ROUTINES then
  begin
    FUnread:= 'it runs too many routines';
    Exit;
  end;
  var LPlace: TPlace;
  LPlace.Store:= AStore;
  LPlace.Symbol:= ARoutine;
  LPlace.Chain:= AChain;
  LPlace.IsFixed:= AIsFixed;
  FNext.Enqueue(LPlace);
end;

{ Every method of this name the object has that takes so many arguments (-1: any), or
  the same parameters as ASignature when that is given. The class that is made is known, so an override
  runs. False: it has none of the name. TObject itself does nothing but allocate. }
function TMakerCheck.EnqueueNamed(const AName, ASignature: string; AArguments, AChain: Integer; AIsFixed: Boolean): Boolean;
begin
  Result:= False;
  if AChain < 0 then Exit;
  if SameText(AName, 'Create') then Result:= True;
  for var LClass: TPlace in FChains[AChain].ToArray do
    for var LMember: TSymbol in LClass.Store.FindAllChildSymbols(LClass.Symbol.Id) do
      if (LMember.Kind in ROUTINES) and SameText(LMember.Name, AName) then
      begin
        Result:= True;
        if not SameText(LClass.Symbol.Name, ROOT_CLASS) and
          (if ASignature <> '' then SameParameters(ASignature, LMember.Signature) else TakesArguments(LMember.Signature, AArguments)) then Enqueue(LClass.Store, LMember, AChain, AIsFixed);
      end;
end;

function TMakerCheck.IsOfChain(const ARoutine: TSymbol; const AStore: ISymbolStore; AChain: Integer): Boolean;
begin
  Result:= False;
  for var LClass: TPlace in FChains[AChain] do
    if (LClass.Store = AStore) and (LClass.Symbol.Id = ARoutine.ParentId) then Exit(True);
end;

procedure TMakerCheck.EnqueueMaker(const AStore: ISymbolStore; const AMaker, AClass: TSymbol; AIsFixed: Boolean);
begin
  var LChain: Integer:= NewChain(AStore, AClass);
  if (AMaker.Id > 0) and not SameText(AClass.Name, ROOT_CLASS) then Enqueue(AStore, AMaker, LChain, AIsFixed);
  for var LName: string in RUN_BY_RTL do EnqueueNamed(LName, '', 0, LChain, AIsFixed);
end;

{ What the first name of a receiver or of the left side of an assignment is. }
function TMakerCheck.RootKind(const APlace: TPlace; const ABody, ARoot: string): TRoot;  // dl:ok too-many-exit-points@b936 -- a name is looked up in one scope after the other; the first hit is the answer
begin
  if (ARoot = '') or MatchText(ARoot, [WORD_SELF, WORD_INHERITED, 'Result']) then Exit(rtInside);
  var LRoutine: TSymbol:= APlace.Symbol;
  while LRoutine.Kind in ROUTINES do
  begin
    for var LChild: TSymbol in APlace.Store.FindAllChildSymbols(LRoutine.Id) do
      if SameText(LChild.Name, ARoot) then
        if LChild.Kind = skParam then Exit(rtParam)
        else if LChild.Kind = skLocalVar then Exit(rtInside);
    if LRoutine.ParentId <= 0 then Break;
    LRoutine:= APlace.Store.GetSymbolById(LRoutine.ParentId); { a nested routine sees the locals around it }
  end;
  { declared in the text: an inline variable, or one of a nested routine or of a branch this build leaves out }
  if TRegEx.IsMatch(ABody, '\bvar\s+' + ARoot + '\b|\bconst\s+' + ARoot + '\s*(:|=)|\b' + ARoot + '\s*(,\s*\w+\s*)*:(?!=)', [roIgnoreCase]) then Exit(rtInside);
  if APlace.Chain >= 0 then
    for var LClass: TPlace in FChains[APlace.Chain] do
      for var LMember: TSymbol in LClass.Store.FindAllChildSymbols(LClass.Symbol.Id) do
        if SameText(LMember.Name, ARoot) then
        begin
          if LMember.Kind in ROUTINES then Exit(rtUnknown);
          var LAll: TArray<string>;
          var LDecl: TPlace:= LClass;
          LDecl.Symbol:= LMember;
          LDecl.Symbol.ImplFileId:= 0;
          LDecl.Symbol.ImplStartLine:= LMember.StartLine;
          LDecl.Symbol.ImplEndLine:= LMember.StartLine;
          if not BodyOf(LDecl, LAll) then Exit(rtUnknown);
          if LMember.Kind in FIELDS then
            Exit(if IsClassVariable(LinesOf(LClass.Store.GetFilePath(LMember.FileId)), LMember.StartLine) then rtOutside else rtInside);
          Exit(if TRegEx.IsMatch(LAll[0], '\bclass\s+property\b', [roIgnoreCase]) then rtOutside else rtInside);
        end;
  Result:= rtUnknown;
  for var LStore: ISymbolStore in [FStore, FLibrary] do
    if Assigned(LStore) then
      for var LSymbol: TSymbol in LStore.FindSymbolsByNameAnyCase(ARoot) do
        case LSymbol.Kind of
          skVarDecl, skConstDecl: Exit(rtOutside);
          skFunction: Result:= rtRoutine;
          skForm, skClass, skRecord, skInterface, skTypeAlias, skClassRef, skEnum, skUnit: if Result = rtUnknown then Result:= rtType;
        end;
end;

{ An instance field of the object, not a local of the same name. }
function TMakerCheck.IsOwnField(const APlace: TPlace; const ABody, AName: string): Boolean;
begin
  Result:= False;
  if RootKind(APlace, ABody, AName) <> rtInside then Exit;
  for var LLocal: TSymbol in APlace.Store.FindAllChildSymbols(APlace.Symbol.Id) do
    if SameText(LLocal.Name, AName) then Exit;
  for var LClass: TPlace in FChains[APlace.Chain] do
    for var LMember: TSymbol in LClass.Store.FindAllChildSymbols(LClass.Symbol.Id) do
      if (LMember.Kind in FIELDS) and SameText(LMember.Name, AName) then Exit(True);
end;

{ Self, or a method that carries it, in the hands of other code. '' = no. }
function TMakerCheck.HandsOutSelf(const APlace: TPlace; const ABody: string): string;
begin
  Result:= '';
  var LCallHead: TRegEx:= TRegEx.Create('\b([a-z_]\w*)(\.\w+)*\.\w+\s*\([^();]*$', [roIgnoreCase]);
  var LLeftSide: TRegEx:= TRegEx.Create('(?:;|\bbegin\b|\bthen\b|\belse\b)\s*([a-z_]\w*)\s*:=\s*$', [roIgnoreCase]);
  var LStatementEnd: TRegEx:= TRegEx.Create('^\s*(;|\bend\b|\belse\b)', [roIgnoreCase]);
  var LHasResult: TRegEx:= TRegEx.Create('(^|\))\s*:');
  for var LSelf: TMatch in TRegEx.Matches(ABody, '\bself\b(?!\s*\.)', [roIgnoreCase]) do
  begin
    { AOwner.InsertComponent(Self): with nil as the argument nobody gets it }
    var LCall: TMatch:= LCallHead.Match(Copy(ABody, 1, LSelf.Index - 1));
    if APlace.IsFixed and LCall.Success and (RootKind(APlace, ABody, LCall.Groups[1].Value) = rtParam) then Continue;
    { FList:= Self keeps the object in itself, unless the routine gives that field away }
    var LKeep: TMatch:= LLeftSide.Match(Copy(ABody, 1, LSelf.Index - 1));
    if LKeep.Success and LStatementEnd.IsMatch(Copy(ABody, LSelf.Index + Length(WORD_SELF), MaxInt)) and
      IsOwnField(APlace, ABody, LKeep.Groups[1].Value) and
      not TRegEx.IsMatch(ABody, '(:=|\(|,)\s*' + LKeep.Groups[1].Value + '\s*(;|\)|,)', [roIgnoreCase]) then Continue;
    Exit('gives Self to other code');
  end;
  if TRegEx.IsMatch(ABody, '(:=|\(|,)\s*(reference\s+to\s+)?(procedure|function)\b', [roIgnoreCase]) then Exit('makes an anonymous method that can hold Self');
  for var LArg: TMatch in TRegEx.Matches(ABody, '(?<=[(,])\s*@?(?:self\.)?([a-z_]\w*)\s*(?=[),])', [roIgnoreCase]) do
    for var LClass: TPlace in FChains[APlace.Chain] do
      for var LMember: TSymbol in LClass.Store.FindAllChildSymbols(LClass.Symbol.Id) do
        if (LMember.Kind in ROUTINES) and SameText(LMember.Name, LArg.Groups[1].Value) and not LMember.IsClassMethod and
          not LHasResult.IsMatch(LMember.Signature) then
          if RootKind(APlace, ABody, LArg.Groups[1].Value) = rtUnknown then Exit('gives its method ' + LMember.Name + ' to other code');
end;

{ An assignment to, or into, something that is not of the object. '' = none. The stored fact names most of them; it keeps one witness only. }
function TMakerCheck.AssignsOutside(const APlace: TPlace; const ABody: string): string;
begin
  Result:= '';
  for var LLeft: TMatch in TRegEx.Matches(ABody, '(?:^|;|\bthen\b|\belse\b|\bdo\b|\bbegin\b|\btry\b|\bfinally\b|\brepeat\b|(?<!:):(?!=))\s*([a-z_]\w*)\s*((?:[.\[^][^;:=]*)?):=', [roIgnoreCase]) do
    if RootKind(APlace, ABody, LLeft.Groups[1].Value) = rtOutside then Exit('assigns ' + LLeft.Groups[1].Value + Trim(LLeft.Groups[2].Value));
end;

{ The routine a call runs as far as an index knows it, and what its arguments are. }
function TMakerCheck.CalleeOf(const APlace: TPlace; const ABody: string; const ALines: TArray<string>; const ACall: TCallRow): TCallee;
begin
  Result:= Default(TCallee);
  Result.Store:= APlace.Store;
  Result.Arguments:= -1;
  Result.Receiver:= Trim(ACall.Receiver);
  if StartsText(WORD_SELF + '.', Result.Receiver) then Result.Receiver:= Copy(Result.Receiver, Length(WORD_SELF) + 2, MaxInt);
  if ACall.EdgeTo > 0 then Result.Symbol:= APlace.Store.GetSymbolById(ACall.EdgeTo)
  else if (ACall.Target <> '') and Assigned(FLibrary) then
    for var LFound: TSymbol in FLibrary.FindSymbolsByQualifiedName(ACall.Target) do
      if (LFound.Kind in ROUTINES) and (Result.Symbol.Id = 0) then
      begin
        Result.Symbol:= LFound;
        Result.Store:= FLibrary;
      end;
  var LIndex: Integer:= ACall.Line - APlace.Symbol.ImplStartLine;
  if (LIndex < 0) or (LIndex >= Length(ALines)) then Exit;
  { names of this routine that are no parameter are the new object's or its own }
  var LText: string:= Copy(ALines[LIndex], ACall.Col + Length(ACall.Name), MaxInt);
  var LOwn: TArray<string>:= nil;
  for var LName: TMatch in TRegEx.Matches(LText, RX_IDENT, [roIgnoreCase]) do
  begin
    var LKind: TRoot:= RootKind(APlace, ABody, LName.Value);
    if (LKind = rtInside) or ((LKind = rtParam) and APlace.IsFixed) then LOwn:= LOwn + [LName.Value];
  end;
  Result.IsFixed:= ArgumentsAreFixed(LText, LOwn);
  Result.Arguments:= ArgumentCount(LText);
  Result.IsRaised:= TRegEx.IsMatch(Copy(ALines[LIndex], 1, ACall.Col - 1), '\braise\b[^;]*$', [roIgnoreCase]);
end;

{ A call on the object itself is followed; False: it is none. }
function TMakerCheck.FollowsOwn(const APlace: TPlace; const ACall: TCallRow; const ACallee: TCallee): Boolean;
begin
  if (APlace.Chain < 0) or not MatchText(ACallee.Receiver, ['', WORD_SELF, WORD_INHERITED]) then Exit(False);
  { the one body, unless an override can take its place }
  Result:= ACall.IsCertain and (ACallee.Symbol.Kind in ROUTINES) and not ACallee.Symbol.IsVirtual and IsOfChain(ACallee.Symbol, ACallee.Store, APlace.Chain);
  if not Result then
    Exit(EnqueueNamed(ACall.Name, if ACall.IsCertain and ACallee.Symbol.IsVirtual then ACallee.Symbol.Signature else '', ACallee.Arguments, APlace.Chain, ACallee.IsFixed));
  if not SameText(ACallee.Store.GetSymbolById(ACallee.Symbol.ParentId).Name, ROOT_CLASS) then Enqueue(ACallee.Store, ACallee.Symbol, APlace.Chain, ACallee.IsFixed);
end;

{ A constructor, a class method or a plain routine. }
procedure TMakerCheck.FollowStatic(const APlace: TPlace; const ACallee: TCallee);
begin
  if ACallee.Symbol.Kind = skConstructor then
  begin
    var LClass: TSymbol:= ACallee.Store.GetSymbolById(ACallee.Symbol.ParentId);
    { `TBar.Create` bound to the constructor of its ancestor: the class that is made is TBar }
    var LMade: string:= Copy(ACallee.Receiver, LastDelimiter('.', ACallee.Receiver) + 1, MaxInt);
    if (LMade <> '') and not SameText(LMade, LClass.Name) then
      for var LFound: TSymbol in APlace.Store.FindSymbolsByNameAnyCase(LMade) do
        if LFound.Kind = skClass then EnqueueMaker(APlace.Store, Default(TSymbol), LFound, ACallee.IsFixed);
    EnqueueMaker(ACallee.Store, ACallee.Symbol, LClass, ACallee.IsFixed);
  end
  { of the library only what the object's own code calls: its error paths lead through half of the RTL, and the stored fact of the
    called routine holds the global writes below it }
  else if (ACallee.Symbol.Kind in ROUTINES) and ((APlace.Chain >= 0) or (ACallee.Store = FStore)) then
    Enqueue(ACallee.Store, ACallee.Symbol, -1, ACallee.IsFixed);
end;

{ Leaves a call on somebody else's object that object as it was? }
class function TMakerCheck.IsHarmless(const ACall: TCallRow; const ACalls: TArray<TCallRow>; const ACallee: TCallee): Boolean;
begin
  Result:= (ACallee.Symbol.Id > 0) and (ACallee.Store.GetSymbolFacts(ACallee.Symbol.Id).EffectFree = PROVEN_FREE) or IsReadOnlyFactCall(ACall.Name, ACall.Receiver);
  var LPartner: string:= LockPartner(ACall.Name);
  if not Result and (LPartner <> '') then
    for var LOther: TCallRow in ACalls do
      if SameText(LOther.Name, LPartner) and SameText(LOther.Receiver, ACall.Receiver) then Exit(True);
end;

{ One call: work to follow, or a change of something the object does not hold. }
function TMakerCheck.JudgeCall(const APlace: TPlace; const ABody: string; const ALines: TArray<string>; const ACall: TCallRow; const ACalls: TArray<TCallRow>): string;
begin
  Result:= '';
  var LCallee: TCallee:= CalleeOf(APlace, ABody, ALines, ACall);
  { an object made to be raised is not made when all goes well }
  if LCallee.IsRaised or FollowsOwn(APlace, ACall, LCallee) then Exit;
  var LRoot: string:= TRegEx.Match(LCallee.Receiver, '^[a-z_]\w*', [roIgnoreCase]).Value;
  var LKind: TRoot:= if (LCallee.Receiver <> '') and (LRoot = '') then rtUnknown else RootKind(APlace, ABody, LRoot);
  var LIsStatic: Boolean:= (LCallee.Receiver = '') or (LKind = rtType);
  if LIsStatic and (LCallee.Receiver <> LRoot) then
  begin
    { `Unit.TFoo.Create` against `TManager.Instance.Add`: the last name before the call is a type, or the callee stands in a unit }
    var LLeaf: string:= Copy(LCallee.Receiver, LastDelimiter('.', LCallee.Receiver) + 1, MaxInt);
    LIsStatic:= (LCallee.Symbol.Id > 0) and ((LCallee.Symbol.Kind in [skFunction, skProcedure]) or
      SameText(LCallee.Store.GetSymbolById(LCallee.Symbol.ParentId).Name, LLeaf));
    if not LIsStatic then LKind:= rtOutside;
  end;
  if LIsStatic then FollowStatic(APlace, LCallee)
  { what a function gives out may be anybody's }
  else if (LKind in [rtOutside, rtRoutine]) and not IsHarmless(ACall, ACalls, LCallee) then Result:= Format('calls %s.%s', [LCallee.Receiver, ACall.Name]);
end;
function TMakerCheck.Judge(const APlace: TPlace): string;  // dl:ok too-many-exit-points@cf7f -- one guard per kind of change; the first one found is the answer
var
  LLines: TArray<string>;
begin
  Result:= '';
  var LHead: string:= APlace.Symbol.QualifiedName + ' ';
  if ContainsText(APlace.Symbol.Directives, 'abstract') then Exit;
  { an imported routine or an intrinsic: it does not get the object, and the stored fact says what is known of it }
  if (APlace.Chain < 0) and (APlace.Symbol.ImplStartLine < 1) then Exit;
  if not BodyOf(APlace, LLines) then
  begin
    FUnread:= 'the source of ' + APlace.Symbol.QualifiedName + ' could not be read';
    Exit;
  end;
  { a class constructor runs once, before the unit; it makes no object }
  if TRegEx.IsMatch(LLines[0], '^\s*class\s+(constructor|destructor)\b', [roIgnoreCase]) then Exit;
  { a class inside of the class: the index hangs its methods under the outer one as well }
  if (APlace.Chain >= 0) and TRegEx.IsMatch(WithoutTypeArgs(LLines[0]), '\b' + APlace.Store.GetSymbolById(APlace.Symbol.ParentId).Name + '\.(\w+\.)+' + APlace.Symbol.Name + '\b', [roIgnoreCase]) then Exit;
  var LFacts: TSymbolFacts:= APlace.Store.GetSymbolFacts(APlace.Symbol.Id);
  if (efGlobal in TEffectSummary.Decode(LFacts.EffectSummary).Flags) and not IsGapWitness(LFacts.EffectWitness) and
    not StartsStr('reads SQL ', LFacts.EffectWitness) and not StartsStr('touches ', LFacts.EffectWitness) then
    Exit(LHead + 'writes global state (' + LFacts.EffectWitness + ')');
  var LBody: string:= string.Join(#10, LLines);
  if APlace.Chain >= 0 then
  begin
    Result:= HandsOutSelf(APlace, LBody);
    if Result <> '' then Exit(LHead + Result);
    { `inherited;` has no row of its own in the index }
    if TRegEx.IsMatch(LBody, '\binherited\s*(;|\bend\b|\belse\b)', [roIgnoreCase]) then EnqueueNamed(APlace.Symbol.Name, APlace.Symbol.Signature, 0, APlace.Chain, APlace.IsFixed);
  end;
  Result:= AssignsOutside(APlace, LBody);
  if Result <> '' then Exit(LHead + Result);
  var LCalls: TArray<TCallRow>:= CallsOf(APlace);
  for var LCall: TCallRow in LCalls do
  begin
    Result:= JudgeCall(APlace, LBody, LLines, LCall, LCalls);
    if Result <> '' then Exit(LHead + Result);
  end;
end;

function TMakerCheck.WritesObject(const AStore: ISymbolStore; const AMethods: TArray<TSymbol>): string;
var
  LLines: TArray<string>;
begin
  Result:= '';
  FUnread:= '';
  FChains.Clear;
  FNext.Clear;
  FSeen.Clear;
  for var LMethod: TSymbol in AMethods do Enqueue(AStore, LMethod, NewChain(AStore, AStore.GetSymbolById(LMethod.ParentId)), {AIsFixed=}False);
  while FNext.Count > 0 do
  begin
    var LPlace: TPlace:= FNext.Dequeue;
    if LPlace.Chain <> 0 then Continue; { an object made on the way }
    var LFacts: TSymbolFacts:= LPlace.Store.GetSymbolFacts(LPlace.Symbol.Id);
    if (TEffectSummary.Decode(LFacts.EffectSummary).Flags * [efSelfFields, efGlobal] <> []) and not IsGapWitness(LFacts.EffectWitness) then
      Exit(LPlace.Symbol.QualifiedName + ' ' + LFacts.EffectWitness);
    if not BodyOf(LPlace, LLines) then Continue;
    var LCalls: TArray<TCallRow>:= CallsOf(LPlace);
    for var LCall: TCallRow in LCalls do JudgeCall(LPlace, string.Join(#10, LLines), LLines, LCall, LCalls);
  end;
end;

function TMakerCheck.Outside(const AStore: ISymbolStore; const AClass: TSymbol; const AMakerStore: ISymbolStore; const AMakers: TArray<TSymbol>;
  AIsFixed: Boolean; out AUnread: string): string;
begin
  Result:= '';
  FUnread:= '';
  FChains.Clear;
  FNext.Clear;
  FSeen.Clear;
  EnqueueMaker(AStore, Default(TSymbol), AClass, AIsFixed);
  var LChain: Integer:= NewChain(AStore, AClass);
  for var LMaker: TSymbol in AMakers do
    if not SameText(AMakerStore.GetSymbolById(LMaker.ParentId).Name, ROOT_CLASS) then Enqueue(AMakerStore, LMaker, LChain, AIsFixed);
  if AMakers = nil then EnqueueNamed('Create', '', -1, LChain, AIsFixed);
  while (Result = '') and (FNext.Count > 0) do Result:= Judge(FNext.Dequeue);
  AUnread:= FUnread;
end;

class function TMakerCheck.ArgumentCount(const AText: string): Integer;
begin
  Result:= 0;
  var LText: string:= TrimLeft(WithoutTypeArgs(AText));
  if not StartsStr('(', LText) then Exit;
  var LDepth: Integer:= 0;
  for var LAt: Integer:= 1 to Length(LText) do
    case LText[LAt] of
      '(', '[': Inc(LDepth);
      ',': if LDepth = 1 then Inc(Result);
      ')', ']':
        begin
          Dec(LDepth);
          { blanked strings leave nothing between the brackets: ` ('x')` counts as one, ` ()` as none }
          if LDepth = 0 then Exit(if (Result = 0) and (LAt = 2) then 0 else Result + 1);
        end;
    end;
  Result:= -1;
end;

class function TMakerCheck.TakesArguments(const ASignature: string; ACount: Integer): Boolean;
begin
  if ACount < 0 then Exit(True);
  if ACount > ParameterCount(ASignature) then Exit(False);
  if ACount = ParameterCount(ASignature) then Exit(True);
  var LParam: TSignatureParam;
  { a parameter with a default may be left out }
  Result:= SignatureParam(ASignature, ACount, LParam) and ContainsStr(LParam.TypeName, '=');
end;

class function TMakerCheck.ArgumentsAreFixed(const AText: string; const AOwn: TArray<string>): Boolean;
begin
  var LText: string:= TrimLeft(AText);
  if not StartsStr('(', LText) then Exit(True);
  var LDepth: Integer:= 0;
  for var LAt: Integer:= 1 to Length(LText) do
  begin
    if LText[LAt] = '(' then Inc(LDepth)
    else if LText[LAt] = ')' then Dec(LDepth);
    if LDepth > 0 then Continue;
    for var LName: TMatch in TRegEx.Matches(Copy(LText, 1, LAt), RX_IDENT, [roIgnoreCase]) do
      if not MatchText(LName.Value, ['nil', 'true', 'false']) and not MatchText(LName.Value, AOwn) then Exit(False);
    Exit(True);
  end;
  Result:= False;
end;

end.
