unit DRagLint.Site.GuideLinks;

{ drag-lint 2.9 -- what a [[name]] and a source region of a guide mean in the project index: the entry of the site they lead to, or
  the nearest name when there is none.

  A name is looked up as a unit, a class or interface, or a declaration the pages list. A name the index knows but no page lists (a
  private member, a field of a record, a page cut by --max-pages) leads to the entry around it, and is no error. A name the index
  does not know is one. }

interface

uses
  System.SysUtils, System.Generics.Collections, FireDAC.Comp.Client, DRagLint.Core.Interfaces, DRagLint.Site.Model;

type
  /// <summary>Where a name of a guide leads.</summary>
  TGuideTarget = record
    /// <summary>The address relative to the site root; '' when the name exists and no page is near it.</summary>
    Url: string;
    /// <summary>The page the address belongs to; nil without an address.</summary>
    Page: TSitePage;
  end;

  /// <summary>A piece of source between two region directives.</summary>
  TGuideSource = record
    /// <summary>The source file, full path.</summary>
    Path: string;
    /// <summary>The line of its first line, from 1.</summary>
    Line: Integer;
    /// <summary>The lines without their common indent, LF between them.</summary>
    Code: string;
  end;

  /// <summary>Looks names of the project up for the guides of a site.</summary>
  /// <remarks>Opens the index of its own, read-only. Not thread-safe.</remarks>
  TGuideNames = class
  strict private
    type
      TOverload = record
        Types: string;
        Url: string;
        QName: string;
      end;
    var
      FStore: ISymbolStore;
      FQuery: TFDQuery;
      FModel: TSiteModel;
      FTargets: TDictionary<string, TGuideTarget>;
      FOverloads: TObjectDictionary<string, TList<TOverload>>;
      FNames: TList<string>;
      FUnitFiles: TDictionary<string, string>;
      FUnitNames: TList<string>;
    function TryEntry(const pName, pKey: string; var pTarget: TGuideTarget): Boolean;
    function IsKnown(const pName: string): Boolean;
    procedure ReadUnits;
  public
    /// <summary>Collects the entries of the pages.</summary>
    /// <param name="pDbPath">The index file.</param>
    /// <param name="pModel">The loaded pages; must outlive this object.</param>
    constructor Create(const pDbPath: string; pModel: TSiteModel);
    /// <summary>Closes the index.</summary>
    destructor Destroy; override;
    /// <summary>Finds a unit, type or member.</summary>
    /// <param name="pName">Unit, Unit.TClass, Unit.TClass.Member or a short type name that one page carries; a parameter list,
    /// as in <c>Load(Integer; string)</c>, chooses an overload.</param>
    /// <param name="pTarget">Where it leads.</param>
    /// <returns>False when the index does not know the name, or no overload has these parameters.</returns>
    function TryFind(const pName: string; out pTarget: TGuideTarget): Boolean;
    /// <summary>The name most like one that was not found.</summary>
    /// <param name="pName">The name as written.</param>
    /// <returns>A qualified name of the pages; '' when none is near.</returns>
    function Nearest(const pName: string): string;
    /// <summary>Reads a source region.</summary>
    /// <param name="pName">Unit.RegionName; the name of the region is the text of its directive and may hold blanks.</param>
    /// <param name="pSource">Its text, from the file as it is now.</param>
    /// <param name="pWhy">The reason when it cannot be shown.</param>
    /// <returns>True when exactly one region of the unit has the name.</returns>
    function TryRegion(const pName: string; out pSource: TGuideSource; out pWhy: string): Boolean;
  end;

/// <summary>The name of a list that is most like a wanted one.</summary>
/// <param name="pWanted">The name that was not found.</param>
/// <param name="pNames">The names there are.</param>
/// <param name="pShare">A name that differs in more than one of pShare letters is not near.</param>
/// <returns>The nearest name, the first in text order when several are; '' when none is near.</returns>
function NearestOf(const pWanted: string; const pNames: TArray<string>; pShare: Integer = 3): string;

/// <summary>The parameter types of a signature, to compare two of them.</summary>
/// <param name="pSignature">For example <c>(const pName: string; pX, pY: Integer = 0): Boolean</c>, or a list of types only.</param>
/// <returns>Lower case, without blanks, ';' between them, for example <c>string;integer;integer</c>.</returns>
function ParameterTypes(const pSignature: string): string;

implementation

uses
  System.Math, System.StrUtils, FireDAC.Stan.Param, DRagLint.Core.Encoding, DRagLint.Doc.Cref, DRagLint.Query.Regions,
  DRagLint.Storage.SQLite;

