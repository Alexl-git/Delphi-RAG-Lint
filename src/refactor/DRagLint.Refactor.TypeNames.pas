unit DRagLint.Refactor.TypeNames;

/// <summary>What a type name stands for: the one check of all refactorings that compare two parameter lists.</summary>

interface

uses
  System.Generics.Collections,
  FireDAC.Comp.Client;

type
  /// <summary>What a type name stands for: the compiler sees through `TStDate = Integer`, a list with the other name is the same list.</summary>
  /// <remarks>A name is looked up in the unit it stands in, then in the units that one uses, the last one first. `type Integer` is a type
  /// of its own. NativeInt is Integer or Int64 by platform and stays itself: the build of the plan decides. Reads the connections it was given and
  /// does not own them. Not thread-safe.</remarks>
  TTypeNames = class
  strict private
    FConns: TArray<TFDConnection>;
    FUses: TDictionary<string, TArray<string>>;
    function UsesOf(const pPath: string): TArray<string>;
    function Rank(const pHome, pPath, pOwner: string): Integer;
    function Target(const pName: string; var pPath: string): string;
  public
    /// <summary>A check over some indexes.</summary>
    /// <param name="pConns">The connections, the project first; they stay the caller's.</param>
    constructor Create(const pConns: TArray<TFDConnection>);
    /// <summary>Frees the cache.</summary>
    destructor Destroy; override;
    /// <summary>The compared form of a type text, aliases followed to their end, also behind `array of`.</summary>
    /// <param name="pType">The type as it is written.</param>
    /// <param name="pPath">The file it stands in.</param>
    /// <returns>The form; equal for two names of one type.</returns>
    function Key(const pType, pPath: string): string;
    /// <summary>True when both texts name one type.</summary>
    /// <param name="pType">A type as it is written.</param>
    /// <param name="pPath">The file it stands in.</param>
    /// <param name="pOther">The other type.</param>
    /// <param name="pOtherPath">The file of the other type.</param>
    /// <returns>The answer.</returns>
    function Same(const pType, pPath, pOther, pOtherPath: string): Boolean;
    /// <summary>What Delphi compares to tell two overloads apart at one position: const / constref / none are one passing class, var / out another.</summary>
    /// <param name="pModifier">The modifier in small letters, '' for none.</param>
    /// <param name="pType">The type as it is written.</param>
    /// <param name="pPath">The file it stands in.</param>
    /// <returns>The key.</returns>
    function ParamKey(const pModifier, pType, pPath: string): string;
  end;

/// <summary>A type text compared the way overload resolution sees it: case, blanks and a unit qualifier dropped; no alias is followed.</summary>
/// <param name="pType">The type as it is written.</param>
/// <returns>The form.</returns>
function NormType(const pType: string): string;

/// <summary>True for a name, also with a unit or a class before it.</summary>
/// <param name="pText">The text, without blanks around it.</param>
/// <returns>The answer.</returns>
function IsDottedIdent(const pText: string): Boolean;

implementation

uses
  System.SysUtils, System.StrUtils, System.Math, System.IOUtils,
  FireDAC.Stan.Param,
  DRagLint.Core.DelphiName, DRagLint.Core.Encoding;

const
  CMaxAliasSteps    = 32;     // a chain of names longer than this is a cycle in the index
  NAME_STRING       = 'string';
  { two names of one type in every platform (E2004 when only they differ); TDateTime, Real, ByteBool and WideString are types of their own }
  SAME_TYPES: array[0..12, Boolean] of string = (('longint', 'integer'), ('int32', 'integer'), ('fixedint', 'integer'), ('longword', 'cardinal'),
    ('uint32', 'cardinal'), ('fixeduint', 'cardinal'), ('uint8', 'byte'), ('int8', 'shortint'), ('uint16', 'word'), ('int16', 'smallint'),
    ('unicodestring', NAME_STRING), ('pwidechar', 'pchar'), ('widechar', 'char'));

