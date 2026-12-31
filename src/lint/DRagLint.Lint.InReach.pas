unit DRagLint.Lint.InReach;

{ 2.8 -- which of the symbols of a name can this file mean?

  A rule about TCriticalSection, TTask or Sleep stands down when the project declares one of its own. Asking "is there one
  in the project?" silenced the rule everywhere because of one class in a unit that the linted file never names.

  2.9: every lookup of a bare name in a rule unit goes through this unit, or stands with its reason in
  tests\dltester\areas\v290byname29\by-name-lookups.txt. }

interface

uses
  DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  ;

const
  /// <summary>Instead of a file: the name stands in a unit of the platform library, which cannot mean a symbol of the
  /// project.</summary>
  IN_LIBRARY = -1;

/// <summary>Whether a uses clause names a unit, with or without its scope in front.</summary>
/// <param name="AUses">The unit names of the uses clauses of a file, as written.</param>
/// <param name="AUnit">The full name of the unit.</param>
/// <returns>True also for System and SysInit, which every file uses.</returns>
function IsUsedUnit(const AUses: TArray<string>; const AUnit: string): Boolean;

/// <summary>The symbols that a plain name in a file can mean: those of the file itself, and those in the interface of a unit
/// it uses.</summary>
/// <param name="AStore">The index that holds the file and the symbols; nil gives an empty result.</param>
/// <param name="AFileId">The file that contains the name; 0 when it is not indexed, then nothing is taken away; IN_LIBRARY takes
/// all away.</param>
/// <param name="ASymbols">Symbols of one name, of any kind.</param>
/// <returns>The part of ASymbols in reach, in the same order.</returns>
/// <remarks>The members of a class always stay: a call can reach a method of a class whose unit the file does not use. An
/// include file or a form file has no uses clause of its own, so nothing is taken away there either. Reads the index only when a
/// symbol of another file is among ASymbols.</remarks>
function InReach(const AStore: ISymbolStore; AFileId: Int64; const ASymbols: TArray<TSymbol>): TArray<TSymbol>;

/// <summary>True for a type, routine or constant in the implementation section of another unit: no uses clause shows it.</summary>
/// <param name="ASymbol">A symbol of the index that also holds the file.</param>
/// <param name="AFileId">The file that writes the name; IN_LIBRARY when ASymbol comes from the index of the platform library.</param>
/// <returns>False for every symbol of the file itself, and where the index holds no section.</returns>
/// <remarks>For lookups that compare the unit of a symbol with a uses clause themselves; InReach asks this already.</remarks>
function IsHiddenFrom(const ASymbol: TSymbol; AFileId: Int64): Boolean;

/// <summary>InReach over the symbols of a name (FindSymbolsByExactName).</summary>
/// <param name="AStore">The index of the project; nil gives an empty result.</param>
/// <param name="AFileId">The file that contains the name; 0 takes nothing away.</param>
/// <param name="AName">The name without a unit and without type arguments.</param>
/// <returns>The symbols of that name the file can mean.</returns>
function NamedInReach(const AStore: ISymbolStore; AFileId: Int64; const AName: string): TArray<TSymbol>;

/// <summary>InReach over what a call of a name can mean.</summary>
/// <param name="AStore">The index of the project; must not be nil.</param>
/// <param name="AFileId">The file that contains the call; 0 takes nothing away.</param>
/// <param name="AName">The name of the callee without a receiver.</param>
/// <param name="ASight">'' when no declaration of the name is out of sight; else a text that is the same for two files only when
/// both mean the same declarations. An answer kept for more than one file needs it in its key.</param>
/// <returns>The symbols of that name the file can mean, of every kind but constructors and destructors.</returns>
function CalleesInReach(const AStore: ISymbolStore; AFileId: Int64; const AName: string; out ASight: string): TArray<TSymbol>;

/// <summary>InReach for a name written without a receiver: a member counts only when its class stands in the file or in a used
/// unit, or is an ancestor of a class of the file.</summary>
/// <param name="AStore">The index that holds the file and the symbols; nil gives an empty result.</param>
/// <param name="AFileId">The file that contains the name; 0 takes nothing away.</param>
/// <param name="ASymbols">Symbols of one name, of any kind.</param>
/// <returns>The part of ASymbols in reach, in the same order.</returns>
/// <remarks>The members of the classes of used units stay for the sake of the with statement.</remarks>
function BareInReach(const AStore: ISymbolStore; AFileId: Int64; const ASymbols: TArray<TSymbol>): TArray<TSymbol>;

