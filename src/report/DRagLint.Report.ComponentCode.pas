unit DRagLint.Report.ComponentCode;

{ drag-lint 2.11: what the index adds to the components of the form files -- unit and library of a class, the properties the
  code sets and reads, classes created in code, and the units of the uses clauses that give a unit no component and no type.

  A property path in code is followed back to the component: in `Button1.Font.Color := x` the write is one of TFont, and the
  reference to `Font` beside it is one of the class of Button1. }

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Report.Components;

type
  /// <summary>Is a class a component?</summary>
  TComponentState = (csUnknown, csYes, csNo);

  /// <summary>One place in code that sets or reads a property of a component.</summary>
  TComponentCodeUse = record
    /// <summary>The class of the component as the index knows it at the place.</summary>
    ClassName: string;
    /// <summary>The property path below the component.</summary>
    Path: string;
    /// <summary>True for an assignment or a var argument, False for a read.</summary>
    IsSet: Boolean;
    /// <summary>The full path of the file.</summary>
    FilePath: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
  end;

  /// <summary>One constructor call in code.</summary>
  TComponentCreate = record
    /// <summary>The class.</summary>
    ClassName: string;
    /// <summary>True when the only argument reads like an owner: Self, nil, Application, Owner, a form.</summary>
    WithOwner: Boolean;
    /// <summary>The full path of the file.</summary>
    FilePath: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
  end;

  /// <summary>Where a class comes from.</summary>
  TClassOrigin = record
    /// <summary>The class.</summary>
    ClassName: string;
    /// <summary>The declaring unit; '' = not known.</summary>
    UnitName: string;
    /// <summary>The library: `own code`, a known library, else the folder of its source; '' = not known.</summary>
    Library_: string;
    /// <summary>Component or not.</summary>
    State: TComponentState;
  end;

  /// <summary>One uses entry that gives its unit no component and no type.</summary>
  TIdleUse = record
    /// <summary>The full path of the file with the uses clause.</summary>
    FilePath: string;
    /// <summary>1-based line of the entry.</summary>
    Line: Integer;
    /// <summary>Number of other names of the unit the file uses: routines, constants, members.</summary>
    OtherNames: Integer;
  end;

  /// <summary>One unit outside the project that its units use.</summary>
  TUsedUnitRow = record
    /// <summary>The unit name as in the uses clause.</summary>
    UnitName: string;
    /// <summary>Its library, as TClassOrigin.Library_.</summary>
    Library_: string;
    /// <summary>False when no index holds the unit, so that nothing can be said about it.</summary>
    Known: Boolean;
    /// <summary>Number of files that use it.</summary>
    Files: Integer;
    /// <summary>The entries that give no component and no type; empty when not Known.</summary>
    Idle: TArray<TIdleUse>;
  end;

  /// <summary>What the index says about the components of a project.</summary>
  TComponentCode = record
    /// <summary>Number of code files whose references were read.</summary>
    FilesRead: Integer;
    /// <summary>Property uses of component classes.</summary>
    Uses_: TArray<TComponentCodeUse>;
    /// <summary>Constructor calls of classes that are components, or may be.</summary>
    Creates: TArray<TComponentCreate>;
    /// <summary>The origin of every class on a form, asked for or created.</summary>
    Origins: TArray<TClassOrigin>;
    /// <summary>The units outside the project, by name.</summary>
    Units: TArray<TUsedUnitRow>;
    /// <summary>Assignments to a member of something whose class the index does not know.</summary>
    UnknownSets: Integer;
    /// <summary>The origin of one class.</summary>
    /// <param name="pClass">The class, without case.</param>
    /// <returns>An empty origin when the class is not in the list.</returns>
    function OriginOf(const pClass: string): TClassOrigin;
  end;

const
  /// <summary>The library name of a class or unit of the project itself.</summary>
  LIBRARY_OWN = 'own code';