{ An open query with one text parameter `:a`; the caller frees it. }
function OpenByText(pConn: TFDConnection; const pSql, pValue: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  try
    Result.Connection:= pConn;
    Result.SQL.Text:= pSql;
    Result.ParamByName('a').AsWideString:= pValue;
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;
{ A type text compared the way overload resolution sees it: case, blanks and a unit qualifier dropped. }
function NormType(const pType: string): string;
begin
  Result:= LowerCase(pType.Replace(' ', ''));
  if Result.Contains('<') then Exit;
  var Dot:= LastDelimiter('.', Result);
  if Dot > 0 then Result:= Copy(Result, Dot + 1, MaxInt);
end;

function IsDottedIdent(const pText: string): Boolean;
begin
  Result:= pText <> '';
  for var Part in pText.Split(['.']) do
    if not IsDelphiName(Part) then Exit(False);
end;

{ TTypeNames }

constructor TTypeNames.Create(const pConns: TArray<TFDConnection>);
begin
  inherited Create;
  FConns:= pConns;
  FUses:= TDictionary<string, TArray<string>>.Create;
end;

destructor TTypeNames.Destroy;
begin
  FUses.Free;
  inherited Destroy;
end;

function TTypeNames.UsesOf(const pPath: string): TArray<string>;
begin
  if FUses.TryGetValue(LowerCase(pPath), Result) then Exit;
  Result:= nil;
  for var Conn: TFDConnection in FConns do
  begin
    var Q:= OpenByText(Conn, 'SELECT u.unit_name FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE f.path = :a COLLATE NOCASE ' +
      'ORDER BY u.start_line, u.start_col', pPath);
    try
      while not Q.Eof do
      begin
        Result:= Result + [Q.Fields[0].AsString];
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    if Result <> nil then Break;
  end;
  FUses.Add(LowerCase(pPath), Result);
end;

{ How near a declaration in pHome is to a name in pPath: the own unit, else the place in the uses clause; 0 = not to be seen there. }
function TTypeNames.Rank(const pHome, pPath, pOwner: string): Integer;
begin
  var HomeUnit:= ChangeFileExt(ExtractFileName(pHome), '');
  if (pOwner <> '') and not SameLibraryUnit(pOwner, HomeUnit) then Exit(0);
  if SameText(pHome, pPath) then Exit(MaxInt);
  var Used:= UsesOf(pPath);
  for var I:= High(Used) downto 0 do
    if SameLibraryUnit(Used[I], HomeUnit) then Exit(I + 1);
  Result:= 0;
end;

{ The type pName is an alias of, '' when it is none; pPath becomes the file that says so. }
function TTypeNames.Target(const pName: string; var pPath: string): string;
begin
  Result:= '';
  var Dot:= LastDelimiter('.', pName);
  var Best:= 0;
  var Home:= '';
  for var Conn: TFDConnection in FConns do
  begin
    var Q:= OpenByText(Conn, 'SELECT s.kind, COALESCE(s.signature, ''''), COALESCE(s.heritage, ''''), f.path, s.start_line FROM symbols s ' +
      'JOIN files f ON f.id = s.file_id JOIN symbols p ON p.id = s.parent_id WHERE s.name = :a COLLATE NOCASE ' +
      'AND p.kind IN (''unit'', ''program'')', Copy(pName, Dot + 1, MaxInt));
    try
      while not Q.Eof do
      begin
        var Near:= Rank(Q.Fields[3].AsString, pPath, Copy(pName, 1, Dot - 1));
        if Near > Best then
        begin
          Best:= Near;
          Home:= Q.Fields[3].AsString;
          Result:= if Q.Fields[0].AsString = 'type' then Q.Fields[2].AsString else '';
          { the index names no target for `TTitle = string`; the source tells it from `type string` }
          if (Result = '') and SameText(Q.Fields[1].AsString, NAME_STRING) and TFile.Exists(Home) then
          begin
            var Lines:= TSourceFile.ReadAllLines(Home);
            var Line:= Q.Fields[4].AsInteger;
            if InRange(Line, 1, Length(Lines)) and TNameRegEx.IsMatch(Lines[Line - 1], '(?i)=\s*string\s*;') then Result:= NAME_STRING;
          end;
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
  if Result <> '' then pPath:= Home;
end;

function TTypeNames.Key(const pType, pPath: string): string;
const
  CArrayOf = 'array of ';
begin
  var Name:= Trim(pType);
  if StartsText(CArrayOf, Name) then Exit(CArrayOf + Key(Copy(Name, Length(CArrayOf) + 1, MaxInt), pPath));
  var Path:= pPath;
  if IsDottedIdent(Name) then
    for var Step:= 1 to CMaxAliasSteps do
    begin
      var Next:= Target(Name, Path);
      if Next = '' then Break;
      Name:= Next;
    end;
  Result:= NormType(Name);
  for var I:= Low(SAME_TYPES) to High(SAME_TYPES) do
    if Result = SAME_TYPES[I, False] then Exit(SAME_TYPES[I, True]);
end;

function TTypeNames.Same(const pType, pPath, pOther, pOtherPath: string): Boolean;
begin
  Result:= (NormType(pType) = NormType(pOther)) or (Key(pType, pPath) = Key(pOther, pOtherPath));
end;

function TTypeNames.ParamKey(const pModifier, pType, pPath: string): string;
begin
  Result:= (if MatchStr(pModifier, ['var', 'out']) then 'ref' else 'val') + ':' + Key(pType, pPath);
end;

end.