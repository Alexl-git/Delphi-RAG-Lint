unit DRagLint.Report.TextsCode.Owners;

{ drag-lint 2.19, translation helper, lane TRANS319: two units can have a constant, a variable or a routine of one name. While the files are
  read, a name is only noted with its file (PlaceName, PlaceParam); when all are read, TTextNames says from the uses clauses whose name it is.
  When that is not sure, the name stands for all of them, as it did before: better one text too many marked as a password than one shown.
  Since 2.20 the member of a class is one name with its class (TextsCode.Classes): the type of what stands before the dot says which class. }

interface

uses
  System.Generics.Collections,
  DRagLint.Report.TextsCode.Classes;

type
  /// <summary>What one file declares and uses. Names are lower case.</summary>
  TFileNames = class
  strict private
    FUsedUnits: TList<string>;
    FOwn: TDictionary<string, Boolean>;
    FInner: TDictionary<string, Boolean>;
    FTypes: TDictionary<string, string>;
    FIsOpen: Boolean;
  public
    /// <summary>Creates it empty.</summary>
    /// <param name="pIsOpen">See IsOpen.</param>
    constructor Create(pIsOpen: Boolean);
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>The units it uses, in the order of the source.</summary>
    property UsedUnits: TList<string> read FUsedUnits;
    /// <summary>Its constants, variables and routines outside of classes; True = other files can use it.</summary>
    property Own: TDictionary<string, Boolean> read FOwn;
    /// <summary>The routines inside of routines.</summary>
    property Inner: TDictionary<string, Boolean> read FInner;
    /// <summary>The type of each name in Own, from TypeText.</summary>
    property Types: TDictionary<string, string> read FTypes;
    /// <summary>An include file, or a file with one: what it declares and uses is not known to its end.</summary>
    property IsOpen: Boolean read FIsOpen;
  end;

  /// <summary>The names of all files, and whose name is meant at a place.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TTextNames = class
  strict private
    FFiles: TObjectDictionary<Integer, TFileNames>;
    FUnits: TDictionary<string, TArray<Integer>>;
    FExporters: TDictionary<string, TArray<Integer>>;
    FClasses: TTextClasses;
    FKnown: TDictionary<string, TArray<string>>;
    function FileOf(pFile: Integer): TFileNames;
    function InReach(pFile: Integer): TArray<Integer>;
    function Exported(const pUnit, pName: string): TArray<Integer>;
    function Everywhere(pFile: Integer; const pName, pArg: string): TArray<string>;
    function OwnersOf(pFile: Integer; const pName: string): TArray<Integer>;
    function MemberNames(const pClass: TTextClass; pFile: Integer; const pName, pArg: string): TArray<string>;
    function TypeOfFirst(pFile: Integer; const pClass, pName: string; out pIsClass: Boolean): TTypeAt;
    function TypeOf(pFile: Integer; const pClass, pPath: string): TTypeAt;
    function UnitLevel(pFile: Integer; const pName, pArg: string): TArray<string>;
    function FindName(const pName: string): TArray<string>;
  public
    /// <summary>Creates it without any files.</summary>
    constructor Create;
    /// <summary>Frees what was noted.</summary>
    destructor Destroy; override;
    /// <summary>Adds a file, or takes the one of this number again.</summary>
    /// <param name="pFile">Its number.</param>
    /// <param name="pUnit">The name of the unit.</param>
    /// <param name="pIsOpen">See TFileNames.IsOpen.</param>
    /// <returns>Where its uses clauses go; owned by this object.</returns>
    function AddFile(pFile: Integer; const pUnit: string; pIsOpen: Boolean): TFileNames;
    /// <summary>Notes a constant, a variable or a routine outside of a class.</summary>
    /// <param name="pFile">The file, added before.</param>
    /// <param name="pName">The name.</param>
    /// <param name="pIsExported">True = it stands in the interface part.</param>
    /// <param name="pType">Its type, or what the function gives, from TypeText; '' = not known.</param>
    procedure Declare(pFile: Integer; const pName: string; pIsExported: Boolean; const pType: string);
    /// <summary>Notes a routine inside of a routine.</summary>
    /// <param name="pFile">The file, added before.</param>
    /// <param name="pName">The name.</param>
    procedure DeclareInner(pFile: Integer; const pName: string);
    /// <summary>The names for TTextWays. Call it when all files are read.</summary>
    /// <param name="pName">A name; one of PlaceName or PlaceParam, also behind BACK_MARK, is replaced.</param>
    /// <returns>One name for each unit it can mean; any other name as it is.</returns>
    function Find(const pName: string): TArray<string>;
    /// <summary>The classes of the files; fill it while the files are read.</summary>
    property Classes: TTextClasses read FClasses;
  end;