/// <summary>The symbols a type name can mean when the file that wrote it is not certain (the type of an expression): those of
/// exactly that qualified name, else those in reach of the file, else all.</summary>
/// <param name="AStore">The index of the project; must not be nil.</param>
/// <param name="AFileId">The file with the expression.</param>
/// <param name="ATypeName">The type name; a unit in front is allowed, type arguments are not.</param>
/// <returns>Symbols of the last part of the name, of any kind.</returns>
function TypesMeant(const AStore: ISymbolStore; AFileId: Int64; const ATypeName: string): TArray<TSymbol>;

/// <summary>ISymbolStore.ResolveTypeCategory for a type name the file writes: a type of the project that the file cannot see
/// says nothing about it.</summary>
/// <param name="AStore">The index of the project; must not be nil.</param>
/// <param name="ATypeName">The type as written; a unit in front and type arguments are allowed.</param>
/// <param name="AFileId">The file that writes the name; 0 takes nothing away.</param>
/// <returns>The category; tcUnknown when no type in reach has the name, or when two in reach differ.</returns>
function CategoryInReach(const AStore: ISymbolStore; const ATypeName: string; AFileId: Int64): TTypeCategory;

/// <summary>ISymbolStore.ResolveTypeNameToClass for a type name the file writes: Id 0 when the project has types of that name
/// and the file can see none of them.</summary>
/// <param name="AStore">The index of the project; must not be nil.</param>
/// <param name="ATypeName">The type as written.</param>
/// <param name="AFileId">The file that writes the name; 0 takes nothing away.</param>
/// <returns>The class, interface or record behind the name and its aliases; Id 0 when unknown, and when the index names a type
/// the file cannot see while the file sees several others.</returns>
function ClassInReach(const AStore: ISymbolStore; const ATypeName: string; AFileId: Int64): TSymbol;

/// <summary>Starts a run in which the uses clauses, the ancestors and the types of a name are read from the index once.</summary>
/// <remarks>Pair with InReachEndRun in a finally. Only while the index does not change (one lint-all run), and only for the
/// thread that calls it: any other thread reads the index each time. A second call starts again with nothing kept.</remarks>
procedure InReachBeginRun;

/// <summary>Ends the run InReachBeginRun opened and drops what it kept; does nothing without one.</summary>
procedure InReachEndRun;

/// <summary>How often this thread has read the uses clauses of a file from an index.</summary>
/// <returns>The count since the thread began.</returns>
function InReachUsesReads: Integer;

implementation

uses
  System.Classes
  , System.Generics.Collections
  , System.StrUtils
  , System.SysUtils
  ;

const
  TYPE_KINDS = [skClass, skInterface, skRecord, skTypeAlias, skEnum];
  MEMBER_KINDS = [skMethod, skConstructor, skDestructor, skField, skProperty, skComponent];

type
  { An answer of CalleesInReach. }
  TCalleesSeen = record
    Symbols: TArray<TSymbol>;
    Sight  : string;
  end;

  { What a run has read from one index. }
  TStoreMemo = class
  public
    UsesLists: TDictionary<Int64, TArray<string>>;
    Ancestors: TDictionary<Int64, TArray<Int64>>;
    Paths    : TDictionary<Int64, string>;
    Types    : TDictionary<string, TArray<TSymbol>>;
    UsedFiles: TDictionary<Int64, Boolean>;  { 2.10: is that file a unit UsedBy uses? }
    UsedBy   : Int64;                        { the file UsedFiles is about: rules ask for one file after the other }
    Callees  : TDictionary<string, TArray<TSymbol>>;  { by the name as written: another spelling may answer other rows }
    CalleesSeen: TDictionary<string, TCalleesSeen>; { 2.16: the answers for the file CalleesBy; the flow checker asks for a name at each call }
    CalleesBy  : Int64;
    constructor Create;
    destructor Destroy; override;
  end;

  { The open run. The keys keep the stores alive, so a store freed and another made at the same address are never taken
    for one. }
  TReachRun = record
    Thread: TThreadID;  { 0 = no run open }
    Stores: TObjectDictionary<ISymbolStore, TStoreMemo>;
  end;

{ A run belongs to its thread: the language server may check two files at a time. }
threadvar
  GRun: TReachRun;
  GUsesReads: Integer;