/// <summary>Reads the code side of the components.</summary>
/// <param name="pStores">Open indexes: the project first, then libraries; not owned.</param>
/// <param name="pHasProject">False when pStores holds libraries only: the origins are looked up by name, code is not read.</param>
/// <param name="pOwnFiles">The files of the project; empty = every file of the first index that is no library source.</param>
/// <param name="pForms">The components of the form files.</param>
/// <param name="pClasses">Classes to follow although no form holds them.</param>
/// <returns>The facts. Same indexes, same facts.</returns>
/// <remarks>Reads the indexes only, and one line of source per constructor call of a class whose ancestry is not known.</remarks>
function ReadComponentCode(const pStores: TArray<ISymbolStore>; pHasProject: Boolean; const pOwnFiles: TArray<string>; const pForms: TComponentForms;
  const pClasses: TArray<string>): TComponentCode;

/// <summary>The name of the library a source file belongs to.</summary>
/// <param name="pUnit">The unit name.</param>
/// <param name="pPath">The full path of its source.</param>
/// <returns>A known library, else the nearest folder above the file with a name of its own (not Source, Lib, D5 ...).</returns>
function LibraryOfSource(const pUnit, pPath: string): string;

/// <summary>Is a type declared by a unit itself, not inside another class?</summary>
/// <param name="pStore">The index the symbol is from.</param>
/// <param name="pType">The type.</param>
/// <returns>False for a nested type; a form file cannot name one.</returns>
function IsUnitLevel(const pStore: ISymbolStore; const pType: TSymbol): Boolean;

implementation

uses
  System.SysUtils
, System.StrUtils
, System.Classes
, System.Generics.Collections
, System.Generics.Defaults
, System.RegularExpressions
, FireDAC.Comp.Client
, DRagLint.Core.Encoding
, DRagLint.Report.Deps
, DRagLint.Storage.SQLite
  ;