const
  /// <summary>In front of the unit of PlaceName: it is a member of something, never the name of a unit.</summary>
  A_MEMBER = '?';
  /// <summary>Stands before the name of a parameter that brings a text back.</summary>
  BACK_MARK = 'back:';

  /// <summary>As the class of PlaceName: the place lies in a `with`, a name without a dot can belong to anything.</summary>
  IN_WITH = '*';
  /// <summary>Before the name of a type in pBefore: a value of this type.</summary>
  TYPE_MARK = '@';
  /// <summary>Behind a name in pBefore: the call of a function, or a cast.</summary>
  CALL_MARK = '()';
  /// <summary>Behind a name in pBefore: one item of the list it is.</summary>
  ITEM_MARK = '[i]';

/// <summary>Do these names mean one thing that is known for certain: one member of one class, or something of one unit?</summary>
/// <param name="pNames">What TTextNames.Find gave.</param>
/// <returns>False also for a name alone, and for no name.</returns>
/// <remarks>Pure.</remarks>
function IsCertain(const pNames: TArray<string>): Boolean;

/// <summary>A name at a place in a file.</summary>
/// <param name="pFile">The number of the file.</param>
/// <param name="pClass">The class whose method or declaration it stands in; '' = none, IN_WITH = a `with` stands around it.</param>
/// <param name="pBefore">What stands before its dot: a unit, or names with dots, each with CALL_MARK or ITEM_MARK behind it, the first one also
/// TYPE_MARK and a type; '' = no dot, A_MEMBER = something else.</param>
/// <param name="pName">The name.</param>
/// <returns>A name that TTextNames.Find replaces.</returns>
/// <remarks>Pure.</remarks>
function PlaceName(pFile: Integer; const pClass, pBefore, pName: string): string;

/// <summary>A parameter of a routine that is called, or declared, at a place in a file.</summary>
/// <param name="pFile">The number of the file.</param>
/// <param name="pClass">As for PlaceName.</param>
/// <param name="pBefore">As for PlaceName.</param>
/// <param name="pRoutine">The routine.</param>
/// <param name="pArg">The parameter, from 0.</param>
/// <returns>A name that TTextNames.Find replaces.</returns>
/// <remarks>Pure.</remarks>
function PlaceParam(pFile: Integer; const pClass, pBefore, pRoutine: string; pArg: Integer): string;

implementation

uses
  System.SysUtils,
  DRagLint.Report.TextsCode.Ends;

const
  PLACE_MARK = 'r:';

{ r:file:class:before:name:arg; no name of Pascal holds a colon }
function PlaceText(pFile: Integer; const pClass, pBefore, pName, pArg: string): string;
begin
  Result:= Format('%s%d:%s:%s:%s:%s', [PLACE_MARK, pFile, LowerCase(pClass), LowerCase(pBefore).Replace(':', ''), LowerCase(pName), pArg]);
end;

function PlaceName(pFile: Integer; const pClass, pBefore, pName: string): string;
begin
  Result:= PlaceText(pFile, pClass, pBefore, pName, '');
end;

function PlaceParam(pFile: Integer; const pClass, pBefore, pRoutine: string; pArg: Integer): string;
begin
  Result:= PlaceText(pFile, pClass, pBefore, pRoutine, pArg.ToString);
end;