const
  LF = #10;
  { a short name may differ in this many letters }
  LEAST_DISTANCE = 3;
  { names that end alike are near even when half of the rest differs: a class was renamed }
  SAME_END_SHARE = 2;
  SQL_KNOWN = 'SELECT 1 FROM symbols WHERE qualified_name = :name COLLATE NOCASE AND kind NOT IN (''local_var'', ''param'') LIMIT 1';
  SQL_UNITS = 'SELECT s.qualified_name, f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind IN (''unit'', ''program'', ' +
    '''library'', ''package'') ORDER BY lower(s.qualified_name), f.path';

{ the edit distance, or pMost when it is not smaller }
function Distance(const pLeft, pRight: string; pMost: Integer): Integer;
begin
  if Abs(Length(pLeft) - Length(pRight)) >= pMost then
    Exit(pMost);
  var Row: TArray<Integer>;
  SetLength(Row, Length(pRight) + 1);
  for var J:= 0 to High(Row) do
    Row[J]:= J;
  for var I:= 1 to Length(pLeft) do
  begin
    var Diagonal:= Row[0];
    Row[0]:= I;
    var Least:= I;
    for var J:= 1 to Length(pRight) do
    begin
      var Changed:= Diagonal + Ord(pLeft[I] <> pRight[J]);
      Diagonal:= Row[J];
      Row[J]:= Min(Changed, Min(Row[J], Row[J - 1]) + 1);
      Least:= Min(Least, Row[J]);
    end;
    if Least >= pMost then
      Exit(pMost);
  end;
  Result:= Min(pMost, Row[High(Row)]);
end;

function NearestOf(const pWanted: string; const pNames: TArray<string>; pShare: Integer): string;
begin
  Result:= '';
  var Wanted:= pWanted.ToLowerInvariant;
  var Best:= Max(LEAST_DISTANCE, Length(Wanted) div pShare) + 1;
  for var Name in pNames do
  begin
    var D:= Distance(Wanted, Name.ToLowerInvariant, Best + 1);
    if (D < Best) or ((D = Best) and (Result <> '') and (CompareStr(Name, Result) < 0)) then
    begin
      Best:= D;
      Result:= Name;
    end;
  end;
end;

{ splits at pSign outside brackets }
function SplitOutside(const pText: string; pSign: Char): TArray<string>;
begin
  Result:= nil;
  var Depth:= 0;
  var From:= 0;
  for var I:= 0 to Length(pText) - 1 do
    case pText.Chars[I] of
      '(', '[', '<': Inc(Depth);
      ')', ']', '>': Dec(Depth);
    else
      if (pText.Chars[I] = pSign) and (Depth = 0) then
      begin
        Result:= Result + [pText.Substring(From, I - From)];
        From:= I + 1;
      end;
    end;
  Result:= Result + [pText.Substring(From)];
end;

function ParameterTypes(const pSignature: string): string;
const
  MODES: array[0..3] of string = ('const', 'var', 'out', 'in');
begin
  Result:= '';
  var Open:= pSignature.IndexOf('(');
  if Open < 0 then
    Exit;
  var Depth:= 0;
  var Close:= Open;
  while Close < Length(pSignature) do
  begin
    case pSignature.Chars[Close] of
      '(': Inc(Depth);
      ')': Dec(Depth);
    end;
    if Depth = 0 then
      Break;
    Inc(Close);
  end;
  var Types:= TStringBuilder.Create;
  try
    for var Part in SplitOutside(pSignature.Substring(Open + 1, Close - Open - 1), ';') do
    begin
      var Names:= SplitOutside(Part, ':');
      var Count:= 1;
      var TypeText:= Names[High(Names)];
      if Length(Names) > 1 then
        Count:= Length(Names[0].Split([',']))
      else
      begin
        { a list of types only: Load(Integer, string); an untyped parameter stands for itself }
        var Words:= Part.Trim.Split([' '], TStringSplitOptions.ExcludeEmpty);
        TypeText:= if (Length(Words) > 1) and MatchText(Words[0], MODES) then '' else string.Join(';', SplitOutside(Part, ','));
      end;
      TypeText:= SplitOutside(TypeText, '=')[0].Replace(' ', '').ToLowerInvariant;
      if (TypeText = '') and (Part.Trim = '') then
        Continue;
      for var I:= 1 to Count do
        Types.Append(if Types.Length = 0 then '' else ';').Append(if TypeText = '' then '?' else TypeText);
    end;
    Result:= Types.ToString;
  finally
    Types.Free;
  end;
end;

{ the dotted name without parameters and type parameters; '' when the text is no name }
function BareName(const pName: string): string;
begin
  var UnitName: string;
  if ParseCref(pName, UnitName, Result) <> crName then
    Result:= '';
end;

function LastPart(const pName: string): string;
begin
  Result:= pName.Substring(pName.LastIndexOf('.') + 1);
end;

constructor TGuideNames.Create(const pDbPath: string; pModel: TSiteModel);
begin
  inherited Create;
  FModel:= pModel;
  FStore:= TSQLiteSymbolStore.CreateReadable(pDbPath);
  FQuery:= TFDQuery.Create(nil);
  FQuery.Connection:= (FStore as TSQLiteSymbolStore).GetConnection;
  FTargets:= TDictionary<string, TGuideTarget>.Create;
  FOverloads:= TObjectDictionary<string, TList<TOverload>>.Create([doOwnsValues]);
  FNames:= TList<string>.Create;
  { a page before a declaration of the same name: a class is listed by its unit too }
  for var P in pModel.Pages do
  begin
    var Target: TGuideTarget;
    Target.Url:= P.Url;
    Target.Page:= P;
    if FTargets.TryAdd(BareName(P.QName).ToLowerInvariant, Target) then
      FNames.Add(P.QName);
  end;
  for var P in pModel.Pages do
    for var M in P.Members do
    begin
      var Key:= BareName(M.QName).ToLowerInvariant;
      var Target: TGuideTarget;
      Target.Url:= P.Url + '#' + M.Anchor;
      Target.Page:= P;
      if FTargets.TryAdd(Key, Target) then
        FNames.Add(M.QName);
      var Same: TList<TOverload>;
      if not FOverloads.TryGetValue(Key, Same) then
      begin
        Same:= TList<TOverload>.Create;
        FOverloads.Add(Key, Same);
      end;
      var One: TOverload;
      One.Types:= ParameterTypes(M.Signature);
      One.Url:= Target.Url;
      One.QName:= M.QName;
      Same.Add(One);
    end;
end;

destructor TGuideNames.Destroy;
begin
  FUnitNames.Free;
  FUnitFiles.Free;
  FNames.Free;
  FOverloads.Free;
  FTargets.Free;
  FQuery.Free;
  inherited Destroy;
end;

function TGuideNames.IsKnown(const pName: string): Boolean;
begin
  FQuery.SQL.Text:= SQL_KNOWN;
  FQuery.ParamByName('name').AsWideString:= pName;
  FQuery.Open;
  try
    Result:= not FQuery.Eof;
  finally
    FQuery.Close;
  end;
end;

{ an entry of its own; with parameters written, the overload that has them }
function TGuideNames.TryEntry(const pName, pKey: string; var pTarget: TGuideTarget): Boolean;
begin
  var Same: TList<TOverload>;
  Result:= not pName.Contains('(');
  if Result or not FOverloads.TryGetValue(pKey, Same) then
    Exit;
  var Wanted:= ParameterTypes(pName);
  for var One in Same do
    if One.Types = Wanted then
    begin
      pTarget.Url:= One.Url;
      Exit(True);
    end;
end;

function TGuideNames.TryFind(const pName: string; out pTarget: TGuideTarget): Boolean;
begin
  pTarget:= Default(TGuideTarget);
  var Name:= BareName(pName);
  if Name = '' then
    Exit(False);
  var Key:= Name.ToLowerInvariant;
  if FTargets.TryGetValue(Key, pTarget) then
    Exit(TryEntry(pName, Key, pTarget));
  if not Name.Contains('.') then
  begin
    pTarget.Page:= FModel.ResolvePage(Name, '');
    if Assigned(pTarget.Page) then
    begin
      pTarget.Url:= pTarget.Page.Url;
      Exit(True);
    end;
  end;
  if not IsKnown(Name) then
    Exit(False);
  { it exists and no page lists it: the entry around it }
  Result:= True;
  while Name.Contains('.') do
  begin
    Name:= Name.Substring(0, Name.LastIndexOf('.'));
    if FTargets.TryGetValue(Name.ToLowerInvariant, pTarget) then
      Exit;
  end;
end;

function TGuideNames.Nearest(const pName: string): string;
begin
  var Name:= BareName(pName);
  if Name = '' then
    Exit('');
  var Same: TList<TOverload>;
  if pName.Contains('(') and FOverloads.TryGetValue(Name.ToLowerInvariant, Same) then
  begin
    { the name is right, the parameters are not }
    var Lists: TArray<string>:= nil;
    for var One in Same do
      Lists:= Lists + [One.QName + '(' + One.Types.Replace(';', '; ') + ')'];
    Exit(string.Join(' or ', Lists));
  end;
  var SameEnd: TArray<string>:= nil;
  for var N in FNames do
    if SameText(LastPart(N), LastPart(Name)) then
      SameEnd:= SameEnd + [N];
  Result:= NearestOf(Name, SameEnd, SAME_END_SHARE);
  if Result = '' then
    Result:= NearestOf(Name, FNames.ToArray);
end;

procedure TGuideNames.ReadUnits;
begin
  if Assigned(FUnitFiles) then
    Exit;
  FUnitFiles:= TDictionary<string, string>.Create;
  FUnitNames:= TList<string>.Create;
  FQuery.SQL.Text:= SQL_UNITS;
  FQuery.Open;
  try
    var NameField:= FQuery.FieldByName('qualified_name');
    var PathField:= FQuery.FieldByName('path');
    while not FQuery.Eof do
    begin
      var Name: string:= NameField.AsWideString;
      if FUnitFiles.TryAdd(Name.ToLowerInvariant, PathField.AsWideString) then
        FUnitNames.Add(Name);
      FQuery.Next;
    end;
  finally
    FQuery.Close;
  end;
end;

{ the lines between the two directives, without the directives of regions inside and without the common indent }
function RegionText(const pLines: TArray<string>; const pSpan: TRegionSpan): string;
begin
  var Kept: TArray<string>:= nil;
  var Indent:= MaxInt;
  for var I:= pSpan.StartLine to Min(pSpan.EndLine - 2, High(pLines)) do
  begin
    var S:= pLines[I].Replace(#9, '  ').TrimRight;
    if S.TrimLeft.StartsWith('{$REGION', True) or S.TrimLeft.StartsWith('{$ENDREGION', True) then
      Continue;
    if S <> '' then
      Indent:= Min(Indent, Length(S) - Length(S.TrimLeft));
    Kept:= Kept + [S];
  end;
  for var I:= 0 to High(Kept) do
    if Kept[I] <> '' then
      Kept[I]:= Kept[I].Substring(Indent);
  Result:= string.Join(LF, Kept);
end;

function TGuideNames.TryRegion(const pName: string; out pSource: TGuideSource; out pWhy: string): Boolean;
begin
  Result:= False;
  pSource:= Default(TGuideSource);
  ReadUnits;
  { a unit name holds dots, a region name may: the longest unit wins }
  var Cut:= pName.LastIndexOf('.');
  while (Cut > 0) and not FUnitFiles.TryGetValue(pName.Substring(0, Cut).ToLowerInvariant, pSource.Path) do
    Cut:= pName.Substring(0, Cut).LastIndexOf('.');
  if Cut <= 0 then
  begin
    pWhy:= 'no unit of the index has this name';
    var Near:= NearestOf(pName.Substring(0, Max(0, pName.LastIndexOf('.'))), FUnitNames.ToArray);
    if Near <> '' then
      pWhy:= 'nearest: ' + Near;
    Exit;
  end;
  if not FileExists(pSource.Path) then
  begin
    pWhy:= 'the source file is gone';
    Exit;
  end;
  var Wanted:= RegionKey(pName.Substring(Cut + 1));
  var Found:= 0;
  var Span:= Default(TRegionSpan);
  var Names: TArray<string>:= nil;
  for var S in FindRegionsInFile(pSource.Path) do
    if (Wanted <> '') and SameText(RegionKey(S.Id), Wanted) then
    begin
      Inc(Found);
      Span:= S;
    end
    else if S.Id <> '' then
      Names:= Names + [RegionKey(S.Id)];
  if Found = 1 then
    if Span.EndLine > 0 then
    begin
      { decoded and split as FindRegionsInFile does it, so the line numbers agree }
      var Text:= TSourceFile.ReadAllText(pSource.Path, TEncoding.Default).Replace(#13#10, LF).Replace(#13, LF);
      pSource.Line:= Span.StartLine + 1;
      pSource.Code:= RegionText(Text.Split([LF]), Span);
      Exit(True);
    end
    else
      pWhy:= 'the region has no end'
  else if Found > 1 then
    pWhy:= 'several regions of the unit have this name'
  else
  begin
    var Near:= NearestOf(Wanted, Names);
    pWhy:= if Near <> '' then 'nearest: ' + pName.Substring(0, Cut + 1) + Near else 'the unit has no such region';
  end;
end;

end.