constructor TStoreMemo.Create;
begin
  inherited Create;
  UsesLists:= TDictionary<Int64, TArray<string>>.Create;
  Ancestors:= TDictionary<Int64, TArray<Int64>>.Create;
  Paths    := TDictionary<Int64, string>.Create;
  Types    := TDictionary<string, TArray<TSymbol>>.Create;
  Callees  := TDictionary<string, TArray<TSymbol>>.Create;
  UsedFiles:= TDictionary<Int64, Boolean>.Create;
  CalleesSeen:= TDictionary<string, TCalleesSeen>.Create;
end;

destructor TStoreMemo.Destroy;
begin
  CalleesSeen.Free;
  UsedFiles.Free;
  Callees.Free;
  Types.Free;
  Paths.Free;
  Ancestors.Free;
  UsesLists.Free;
  inherited Destroy;
end;

procedure InReachBeginRun;
begin
  InReachEndRun;
  GRun.Stores:= TObjectDictionary<ISymbolStore, TStoreMemo>.Create([doOwnsValues]);
  GRun.Thread:= TThread.CurrentThread.ThreadID;
end;

procedure InReachEndRun;
begin
  GRun.Thread:= 0;
  FreeAndNil(GRun.Stores);
end;

function InReachUsesReads: Integer;
begin
  Result:= GUsesReads;
end;

{ What the open run has read from the store; nil without a run on this thread. }
function MemoOf(const AStore: ISymbolStore): TStoreMemo;
begin
  if (GRun.Thread = 0) or (GRun.Thread <> TThread.CurrentThread.ThreadID) then Exit(nil);
  if GRun.Stores.TryGetValue(AStore, Result) then Exit;
  Result:= TStoreMemo.Create;
  GRun.Stores.Add(AStore, Result);
end;

{ The ids of the ancestors of every class the file declares. }
function AncestorsInFile(const AStore: ISymbolStore; AFileId: Int64): TArray<Int64>;
begin
  var LMemo: TStoreMemo:= MemoOf(AStore);
  if (LMemo <> nil) and LMemo.Ancestors.TryGetValue(AFileId, Result) then Exit;
  Result:= nil;
  for var LSymbol: TSymbol in AStore.FindSymbolsByFile(AStore.GetFilePath(AFileId)) do
    if LSymbol.Kind = skClass then
      for var LAncestor: TTypeAncestor in AStore.GetTransitiveAncestors(LSymbol.Id) do
        if LAncestor.SymbolId > 0 then Result:= Result + [LAncestor.SymbolId];
  if LMemo <> nil then LMemo.Ancestors.AddOrSetValue(AFileId, Result);
end;