{ x:unit number:name  ax:unit number:routine:arg  m:class:member  am:class:method:arg }
function IsCertain(const pNames: TArray<string>): Boolean;
begin
  Result:= pNames <> nil;
  for var Name in pNames do
    Result:= Result and (Name.StartsWith('x:') or Name.StartsWith('ax:') or Name.StartsWith('m:') or Name.StartsWith('am:'));
end;

function UnitKey(pFile: Integer; const pName, pArg: string): string;
begin
  Result:= if pArg = '' then Format('x:%d:%s', [pFile, pName]) else Format('ax:%d:%s:%s', [pFile, pName, pArg]);
end;

function MemberKey(const pClassKey, pName, pArg: string): string;
begin
  Result:= if pArg = '' then Format('m:%s:%s', [pClassKey, pName]) else Format('am:%s:%s:%s', [pClassKey, pName, pArg]);
end;

{ The name alone: something of a library, or nobody knows of what. A name like Value is followed inside of its file only. }
function LooseKey(pFile: Integer; const pName, pArg: string): string;
begin
  Result:= if pArg <> '' then ParamName(pName, pArg.ToInteger) else if IsCommonName(pName) then Format('u:%d:%s', [pFile, pName]) else 'g:' + pName;
end;

{ ---------- TFileNames ---------- }

constructor TFileNames.Create(pIsOpen: Boolean);
begin
  inherited Create;
  FIsOpen:= pIsOpen;
  FUsedUnits:= TList<string>.Create;
  FOwn:= TDictionary<string, Boolean>.Create;
  FInner:= TDictionary<string, Boolean>.Create;
  FTypes:= TDictionary<string, string>.Create;
end;

destructor TFileNames.Destroy;
begin
  FTypes.Free;
  FInner.Free;
  FOwn.Free;
  FUsedUnits.Free;
  inherited;
end;

{ ---------- TTextNames ---------- }

constructor TTextNames.Create;
begin
  inherited Create;
  FFiles:= TObjectDictionary<Integer, TFileNames>.Create([doOwnsValues]);
  FUnits:= TDictionary<string, TArray<Integer>>.Create;
  FExporters:= TDictionary<string, TArray<Integer>>.Create;
  FClasses:= TTextClasses.Create(InReach);
  FKnown:= TDictionary<string, TArray<string>>.Create;
end;

destructor TTextNames.Destroy;
begin
  FKnown.Free;
  FClasses.Free;
  FExporters.Free;
  FUnits.Free;
  FFiles.Free;
  inherited;
end;

procedure AddNumber(pList: TDictionary<string, TArray<Integer>>; const pName: string; pNumber: Integer);
begin
  var Numbers: TArray<Integer>;
  if not pList.TryGetValue(pName, Numbers) then
    Numbers:= nil;
  pList.AddOrSetValue(pName, Numbers + [pNumber]);
end;

function TTextNames.AddFile(pFile: Integer; const pUnit: string; pIsOpen: Boolean): TFileNames;
begin
  if FFiles.TryGetValue(pFile, Result) then
    Exit; { the unit once more, with the branches of another build }
  Result:= TFileNames.Create(pIsOpen);
  FFiles.Add(pFile, Result);
  AddNumber(FUnits, LowerCase(pUnit), pFile);
end;

function TTextNames.FileOf(pFile: Integer): TFileNames;
begin
  if not FFiles.TryGetValue(pFile, Result) then
    raise EArgumentOutOfRangeException.CreateFmt('file %d was not added', [pFile]);
end;

{ The last used unit comes first, as for the compiler. }
function TTextNames.InReach(pFile: Integer): TArray<Integer>;
var
  Files: TArray<Integer>;
begin
  Result:= [pFile];
  var Names:= FileOf(pFile);
  for var I:= Names.UsedUnits.Count - 1 downto 0 do
    if FUnits.TryGetValue(Names.UsedUnits[I], Files) then
      Result:= Result + Files;
end;

