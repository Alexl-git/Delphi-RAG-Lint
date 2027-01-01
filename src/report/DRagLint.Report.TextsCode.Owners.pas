unit DRagLint.Report.TextsCode.Owners;

{ drag-lint 2.19, translation helper, lane TRANS319: two units can have a constant, a variable or a routine of one name. While the files are
  read, a name is only noted with its file (PlaceName, PlaceParam); when all are read, TTextNames says from the uses clauses whose name it is.
  When that is not sure, the name stands for all of them, as it did before: better one text too many marked as a password than one shown. }

interface

uses
  System.Generics.Collections;

type
  /// <summary>What one file declares and uses. Names are lower case.</summary>
  TFileNames = class
  strict private
    FUsedUnits: TList<string>;
    FOwn: TDictionary<string, Boolean>;
    FMembers: TDictionary<string, Boolean>;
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
    /// <summary>The members of its classes and records, and the routines inside of routines.</summary>
    property Members: TDictionary<string, Boolean> read FMembers;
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
    FMembers: TDictionary<string, Boolean>;
    FKnown: TDictionary<string, TArray<string>>;
    function FileOf(pFile: Integer): TFileNames;
    function Exported(const pUnit, pName: string): TArray<Integer>;
    function Everywhere(const pName: string): TArray<Integer>;
    function OwnersOf(pFile: Integer; const pName: string): TArray<Integer>;
    function FindName(const pName: string): TArray<string>;
  public
    /// <summary>Creates it without any files.</summary>
    constructor Create;
    /// <summary>Frees what was noted.</summary>
    destructor Destroy; override;
    /// <summary>Adds a file.</summary>
    /// <param name="pFile">Its number.</param>
    /// <param name="pUnit">The name of the unit.</param>
    /// <param name="pIsOpen">See TFileNames.IsOpen.</param>
    /// <returns>Where its uses clauses go; owned by this object.</returns>
    function AddFile(pFile: Integer; const pUnit: string; pIsOpen: Boolean): TFileNames;
    /// <summary>Notes a constant, a variable or a routine outside of a class.</summary>
    /// <param name="pFile">The file, added before.</param>
    /// <param name="pName">The name.</param>
    /// <param name="pIsExported">True = it stands in the interface part.</param>
    procedure Declare(pFile: Integer; const pName: string; pIsExported: Boolean);
    /// <summary>Notes a member of a class or record, or a routine inside of a routine.</summary>
    /// <param name="pFile">The file, added before.</param>
    /// <param name="pName">The name.</param>
    procedure DeclareMember(pFile: Integer; const pName: string);
    /// <summary>The names for TTextWays. Call it when all files are read.</summary>
    /// <param name="pName">A name; one of PlaceName or PlaceParam, also behind BACK_MARK, is replaced.</param>
    /// <returns>One name for each unit it can mean; any other name as it is.</returns>
    function Find(const pName: string): TArray<string>;
  end;

const
  /// <summary>In front of the unit of PlaceName: it is a member of something, never the name of a unit.</summary>
  A_MEMBER = '?';
  /// <summary>Stands before the name of a parameter that brings a text back.</summary>
  BACK_MARK = 'back:';

/// <summary>A name at a place in a file.</summary>
/// <param name="pFile">The number of the file.</param>
/// <param name="pBefore">What stands before its dot; '' = no dot, A_MEMBER = a member.</param>
/// <param name="pName">The name.</param>
/// <returns>A name that TTextNames.Find replaces.</returns>
/// <remarks>Pure.</remarks>
function PlaceName(pFile: Integer; const pBefore, pName: string): string;

/// <summary>A parameter of a routine that is called, or declared, at a place in a file.</summary>
/// <param name="pFile">The number of the file.</param>
/// <param name="pBefore">What stands before the dot of the routine; '' = no dot.</param>
/// <param name="pRoutine">The routine.</param>
/// <param name="pArg">The parameter, from 0.</param>
/// <returns>A name that TTextNames.Find replaces.</returns>
/// <remarks>Pure.</remarks>
function PlaceParam(pFile: Integer; const pBefore, pRoutine: string; pArg: Integer): string;

implementation

uses
  System.SysUtils;

const
  PLACE_MARK = 'r:';
  ALL_UNITS = -1; { a name that is followed by its letters alone }

{ r:file:before:name:arg; no name of Pascal holds a colon }
function PlaceText(pFile: Integer; const pBefore, pName, pArg: string): string;
begin
  Result:= Format('%s%d:%s:%s:%s', [PLACE_MARK, pFile, LowerCase(pBefore).Replace(':', ''), LowerCase(pName), pArg]);