{ The path of a file of the index with backslashes. }
function PathOf(const AStore: ISymbolStore; AFileId: Int64): string;
begin
  var LMemo: TStoreMemo:= MemoOf(AStore);
  if (LMemo <> nil) and LMemo.Paths.TryGetValue(AFileId, Result) then Exit;
  Result:= AStore.GetFilePath(AFileId).Replace('/', '\');
  if LMemo <> nil then LMemo.Paths.AddOrSetValue(AFileId, Result);
end;

{ The unit names of the uses clauses of a file. }
function UsesOf(const AStore: ISymbolStore; AFileId: Int64): TArray<string>;
begin
  var LMemo: TStoreMemo:= MemoOf(AStore);
  if (LMemo <> nil) and LMemo.UsesLists.TryGetValue(AFileId, Result) then Exit;
  Result:= nil;
  Inc(GUsesReads);
  for var LUse: TUnitUse in AStore.GetUnitUsesForFile(AFileId) do Result:= Result + [LUse.UnitName];
  if LMemo <> nil then LMemo.UsesLists.AddOrSetValue(AFileId, Result);
end;

function IsUsedUnit(const AUses: TArray<string>; const AUnit: string): Boolean;
const
  DOT = '.';
  ALWAYS_USED: array[0..1] of string = ('System', 'SysInit');
begin
  Result:= MatchText(AUnit, ALWAYS_USED);
  for var LUse: string in AUses do
    Result:= Result or SameText(AUnit, LUse) or AUnit.EndsWith(DOT + LUse, {IgnoreCase=}True);
end;

{ True when the uses clauses AUses of the file AFileId name the unit in the file AOther. }
function UsesFile(const AStore: ISymbolStore; AFileId, AOther: Int64; const AUses: TArray<string>): Boolean;
begin
  var LMemo: TStoreMemo:= MemoOf(AStore);
  if LMemo <> nil then
  begin
    if LMemo.UsedBy <> AFileId then LMemo.UsedFiles.Clear;
    LMemo.UsedBy:= AFileId;
    if LMemo.UsedFiles.TryGetValue(AOther, Result) then Exit;
  end;
  Result:= IsUsedUnit(AUses, ChangeFileExt(ExtractFileName(PathOf(AStore, AOther)), ''));
  if LMemo <> nil then LMemo.UsedFiles.Add(AOther, Result);
end;

function IsHiddenFrom(const ASymbol: TSymbol; AFileId: Int64): Boolean;
const
  SECTION_IMPLEMENTATION = 'implementation';
begin
  Result:= (ASymbol.FileId <> AFileId) and SameText(ASymbol.Section, SECTION_IMPLEMENTATION);
end;

{ ABare: a member counts only for its class; else every member stays. }
function Seen(const AStore: ISymbolStore; AFileId: Int64; const ASymbols: TArray<TSymbol>; ABare: Boolean): TArray<TSymbol>;
const
  HAS_USES: array[0..2] of string = ('.pas', '.dpr', '.dpk');
begin
  if (AStore = nil) or (ASymbols = nil) or (AFileId = IN_LIBRARY) then Exit(nil);
  if AFileId = 0 then Exit(ASymbols);
  Result:= nil;
  SetLength(Result, Length(ASymbols)); { a common name has thousands }
  var LCount: Integer:= 0;
  var LUses: TArray<string>:= nil;
  var LAncestors: TArray<Int64>:= nil;
  var LRead: Boolean:= False;
  var LClimbed: Boolean:= False;
  for var LSymbol: TSymbol in ASymbols do
  begin
    var LMember: Boolean:= LSymbol.Kind in MEMBER_KINDS;
    var LSeen: Boolean:= (LSymbol.FileId = AFileId) or (LMember and not ABare);
    if not LSeen then
    begin
      if not LRead then LUses:= UsesOf(AStore, AFileId);
      if not LRead and (LUses = nil) and not MatchText(ExtractFileExt(PathOf(AStore, AFileId)), HAS_USES) then Exit(ASymbols);
      LRead:= True;
      LSeen:= not IsHiddenFrom(LSymbol, AFileId) and UsesFile(AStore, AFileId, LSymbol.FileId, LUses);
    end;
    if LMember and not LSeen then
    begin
      if not LClimbed then LAncestors:= AncestorsInFile(AStore, AFileId);
      LClimbed:= True;
      for var LId: Int64 in LAncestors do LSeen:= LSeen or (LId = LSymbol.ParentId);
    end;
    if not LSeen then Continue;
    Result[LCount]:= LSymbol;
    Inc(LCount);
  end;
  SetLength(Result, LCount);
end;

function InReach(const AStore: ISymbolStore; AFileId: Int64; const ASymbols: TArray<TSymbol>): TArray<TSymbol>;
begin
  Result:= Seen(AStore, AFileId, ASymbols, {ABare=}False);
end;

function BareInReach(const AStore: ISymbolStore; AFileId: Int64; const ASymbols: TArray<TSymbol>): TArray<TSymbol>;
begin
  Result:= Seen(AStore, AFileId, ASymbols, {ABare=}True);
end;

function NamedInReach(const AStore: ISymbolStore; AFileId: Int64; const AName: string): TArray<TSymbol>;
begin
  if AStore = nil then Exit(nil);
  Result:= InReach(AStore, AFileId, AStore.FindSymbolsByExactName(AName));
end;

function CalleesInReach(const AStore: ISymbolStore; AFileId: Int64; const AName: string; out ASight: string): TArray<TSymbol>;
const
  CALLEES = [Low(TSymbolKind)..High(TSymbolKind)] - [skConstructor, skDestructor];
begin
  ASight:= '';
  var LMemo: TStoreMemo:= MemoOf(AStore);
  var LAnswer: TCalleesSeen;
  if LMemo <> nil then
  begin
    if LMemo.CalleesBy <> AFileId then LMemo.CalleesSeen.Clear;
    LMemo.CalleesBy:= AFileId;
    if LMemo.CalleesSeen.TryGetValue(AName, LAnswer) then
    begin
      ASight:= LAnswer.Sight;
      Exit(LAnswer.Symbols);
    end;
  end;
  var LNamed: TArray<TSymbol>;
  if (LMemo = nil) or not LMemo.Callees.TryGetValue(AName, LNamed) then
  begin
    LNamed:= AStore.FindSymbolsByNameOfKinds(AName, CALLEES);
    if LMemo <> nil then LMemo.Callees.Add(AName, LNamed);
  end;
  Result:= InReach(AStore, AFileId, LNamed);
  if Length(Result) <> Length(LNamed) then
  begin
    var LIds: TStringBuilder:= TStringBuilder.Create('@');
    try
      for var LSymbol: TSymbol in Result do LIds.Append(LSymbol.Id).Append(',');
      ASight:= LIds.ToString;
    finally
      LIds.Free;
    end;
  end;
  if LMemo = nil then Exit;
  LAnswer.Symbols:= Result;
  LAnswer.Sight  := ASight;
  LMemo.CalleesSeen.Add(AName, LAnswer);
end;

function TypesMeant(const AStore: ISymbolStore; AFileId: Int64; const ATypeName: string): TArray<TSymbol>;
begin
  Result:= nil;
  var LName: string:= ATypeName.Trim;
  var LNamed: TArray<TSymbol>:= AStore.FindSymbolsByExactName(LName.Substring(LName.LastIndexOf('.') + 1));
  if LName.Contains('.') then
    for var LSymbol: TSymbol in LNamed do
      if SameText(LSymbol.QualifiedName, LName) then Result:= Result + [LSymbol];
  if Result = nil then Result:= InReach(AStore, AFileId, LNamed);
  if Result = nil then Result:= LNamed;
end;

{ The types of the project with the name at the end of ATypeName. }
function TypesNamed(const AStore: ISymbolStore; const ATypeName: string): TArray<TSymbol>;
begin
  Result:= nil;
  if ATypeName.Trim = '' then Exit;
  var LLeaf: string:= ATypeName.Split(['<'])[0].Trim;
  LLeaf:= LLeaf.Substring(LLeaf.LastIndexOf('.') + 1);
  if LLeaf = '' then Exit;
  var LMemo: TStoreMemo:= MemoOf(AStore);
  var LKey: string:= LLeaf.ToLower;
  if (LMemo <> nil) and LMemo.Types.TryGetValue(LKey, Result) then Exit;
  Result:= AStore.FindSymbolsByNameOfKinds(LLeaf, TYPE_KINDS);
  if LMemo <> nil then LMemo.Types.AddOrSetValue(LKey, Result);
end;

function CategoryInReach(const AStore: ISymbolStore; const ATypeName: string; AFileId: Int64): TTypeCategory;

  function CategoryOf(const ASymbol: TSymbol): TTypeCategory;
  begin
    case ASymbol.Kind of
      skClass    : Result:= tcClass;
      skInterface: Result:= tcInterface;
      skRecord   : Result:= tcRecord;
      skEnum     : Result:= tcEnum;
    else           Result:= AStore.ResolveTypeCategory(ASymbol.Signature, ASymbol.FileId);
    end;
  end;

begin
  Result:= AStore.ResolveTypeCategory(ATypeName, AFileId);
  if AFileId = 0 then Exit;
  var LNamed: TArray<TSymbol>:= TypesNamed(AStore, ATypeName);
  if LNamed = nil then Exit;  { a type of the language }
  var LSeen: TArray<TSymbol>:= InReach(AStore, AFileId, LNamed);
  if Length(LSeen) = Length(LNamed) then Exit;
  Result:= tcUnknown;
  for var LSymbol: TSymbol in LSeen do
  begin
    var LOne: TTypeCategory:= CategoryOf(LSymbol);
    if LSymbol.FileId = AFileId then Exit(LOne);
    if (Result <> tcUnknown) and (LOne <> Result) then Exit(tcUnknown);
    Result:= LOne;
  end;
end;

function ClassInReach(const AStore: ISymbolStore; const ATypeName: string; AFileId: Int64): TSymbol;
begin
  Result:= AStore.ResolveTypeNameToClass(ATypeName, AFileId);
  if (AFileId = 0) or (Result.FileId = AFileId) then Exit;
  var LNamed: TArray<TSymbol>:= TypesNamed(AStore, ATypeName);
  if LNamed = nil then Exit;
  var LSeen: TArray<TSymbol>:= InReach(AStore, AFileId, LNamed);
  if Length(LSeen) = Length(LNamed) then Exit;
  { 2.11: the index knows no section; the class it names may be the one the file cannot see }
  for var LSymbol: TSymbol in LSeen do
    if (LSymbol.Id = Result.Id) or (LSymbol.Kind = skTypeAlias) then Exit;
  Result:= if (Length(LSeen) = 1) and (LSeen[0].Kind in [skClass, skInterface, skRecord]) then LSeen[0] else Default(TSymbol);
end;

end.