procedure TTextNames.Declare(pFile: Integer; const pName: string; pIsExported: Boolean; const pType: string);
begin
  var Names:= FileOf(pFile);
  var Name:= LowerCase(pName);
  var WasExported: Boolean;
  var IsKnown:= Names.Own.TryGetValue(Name, WasExported);
  var IsExported:= pIsExported or Names.IsOpen; { an include file can use what stands behind `implementation` }
  if IsExported and not (IsKnown and WasExported) then
    AddNumber(FExporters, Name, pFile);
  Names.Own.AddOrSetValue(Name, IsExported or IsKnown and WasExported);
  if (pType <> '') or not Names.Types.ContainsKey(Name) then
    Names.Types.AddOrSetValue(Name, pType);
end;

procedure TTextNames.DeclareInner(pFile: Integer; const pName: string);
begin
  FileOf(pFile).Inner.AddOrSetValue(LowerCase(pName), True);
end;

{ The files of this unit that export the name; with --root there can be several. }
function TTextNames.Exported(const pUnit, pName: string): TArray<Integer>;
begin
  Result:= nil;
  var Files: TArray<Integer>;
  var IsExported: Boolean;
  if FUnits.TryGetValue(pUnit, Files) then
    for var One in Files do
      if FileOf(One).Own.TryGetValue(pName, IsExported) and IsExported then
        Result:= Result + [One];
end;

{ Nobody knows which one: the name alone, each unit that has it, and each class. }
function TTextNames.Everywhere(pFile: Integer; const pName, pArg: string): TArray<string>;
var
  Files: TArray<Integer>;
begin
  Result:= [LooseKey(pFile, pName, pArg)];
  var IsInFile:= (pArg = '') and IsCommonName(pName);
  if not IsInFile and FExporters.TryGetValue(pName, Files) then
    for var One in Files do
      Result:= Result + [UnitKey(One, pName, pArg)];
  var IsExported: Boolean;
  if not IsInFile and FileOf(pFile).Own.TryGetValue(pName, IsExported) and not IsExported then
    Result:= Result + [UnitKey(pFile, pName, pArg)];
  for var One in FClasses.KeysOfAll(pName) do
    if not IsInFile or One.StartsWith(pFile.ToString + '.') then
      Result:= Result + [MemberKey(One, pName, pArg)];
end;

{ The units a name without a dot can belong to when no class has it here; nil = nobody knows. }
function TTextNames.OwnersOf(pFile: Integer; const pName: string): TArray<Integer>;
begin
  Result:= nil;
  var Names:= FileOf(pFile);
  if Names.Inner.ContainsKey(pName) then
    Exit;
  if Names.Own.ContainsKey(pName) then
    Result:= [pFile]
  else if not Names.IsOpen then
    for var I:= Names.UsedUnits.Count - 1 downto 0 do
    begin
      Result:= Exported(Names.UsedUnits[I], pName);
      if Result <> nil then
        Exit;
    end;
end;

function TTextNames.UnitLevel(pFile: Integer; const pName, pArg: string): TArray<string>;
begin
  Result:= nil;
  if (pArg <> '') or not IsCommonName(pName) then
    for var One in OwnersOf(pFile, pName) do
      Result:= Result + [UnitKey(One, pName, pArg)];
  if Result = nil then
    Result:= Everywhere(pFile, pName, pArg);
end;

function TTextNames.MemberNames(const pClass: TTextClass; pFile: Integer; const pName, pArg: string): TArray<string>;
var
  Key: string;
begin
  case FClasses.KeyOf(pClass, pName, Key) of
    csKnown: Result:= [MemberKey(Key, pName, pArg)];
    csLibrary: Result:= [LooseKey(pFile, pName, pArg)];
  else
    Result:= Everywhere(pFile, pName, pArg);
  end;
end;

{ The type of the first name of a path: a member of the class around it, something of a unit, or a class itself. }
function TTextNames.TypeOfFirst(pFile: Integer; const pClass, pName: string; out pIsClass: Boolean): TTypeAt;
var
  Around: TTextClass;