end;

function PlaceName(pFile: Integer; const pBefore, pName: string): string;
begin
  Result:= PlaceText(pFile, pBefore, pName, '');
end;

function PlaceParam(pFile: Integer; const pBefore, pRoutine: string; pArg: Integer): string;
begin
  Result:= PlaceText(pFile, pBefore, pRoutine, pArg.ToString);
end;

{ ---------- TFileNames ---------- }

constructor TFileNames.Create(pIsOpen: Boolean);
begin
  inherited Create;
  FIsOpen:= pIsOpen;
  FUsedUnits:= TList<string>.Create;
  FOwn:= TDictionary<string, Boolean>.Create;
  FMembers:= TDictionary<string, Boolean>.Create;
end;

destructor TFileNames.Destroy;
begin
  FMembers.Free;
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
  FMembers:= TDictionary<string, Boolean>.Create;
  FKnown:= TDictionary<string, TArray<string>>.Create;
end;

destructor TTextNames.Destroy;
begin
  FKnown.Free;
  FMembers.Free;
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
  Result:= TFileNames.Create(pIsOpen);
  FFiles.Add(pFile, Result);
  AddNumber(FUnits, LowerCase(pUnit), pFile);
end;

function TTextNames.FileOf(pFile: Integer): TFileNames;
begin
  if not FFiles.TryGetValue(pFile, Result) then
    raise EArgumentOutOfRangeException.CreateFmt('file %d was not added', [pFile]);
end;

procedure TTextNames.Declare(pFile: Integer; const pName: string; pIsExported: Boolean);
begin
  var Names:= FileOf(pFile);
  var Name:= LowerCase(pName);
  var WasExported: Boolean;
  var IsKnown:= Names.Own.TryGetValue(Name, WasExported);
  var IsExported:= pIsExported or Names.IsOpen; { an include file can use what stands behind `implementation` }
  if IsExported and not (IsKnown and WasExported) then
    AddNumber(FExporters, Name, pFile);
  Names.Own.AddOrSetValue(Name, IsExported or IsKnown and WasExported);
end;

procedure TTextNames.DeclareMember(pFile: Integer; const pName: string);
begin
  FileOf(pFile).Members.AddOrSetValue(LowerCase(pName), True);
  FMembers.AddOrSetValue(LowerCase(pName), True);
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

{ Nobody knows which one: the name alone, and each unit that exports it. }
function TTextNames.Everywhere(const pName: string): TArray<Integer>;
begin
  if not FExporters.TryGetValue(pName, Result) then
    Result:= nil;
  Result:= [ALL_UNITS] + Result;
end;

{ Whose name is it, when it stands without a dot? }
function TTextNames.OwnersOf(pFile: Integer; const pName: string): TArray<Integer>;
begin
  var Names:= FileOf(pFile);
  if Names.Own.ContainsKey(pName) then
  begin
    Result:= [pFile];
    if Names.Members.ContainsKey(pName) then
      Result:= Result + Everywhere(pName);
    Exit;
  end;
  { a class can take a member of this name from its ancestor }
  if not Names.IsOpen and not FMembers.ContainsKey(pName) then
    for var I:= Names.UsedUnits.Count - 1 downto 0 do
    begin
      Result:= Exported(Names.UsedUnits[I], pName);
      if Result <> nil then
        Exit;
    end;
  Result:= Everywhere(pName);
end;

function TTextNames.FindName(const pName: string): TArray<string>;
begin
  var Parts:= pName.Split([':']);
  var FileNo:= Parts[1].ToInteger;
  var Before:= Parts[2];
  var Name:= Parts[3];
  var Arg:= Parts[4];
  var Owners: TArray<Integer>;
  Result:= nil;
  if Before = '' then
    Owners:= OwnersOf(FileNo, Name)
  else
  begin
    Owners:= Exported(Before, Name);
    if (Owners = nil) or FileOf(FileNo).IsOpen then
    begin
      Owners:= Everywhere(Name);
      if Arg = '' then
        Result:= [Format('u:%d:%s', [FileNo, Name])];
    end;
  end;
  for var Owner in Owners do
  begin
    var One: string;
    if Arg = '' then
      One:= if Owner = ALL_UNITS then 'g:' + Name else Format('x:%d:%s', [Owner, Name])
    else
      One:= if Owner = ALL_UNITS then Format('a:%s:%s', [Name, Arg]) else Format('ax:%d:%s:%s', [Owner, Name, Arg]);
    Result:= Result + [One];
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