const
  REF_MEMBER = 'member-access';
  REF_CALL = 'call';
  REF_TYPE = 'type_use';
  CONSTRUCTOR_NAME = 'Create';
  TYPE_KINDS = [skClass, skInterface, skRecord, skEnum, skTypeAlias];
  MAX_CHAIN = 16;      { hops of one property path, ancestors looked up from index to index }
  { a base class that settles the question without a library index }
  COMPONENT_BASES: array[0..8] of string = ('TComponent', 'TControl', 'TWinControl', 'TCustomControl', 'TGraphicControl', 'TForm', 'TCustomForm',
    'TFrame', 'TDataModule');
  { unit scopes a project may leave out }
  UNIT_SCOPES: array[0..5] of string = ('', 'Vcl.', 'System.', 'Winapi.', 'Data.', 'Bde.');
  { folders that say nothing about the library; also D5, Delphi7, 37.0, Win32 }
  PLAIN_FOLDER = '^(sources?|src|lib(rary|s)?|packages?|pas|units?|run-?time|design(-?time)?|vcl|common|components?|win(32|64)|(d|delphi|bds|rad ?studio) ?[\d. ]+|[\d.]+)$';
  SQL_HAS_MODE = 'SELECT COUNT(*) FROM pragma_table_info(''refs'') WHERE name = ''access_mode''';
  SQL_SET_REFS = 'SELECT id FROM refs WHERE kind = ''' + REF_MEMBER + ''' AND access_mode IN (''write'', ''readwrite'', ''var'')';
  OWNER_ARGUMENT = '^\s*\(\s*(Self|nil|Application|\w*Owner|(frm|Form)\w*)\s*\)';

type
  { How one file uses the names of one unit. }
  TUnitNeed = record
    Line: Integer;
    Types: Integer;
    Others: Integer;
  end;

  { One unit that declares a name on its top level. }
  TDeclaring = record
    UnitName: string; { lower case }
    IsType: Boolean;
  end;

  TCodeReader = class
  private
    FStores: TArray<ISymbolStore>;
    FOwn: TDictionary<string, Boolean>;              { own files, lower case; empty = by path }
    FOwnUnits: TDictionary<string, Boolean>;
    FWanted: TDictionary<string, Boolean>;           { classes whose origin is asked for, lower case }
    FFollow: TDictionary<string, Boolean>;           { classes whose property uses are collected: on a form or asked for }
    FSymbols: TDictionary<Int64, TSymbol>;
    FOrigins: TDictionary<string, TClassOrigin>;
    FTargets: TDictionary<string, string>;           { class -> the qualified name its references bind to }
    FUnits: TDictionary<string, TUsedUnitRow>;
    FDeclaring: TDictionary<string, TArray<TDeclaring>>; { name -> the units that declare it }
    FOnForm: TDictionary<string, TArray<string>>;    { form file -> the component classes in it }
    FCreates: TList<TComponentCreate>;
    FUses: TList<TComponentCodeUse>;
    FSetRefs: TDictionary<Int64, Boolean>;           { references that set their member, by id }
    FUnknownSets: Integer;
    FHasProject: Boolean;
    function IsOwn(const pPath: string): Boolean;
    function SymbolOf(pId: Int64): TSymbol;
    function TargetOf(const pRef: TReference): string;
    function ClassSymbol(const pName: string; out pStore: ISymbolStore): TSymbol;
    function StateOf(const pName: string): TComponentState;
    function WantedIn(const pType: string; out pClass, pRest: string): Boolean;
    procedure FindCreates;
    procedure ReadSetRefs;
    procedure ReadUses(const pPath: string; const pRefs: TArray<TReference>);
    procedure ReadTargets(const pRefs: TArray<TReference>);
    procedure ReadUnits(pFileId: Int64; const pPath: string; const pRefs: TArray<TReference>; const pOnForm: TArray<string>);
    function IsUsedUnit(const pUnit: string): Boolean;
    function DeclaringUnits(const pName: string): TArray<TDeclaring>;
    function UnitPath(const pUnit: string): string;
    procedure SetOrigins;
    procedure DropNoComponents;
  public
    constructor Create(const pStores: TArray<ISymbolStore>; pHasProject: Boolean);
    destructor Destroy; override;
    function Read(const pOwnFiles: TArray<string>; const pForms: TComponentForms; const pClasses: TArray<string>): TComponentCode;
  end;

function TComponentCode.OriginOf(const pClass: string): TClassOrigin;
begin
  for var Origin in Origins do
    if SameText(Origin.ClassName, pClass) then
      Exit(Origin);
  Result:= Default(TClassOrigin);
  Result.ClassName:= pClass;
end;

function LastPart(const pName: string): string;
begin
  Result:= pName.Substring(pName.LastIndexOf('.') + 1);
end;

function UnitOf(const pName: string): string;
begin
  Result:= pName.Substring(0, pName.LastIndexOf('.'));
end;

function LibraryOfSource(const pUnit, pPath: string): string;
const
  NAMES: array[dgRTL..dgFireDAC] of string = ('Delphi', 'DevExpress', 'Spring4D', 'FireDAC');
begin
  if pPath = '' then
    Exit('');
  var Group:= ClassifyDepsGroup(pUnit, pPath, True);
  if Group in [dgRTL..dgFireDAC] then
    Exit(NAMES[Group]);
  var Folders:= ExtractFilePath(pPath).Split(['\', '/'], TStringSplitOptions.ExcludeEmpty);
  var Plain:= TRegEx.Create(PLAIN_FOLDER, [roIgnoreCase]);
  for var I:= High(Folders) downto 1 do
    if not Plain.IsMatch(Folders[I]) then
      Exit(Folders[I]);
  Result:= ExcludeTrailingPathDelimiter(ExtractFilePath(pPath));
end;

function IsUnitLevel(const pStore: ISymbolStore; const pType: TSymbol): Boolean;
begin
  Result:= (pType.ParentId = 0) or (pStore.GetSymbolById(pType.ParentId).Kind not in [skClass, skRecord, skInterface]);
end;

constructor TCodeReader.Create(const pStores: TArray<ISymbolStore>; pHasProject: Boolean);
begin
  inherited Create;
  FHasProject:= pHasProject;
  FStores:= pStores;
  FOwn:= TDictionary<string, Boolean>.Create;
  FOwnUnits:= TDictionary<string, Boolean>.Create;
  FWanted:= TDictionary<string, Boolean>.Create;
  FFollow:= TDictionary<string, Boolean>.Create;
  FSymbols:= TDictionary<Int64, TSymbol>.Create;
  FOrigins:= TDictionary<string, TClassOrigin>.Create;
  FTargets:= TDictionary<string, string>.Create;
  FUnits:= TDictionary<string, TUsedUnitRow>.Create;
  FDeclaring:= TDictionary<string, TArray<TDeclaring>>.Create;
  FOnForm:= TDictionary<string, TArray<string>>.Create;
  FCreates:= TList<TComponentCreate>.Create;
  FUses:= TList<TComponentCodeUse>.Create;
  FSetRefs:= TDictionary<Int64, Boolean>.Create;
end;

destructor TCodeReader.Destroy;
begin
  FUses.Free;
  FSetRefs.Free;
  FCreates.Free;
  FOnForm.Free;
  FDeclaring.Free;
  FUnits.Free;
  FTargets.Free;
  FOrigins.Free;
  FSymbols.Free;
  FFollow.Free;
  FWanted.Free;
  FOwnUnits.Free;
  FOwn.Free;
  inherited;
end;

function TCodeReader.IsOwn(const pPath: string): Boolean;
begin
  if not MatchText(ExtractFileExt(pPath), ['.pas', '.dpr', '.dpk', '.inc']) then
    Exit(False);
  Result:= if FOwn.Count > 0 then FOwn.ContainsKey(LowerCase(pPath)) else not IsLibraryPath(pPath);
end;

function TCodeReader.SymbolOf(pId: Int64): TSymbol;
begin
  if FSymbols.TryGetValue(pId, Result) then
    Exit;
  Result:= FStores[0].GetSymbolById(pId);
  FSymbols.Add(pId, Result);
end;

{ The qualified name a reference is bound to; '' = not bound. }
function TCodeReader.TargetOf(const pRef: TReference): string;
begin
  Result:= pRef.ExternalTarget;
  if (Result = '') and (pRef.SymbolId > 0) then
    Result:= SymbolOf(pRef.SymbolId).QualifiedName;
end;

{ `Vcl.Buttons` for a uses entry `Buttons` or `Vcl.Buttons`. }
function TCodeReader.IsUsedUnit(const pUnit: string): Boolean;
begin
  var Key:= LowerCase(pUnit);
  Result:= FUnits.ContainsKey(Key) or FOwnUnits.ContainsKey(Key) or FUnits.ContainsKey(Key.Substring(Key.IndexOf('.') + 1));
end;

{ The declaration with the most heritage: a forward declaration has none. When only the bare name is known and two units have it, the one
  whose unit the project uses. Id = 0 when no index has the class or the choice stays open; FireMonkey classes do not stand on a .dfm. }
function TCodeReader.ClassSymbol(const pName: string; out pStore: ISymbolStore): TSymbol;
begin
  Result:= Default(TSymbol);
  pStore:= nil;
  var Target:= pName;
  if not pName.Contains('.') then
    FTargets.TryGetValue(LowerCase(pName), Target);
  for var Store in FStores do
  begin
    var Open:= False; { two units, and the project uses both or none }
    for var Symbol in (if Target.Contains('.') then Store.FindSymbolsByQualifiedName(Target) else Store.FindSymbolsByNameOfKinds(pName, [skClass])) do
    begin
      if (Symbol.Kind <> skClass) or (not Target.Contains('.') and (StartsText('FMX.', Symbol.QualifiedName) or not IsUnitLevel(Store, Symbol))) then
        Continue;
      if (Result.Id <> 0) and not SameText(Result.QualifiedName, Symbol.QualifiedName) then
      begin
        var Before:= IsUsedUnit(UnitOf(Result.QualifiedName));
        var Now_:= IsUsedUnit(UnitOf(Symbol.QualifiedName));
        if Now_ and not Before then
          Result:= Default(TSymbol)
        else
        begin
          Open:= Open or (Before = Now_);
          Continue;
        end;
        Open:= False;
      end;
      if (Result.Id = 0) or (Length(Symbol.Heritage) > Length(Result.Heritage)) then
      begin
        Result:= Symbol;
        pStore:= Store;
      end;
    end;
    if Open then
      Exit(Default(TSymbol));
    if Result.Id <> 0 then
      Exit;
  end;
end;

function TCodeReader.StateOf(const pName: string): TComponentState;
begin
  var Name:= pName;
  for var Hop:= 1 to MAX_CHAIN do
  begin
    if MatchText(LastPart(Name), COMPONENT_BASES) then
      Exit(csYes);
    var Store: ISymbolStore;
    var Symbol:= ClassSymbol(Name, Store);
    if Symbol.Id = 0 then
      Exit(csUnknown);
    var Next:= '';
    for var Ancestor in Store.GetTransitiveAncestors(Symbol.Id) do
    begin
      if MatchText(LastPart(Ancestor.Name), COMPONENT_BASES) then
        Exit(csYes);
      if not Ancestor.Resolved and not SameText(Ancestor.Kind, 'interface') and (Next = '') and not SameText(LastPart(Ancestor.Name), 'TObject') then
        Next:= if Ancestor.ResolvedName <> '' then Ancestor.ResolvedName else Ancestor.Name;
    end;
    if (Next = '') or SameText(Next, Name) then
      Exit(csNo);
    Name:= Next; { the ancestor another index declares }
  end;
  Result:= csUnknown;
end;

{ `TSpeedButton`, `Buttons.TSpeedButton` and `TSpeedButton.Font` all name TSpeedButton; the rest is the path below it. }
function TCodeReader.WantedIn(const pType: string; out pClass, pRest: string): Boolean;
begin
  var Parts:= pType.Split(['.']);
  for var I:= 0 to High(Parts) do
    if FFollow.ContainsKey(LowerCase(Parts[I])) then
    begin
      pClass:= Parts[I];
      pRest:= string.Join('.', Copy(Parts, I + 1, MaxInt));
      Exit(True);
    end;
  Result:= False;
end;

{ The text behind the constructor name of a call. }
function ArgumentsAt(const pPath: string; pLine, pCol: Integer): string;
begin
  Result:= '';
  if not FileExists(pPath) then
    Exit;
  var Lines:= TStringList.Create;
  try
    TSourceFile.LoadLines(Lines, pPath);
    if (pLine > 0) and (pLine <= Lines.Count) then
      Result:= Copy(Lines[pLine - 1], pCol + Length(CONSTRUCTOR_NAME), MaxInt);
  finally
    Lines.Free;
  end;
end;

procedure TCodeReader.FindCreates;
begin
  var ClassName_:= TRegEx.Create('^(\w+\.)*T[A-Z]\w+$');
  var Owner:= TRegEx.Create(OWNER_ARGUMENT, [roIgnoreCase]);
  for var Ref in FStores[0].FindCallersByName(CONSTRUCTOR_NAME) do
  begin
    var Path:= FStores[0].GetFilePath(Ref.FileId);
    if (Ref.Kind <> REF_CALL) or not SameText(Ref.NameText, CONSTRUCTOR_NAME) or not IsOwn(Path) or not ClassName_.IsMatch(Ref.ReceiverText) then
      Continue;
    var Item:= Default(TComponentCreate);
    Item.ClassName:= LastPart(Ref.ReceiverText);
    Item.FilePath:= Path;
    Item.Line:= Ref.StartLine;
    Item.WithOwner:= Owner.IsMatch(ArgumentsAt(Path, Ref.StartLine, Ref.StartCol));
    FCreates.Add(Item);
    FWanted.AddOrSetValue(LowerCase(Item.ClassName), True);
  end;
end;

procedure TCodeReader.ReadTargets(const pRefs: TArray<TReference>);
begin
  for var Ref in pRefs do
  begin
    var Key:= LowerCase(Ref.NameText);
    if (Ref.Kind = REF_MEMBER) or (Ref.Kind = REF_CALL) or not FWanted.ContainsKey(Key) or FTargets.ContainsKey(Key) then
      Continue;
    var Target:= TargetOf(Ref);
    if EndsText('.' + Ref.NameText, Target) and ((Ref.ExternalTarget <> '') or (SymbolOf(Ref.SymbolId).Kind = skClass)) then
      FTargets.Add(Key, Target);
  end;
end;

{ GetReferencesFromFile leaves the access mode out, and the index writer reads through it too; so it is asked for here }
procedure TCodeReader.ReadSetRefs;
begin
  var Query:= TFDQuery.Create(nil);
  try
    Query.Connection:= (FStores[0] as TSQLiteSymbolStore).GetConnection;
    Query.Open(SQL_HAS_MODE);
    if Query.Fields[0].AsInteger = 0 then
      Exit;
    Query.Close;
    Query.FetchOptions.Unidirectional:= True;
    Query.Open(SQL_SET_REFS);
    while not Query.Eof do
    begin
      FSetRefs.AddOrSetValue(Query.Fields[0].AsLargeInt, True);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

procedure TCodeReader.ReadUses(const pPath: string; const pRefs: TArray<TReference>);

  { `Items[3]` gives Items }
  function WithoutIndex(const pPart: string): string;
  begin
    var Mark:= pPart.IndexOf('[');
    Result:= if Mark >= 0 then pPart.Substring(0, Mark) else pPart;
  end;

  function KeyOf(pLine: Integer; const pReceiver, pName: string): string;
  begin
    Result:= LowerCase(Format('%d|%s|%s', [pLine, pReceiver, pName]));
  end;

begin
  var Types:= TDictionary<string, string>.Create; { line, receiver and member -> the class of the receiver }
  var Calls:= TDictionary<Int64, Boolean>.Create;
  try
    for var Ref in pRefs do
      if Ref.Kind = REF_MEMBER then
        Types.AddOrSetValue(KeyOf(Ref.StartLine, Ref.ReceiverText, Ref.NameText), Ref.ReceiverTypeText)
      else if Ref.Kind = REF_CALL then
        Calls.AddOrSetValue(Int64(Ref.StartLine) shl 32 or Ref.StartCol, True);
    for var Ref in pRefs do
    begin
      if (Ref.Kind <> REF_MEMBER) or Calls.ContainsKey(Int64(Ref.StartLine) shl 32 or Ref.StartCol) then
        Continue;
      var Use:= Default(TComponentCodeUse);
      Use.IsSet:= FSetRefs.ContainsKey(Ref.Id);
      var Path:= Ref.NameText;
      var Receiver:= Ref.ReceiverText;
      var TypeName:= Ref.ReceiverTypeText;
      for var Hop:= 1 to MAX_CHAIN do
      begin
        var Rest: string;
        if WantedIn(TypeName, Use.ClassName, Rest) then
        begin
          Use.Path:= if Rest = '' then Path else Rest + '.' + Path;
          Break;
        end;
        var Dot:= Receiver.LastIndexOf('.');
        if Dot <= 0 then
          Break;
        var Part:= WithoutIndex(Receiver.Substring(Dot + 1));
        Path:= Part + '.' + Path;
        Receiver:= Receiver.Substring(0, Dot);
        if not Types.TryGetValue(KeyOf(Ref.StartLine, Receiver, Part), TypeName) then
          Break;
      end;
      if Use.Path = '' then
      begin
        if Use.IsSet and (Ref.ReceiverTypeText = '') then
          Inc(FUnknownSets);
        Continue;
      end;
      Use.FilePath:= pPath;
      Use.Line:= Ref.StartLine;
      FUses.Add(Use);
    end;
  finally
    Calls.Free;
    Types.Free;
  end;
end;

{ The units that declare a type, routine, constant or variable of this name; for a name the index did not bind. }
function TCodeReader.DeclaringUnits(const pName: string): TArray<TDeclaring>;
begin
  var Key:= LowerCase(pName);
  if FDeclaring.TryGetValue(Key, Result) then
    Exit;
  Result:= nil;
  for var Store in FStores do
    for var Symbol in Store.FindSymbolsByNameOfKinds(pName, TYPE_KINDS + [skFunction, skProcedure, skConstDecl, skVarDecl]) do
    begin
      var Unit_:= UnitOf(Symbol.QualifiedName);
      if Unit_ = '' then
        Continue;
      var Item: TDeclaring;
      Item.UnitName:= LowerCase(Unit_);
      Item.IsType:= Symbol.Kind in TYPE_KINDS;
      Result:= Result + [Item];
    end;
  FDeclaring.Add(Key, Result);
end;

procedure TCodeReader.ReadUnits(pFileId: Int64; const pPath: string; const pRefs: TArray<TReference>; const pOnForm: TArray<string>);
var
  Needs: TDictionary<string, TUnitNeed>;

  { False when this unit does not use pUnit. }
  function Credit(const pUnit: string; pIsType: Boolean): Boolean;
  begin
    var Key:= pUnit;
    if not Needs.ContainsKey(Key) then
      Key:= pUnit.Substring(pUnit.IndexOf('.') + 1); { used without its unit scope }
    var Need: TUnitNeed;
    Result:= Needs.TryGetValue(Key, Need);
    if not Result then
      Exit;
    if pIsType then
      Inc(Need.Types)
    else
      Inc(Need.Others);
    Needs.AddOrSetValue(Key, Need);
  end;

begin
  Needs:= TDictionary<string, TUnitNeed>.Create;
  var Names:= TDictionary<string, string>.Create; { key -> as written }
  var Receivers:= TDictionary<string, Boolean>.Create;
  try
    for var Entry in FStores[0].GetUnitUsesForFile(pFileId) do
    begin
      var Key:= LowerCase(Entry.UnitName);
      if FOwnUnits.ContainsKey(Key) then
        Continue;
      var Need:= Default(TUnitNeed);
      Need.Line:= Entry.HostLine;
      Needs.AddOrSetValue(Key, Need);
      Names.AddOrSetValue(Key, Entry.UnitName);
    end;
    if Needs.Count = 0 then
      Exit;
    for var Ref in pRefs do
      if Ref.Kind = REF_MEMBER then
        Receivers.AddOrSetValue(LowerCase(Ref.ReceiverText), True);
    for var Ref in pRefs do
    begin
      var Target:= TargetOf(Ref);
      var IsType:= (Ref.Kind = REF_TYPE) or SameText(Ref.ExternalKind, 'type') or (Receivers.ContainsKey(LowerCase(Ref.NameText)) and StartsText('T', Ref.NameText));
      if (Target = '') and (Ref.Kind <> REF_MEMBER) and (Ref.ReceiverText = '') then
        for var Item in DeclaringUnits(Ref.NameText) do
          Credit(Item.UnitName, Item.IsType);
      var Parts:= LowerCase(Target).Split(['.']);
      var Head:= '';
      for var I:= 0 to High(Parts) - 1 do
      begin
        Head:= if Head = '' then Parts[I] else Head + '.' + Parts[I];
        if Credit(Head, IsType and (I = High(Parts) - 1)) then
          Break;
      end;
    end;
    { a component without a name has no field in the unit }
    for var Name in pOnForm do
      for var Item in DeclaringUnits(Name) do
        Credit(Item.UnitName, Item.IsType);
    for var Pair in Needs do
    begin
      var Row: TUsedUnitRow;
      if not FUnits.TryGetValue(Pair.Key, Row) then
      begin
        Row:= Default(TUsedUnitRow);
        Row.UnitName:= Names[Pair.Key];
      end;
      Inc(Row.Files);
      Row.Known:= Row.Known or (Pair.Value.Types + Pair.Value.Others > 0);
      if Pair.Value.Types = 0 then
      begin
        var Idle: TIdleUse;
        Idle.FilePath:= pPath;
        Idle.Line:= Pair.Value.Line;
        Idle.OtherNames:= Pair.Value.Others;
        Row.Idle:= Row.Idle + [Idle];
      end;
      FUnits.AddOrSetValue(Pair.Key, Row);
    end;
  finally
    Receivers.Free;
    Names.Free;
    Needs.Free;
  end;
end;

function TCodeReader.UnitPath(const pUnit: string): string;
begin
  for var Scope in UNIT_SCOPES do
    for var Store in FStores do
      for var Symbol in Store.FindSymbolsByNameOfKinds(Scope + pUnit, [skUnit]) do
        Exit(Store.GetFilePath(Symbol.FileId));
  Result:= '';
end;

procedure TCodeReader.SetOrigins;
begin
  for var Key in FWanted.Keys do
  begin
    var Origin:= Default(TClassOrigin);
    Origin.ClassName:= Key;
    var Store: ISymbolStore;
    var Symbol:= ClassSymbol(Key, Store);
    var Target:= '';
    FTargets.TryGetValue(Key, Target);
    if Symbol.Id <> 0 then
      Target:= Symbol.QualifiedName;
    var Dot:= Target.LastIndexOf('.');
    if Dot > 0 then
      Origin.UnitName:= Target.Substring(0, Dot);
    if Symbol.Id <> 0 then
    begin
      var Path:= Store.GetFilePath(Symbol.FileId);
      Origin.Library_:= if FHasProject and (Store = FStores[0]) and IsOwn(Path) then LIBRARY_OWN else LibraryOfSource(Origin.UnitName, Path);
    end;
    Origin.State:= StateOf(Key);
    FOrigins.Add(Key, Origin);
  end;
end;

{ Keeps the constructor calls of components, and those that may be one: ancestry not known and an owner as the argument. }
procedure TCodeReader.DropNoComponents;
begin
  for var I:= FCreates.Count - 1 downto 0 do
  begin
    var Origin:= Default(TClassOrigin);
    FOrigins.TryGetValue(LowerCase(FCreates[I].ClassName), Origin);
    if (Origin.State = csNo) or ((Origin.State = csUnknown) and not FCreates[I].WithOwner) then
      FCreates.Delete(I);
  end;
end;

function TCodeReader.Read(const pOwnFiles: TArray<string>; const pForms: TComponentForms; const pClasses: TArray<string>): TComponentCode;
begin
  Result:= Default(TComponentCode);
  for var Path in pOwnFiles do
    FOwn.AddOrSetValue(LowerCase(Path), True);
  for var Name in pClasses do
    FFollow.AddOrSetValue(LowerCase(LastPart(Name)), True);
  for var Component in pForms.Components do
  begin
    FFollow.AddOrSetValue(LowerCase(Component.ClassName), True);
    var FormFile:= LowerCase(pForms.Forms[Component.FormNo].FilePath);
    var Classes: TArray<string>;
    if not FOnForm.TryGetValue(FormFile, Classes) then
      Classes:= nil;
    if not MatchText(Component.ClassName, Classes) then
      FOnForm.AddOrSetValue(FormFile, Classes + [Component.ClassName]);
  end;
  for var Name in FFollow.Keys do
    FWanted.AddOrSetValue(Name, True);
  if FHasProject then
  begin
    FindCreates;
    ReadSetRefs;
  end;
  { a form created in code is a form, not a component of one }
  for var Form in pForms.Forms do
    for var I:= FCreates.Count - 1 downto 0 do
      if SameText(FCreates[I].ClassName, Form.ClassName) then
        FCreates.Delete(I);
  var Ids: TArray<Int64>:= nil;
  for var Id in (if FHasProject then FStores[0].GetAllFileIds else nil) do
    if IsOwn(FStores[0].GetFilePath(Id)) then
    begin
      Ids:= Ids + [Id];
      FOwnUnits.AddOrSetValue(LowerCase(ChangeFileExt(ExtractFileName(FStores[0].GetFilePath(Id)), '')), True);
    end;
  for var Id in Ids do
  begin
    var Path:= FStores[0].GetFilePath(Id);
    var Refs:= FStores[0].GetReferencesFromFile(Id);
    ReadTargets(Refs);
    ReadUses(Path, Refs);
    var OnForm: TArray<string>:= nil;
    FOnForm.TryGetValue(LowerCase(ChangeFileExt(Path, '.dfm')), OnForm);
    ReadUnits(Id, Path, Refs, OnForm);
  end;
  SetOrigins;
  DropNoComponents;
  Result.FilesRead:= Length(Ids);
  Result.UnknownSets:= FUnknownSets;
  Result.Uses_:= FUses.ToArray;
  Result.Creates:= FCreates.ToArray;
  Result.Origins:= FOrigins.Values.ToArray;
  Result.Units:= FUnits.Values.ToArray;
  for var I:= 0 to High(Result.Units) do
  begin
    var Path:= UnitPath(Result.Units[I].UnitName);
    Result.Units[I].Known:= Result.Units[I].Known or (Path <> '');
    Result.Units[I].Library_:= LibraryOfSource(Result.Units[I].UnitName, Path);
    if not Result.Units[I].Known then
      Result.Units[I].Idle:= nil;
  end;
  TArray.Sort<TUsedUnitRow>(Result.Units, TComparer<TUsedUnitRow>.Construct(
    function(const pLeft, pRight: TUsedUnitRow): Integer
    begin
      Result:= CompareText(pLeft.UnitName, pRight.UnitName);
    end));
end;

function ReadComponentCode(const pStores: TArray<ISymbolStore>; pHasProject: Boolean; const pOwnFiles: TArray<string>; const pForms: TComponentForms;
  const pClasses: TArray<string>): TComponentCode;
begin
  if Length(pStores) = 0 then
    Exit(Default(TComponentCode));
  var Reader:= TCodeReader.Create(pStores, pHasProject);
  try
    Result:= Reader.Read(pOwnFiles, pForms, pClasses);
  finally
    Reader.Free;
  end;
end;

end.