begin
  pIsClass:= False;
  if (pClass <> '') and (FClasses.Find(TTypeAt.Make(pFile, pClass), Around) = csKnown) and FClasses.MemberType(Around, pName, Result) then
    Exit;
  var Owners:= OwnersOf(pFile, pName);
  if Length(Owners) = 1 then
  begin
    Result:= TTypeAt.Make(Owners[0], '');
    FileOf(Owners[0]).Types.TryGetValue(pName, Result.Text);
    Exit;
  end;
  Result:= TTypeAt.Make(pFile, pName);
  pIsClass:= (Owners = nil) and (FClasses.Find(Result, Around) = csKnown);
  if not pIsClass then
    Result.Text:= '';
end;

{ settings.inner()[i].word: the type of the last part; Text = '' when nobody knows. }
function TTextNames.TypeOf(pFile: Integer; const pClass, pPath: string): TTypeAt;
var
  Holder: TTextClass;
begin
  Result:= TTypeAt.Make(pFile, '');
  var Parts:= pPath.Split(['.']);
  for var I:= 0 to High(Parts) do
  begin
    var WithItems:= Parts[I].Replace(CALL_MARK, '');
    var Name:= WithItems.Replace(ITEM_MARK, '');
    var IsClass: Boolean;
    if (I = 0) and Name.StartsWith(TYPE_MARK) then
      Result.Text:= Name.Substring(1)
    else if I = 0 then
      Result:= TypeOfFirst(pFile, pClass, Name, IsClass)
    else if Name <> 'create' then { it gives an object of the class before it }
      if (FClasses.Find(Result, Holder) <> csKnown) or not FClasses.MemberType(Holder, Name, Result) then
        Exit(TTypeAt.Make(pFile, ''));
    for var N:= 1 to (WithItems.Length - Name.Length) div Length(ITEM_MARK) do
      Result.Text:= if Result.Text.EndsWith(LIST_MARK) then Result.Text.Substring(0, Result.Text.Length - Length(LIST_MARK)) else '';
  end;
end;

function TTextNames.FindName(const pName: string): TArray<string>;
var
  Holder: TTextClass;
  Key: string;
begin
  var Parts:= pName.Split([':']);
  var FileNo:= Parts[1].ToInteger;
  var Around:= Parts[2];
  var Before:= Parts[3];
  var Name:= Parts[4];
  var Arg:= Parts[5];
  if Before = '' then
  begin
    if Around = IN_WITH then
      Exit(Everywhere(FileNo, Name, Arg));
    if Around <> '' then
      if FClasses.Find(TTypeAt.Make(FileNo, Around), Holder) <> csKnown then
        Exit(Everywhere(FileNo, Name, Arg))
      else if FClasses.KeyOf(Holder, Name, Key) <> csLibrary then
        Exit(MemberNames(Holder, FileNo, Name, Arg));
    Exit(UnitLevel(FileNo, Name, Arg));
  end;
  Result:= nil;
  if not FileOf(FileNo).IsOpen and ((Arg <> '') or not IsCommonName(Name)) then
    for var Owner in Exported(Before, Name) do
      Result:= Result + [UnitKey(Owner, Name, Arg)];
  if Result <> nil then
    Exit;
  case FClasses.Find(TypeOf(FileNo, if Around = IN_WITH then '' else Around, Before), Holder) of
    csKnown: Result:= MemberNames(Holder, FileNo, Name, Arg);
    csLibrary: Result:= [LooseKey(FileNo, Name, Arg)];
  else
    Result:= Everywhere(FileNo, Name, Arg);
  end;
end;

function TTextNames.Find(const pName: string): TArray<string>;
begin
  var IsBack:= pName.StartsWith(BACK_MARK);
  var Name:= if IsBack then pName.Substring(BACK_MARK.Length) else pName;
  Result:= [pName];
  if not Name.StartsWith(PLACE_MARK) then
    Exit;
  if not FKnown.TryGetValue(Name, Result) then
  begin
    Result:= FindName(Name);
    FKnown.Add(Name, Result);
  end;
  if IsBack then
  begin
    Result:= Copy(Result);
    for var I:= 0 to High(Result) do
      Result[I]:= BACK_MARK + Result[I];
  end;
end;

end.