unit DRagLint.Lint.DirectiveNames;

/// <summary>2.11: names that stand where the parsed text of a file shows none: in the condition of an IF or ELSEIF
/// directive, and in the files the source takes in with an include directive.</summary>
/// <remarks>Delphi says nothing about an unknown name in such a condition, it takes the other branch. A repair that takes
/// away the unit or the declaration behind the name therefore builds cleanly and changes the program, and the check by
/// compiling cannot see it.</remarks>

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model;

type
  /// <summary>One name, without its qualifiers, and the line of the asking file it belongs to.</summary>
  THiddenName = record
    /// <summary>The name as written.</summary>
    Name: string;
    /// <summary>1-based line of the directive in the asking file; for a name inside an include file the line of the
    /// include directive.</summary>
    Line: Integer;
    /// <summary>True when it stands in the condition of an IF or ELSEIF directive: the compiler reads its type or size there, the program
    /// reads no value.</summary>
    InCondition: Boolean;
  end;

  /// <summary>An include directive whose file was not found.</summary>
  TUnreadInclude = record
    /// <summary>The file name as written.</summary>
    Name: string;
    /// <summary>1-based line of the directive in the asking file.</summary>
    Line: Integer;
  end;

  /// <summary>The names of one file that only its directives and include files hold.</summary>
  THiddenNames = record
  public
    /// <summary>Every name, in source order; a name can come more than once.</summary>
    Names: TArray<THiddenName>;
    /// <summary>The words of the branches this build leaves out, in source order; empty without the index, which knows
    /// the branches. Another build needs what they name.</summary>
    LeftOut: TArray<THiddenName>;
    /// <summary>Include files that were not found: they can name anything.</summary>
    Unread: TArray<TUnreadInclude>;
    /// <summary>Reads a file that has no index row at hand.</summary>
    /// <param name="AFile">The source file.</param>
    /// <returns>Its names; empty when the file cannot be read. An include file is looked for near the file that names
    /// it and near AFile.</returns>
    class function OfFile(const AFile: string): THiddenNames; static;
    /// <summary>Reads an indexed file; the index knows the include files the search path of the project gives.</summary>
    /// <param name="AStore">The index; must not be nil.</param>
    /// <param name="AFileId">files.id of the source file.</param>
    /// <returns>Its names. An include in a branch the project does not build is no unread one.</returns>
    class function OfIndexed(const AStore: ISymbolStore; AFileId: Int64): THiddenNames; static;
    /// <summary>The first unread include in a range of lines.</summary>
    /// <param name="AFrom">First line.</param>
    /// <param name="ATo">Last line.</param>
    /// <returns>Its name, '' when every include of the range was read.</returns>
    function UnreadIn(AFrom, ATo: Integer): string;
    /// <summary>Does a name of the range fit?</summary>
    /// <param name="AName">The name, without qualifiers; case does not count.</param>
    /// <param name="AFrom">First line.</param>
    /// <param name="ATo">Last line.</param>
    /// <returns>True when it stands there.</returns>
    function Has(const AName: string; AFrom, ATo: Integer): Boolean;
    /// <summary>As Has, without the names that stand only in the condition of a directive.</summary>
    /// <param name="AName">The name, without qualifiers; case does not count.</param>
    /// <param name="AFrom">First line.</param>
    /// <param name="ATo">Last line.</param>
    /// <returns>True when an include file of the range names it.</returns>
    function HasInFile(const AName: string; AFrom, ATo: Integer): Boolean;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DRagLint.Core.Encoding,
  DRagLint.Core.NameRegEx,
  DRagLint.Preprocess,
  DRagLint.Storage.SQLite;

type
  { The walk over a file and the files it takes in. }
  THiddenNameReader = class
  strict private
    const
      TOKENS = '//[^\n]*|''[^''\n]*''|\{\$(\w+)([^}]*)\}|\(\*\$(\w+)(.*?)\*\)|\{[^}]*\}|\(\*.*?\*\)|[A-Za-z_]\w*|;';
      BRACE_WORD = 1;   { groups of TOKENS: the word of a directive in braces, its text in the next group }
      STAR_WORD  = 3;   { the same between bracket and asterisk }
    var
      FHost   : string;
      FInUses : Boolean;   { between USES and its semicolon, across the include files: an entry is no use of its own unit }
      FKnown  : TArray<string>;   { what the index recorded; '?' in front of a place where nothing was }
      FLeftOut: TArray<TPpRegionRow>;   { the branches of the asking file this build leaves out }
      FSeen   : TList<string>;
      FNames  : TList<THiddenName>;
      FOther  : TList<THiddenName>;   { the words of the left-out branches }
      FUnread : TList<TUnreadInclude>;
    function Find(const AName, ABeside: string; out APath: string): Boolean;
    class procedure Note(const AText: string; ALine: Integer; ATo: TList<THiddenName>; AInCondition: Boolean = False); static;
    function IsLeftOut(ALine: Integer): Boolean;
    procedure Take(const AArgument, ABeside: string; ALine: Integer);
    procedure Walk(const AFile: string; AHostLine: Integer);
  public
    constructor Create(const AHost: string; const AKnown: TArray<string>; const ARegions: TArray<TPpRegionRow>);
    destructor Destroy; override;
    function Read: THiddenNames;
  end;

constructor THiddenNameReader.Create(const AHost: string; const AKnown: TArray<string>; const ARegions: TArray<TPpRegionRow>);
begin
  inherited Create;
  FHost   := AHost;
  FKnown  := AKnown;
  FLeftOut:= ARegions;
  FSeen   := TList<string>.Create;
  FNames  := TList<THiddenName>.Create;
  FOther  := TList<THiddenName>.Create;
  FUnread := TList<TUnreadInclude>.Create;
end;

destructor THiddenNameReader.Destroy;
begin
  FUnread.Free;
  FOther.Free;
  FNames.Free;
  FSeen.Free;
  inherited;
end;

function THiddenNameReader.Find(const AName, ABeside: string; out APath: string): Boolean;
begin
  for var Known: string in FKnown do
    if not Known.StartsWith(UNRESOLVED_INCLUDE_MARK) and SameText(ExtractFileName(Known), ExtractFileName(AName)) then
    begin
      APath:= Known;
      if TFile.Exists(APath) then Exit(True);
    end;
  for var Folder: string in [ExtractFilePath(ABeside), ExtractFilePath(FHost)] do
  begin
    APath:= PPResolveInclude(AName, Folder, True, nil);   { the search of the index: beside, below, up to three levels above }
    if APath <> '' then Exit(True);
  end;
  Result:= False;
end;

class procedure THiddenNameReader.Note(const AText: string; ALine: Integer; ATo: TList<THiddenName>; AInCondition: Boolean);
begin
  var One: THiddenName;
  One.Line:= ALine;
  One.InCondition:= AInCondition;
  for var M: TMatch in TRegEx.Matches(AText, '''[^'']*''|[A-Za-z_]\w*') do
    if not M.Value.StartsWith('''') then
    begin
      One.Name:= M.Value;
      ATo.Add(One);
    end;
end;

function THiddenNameReader.IsLeftOut(ALine: Integer): Boolean;
begin
  for var I: Integer:= 0 to High(FLeftOut) do { by index: asked for every word of the file, and a copy of a row copies its texts }
    if not FLeftOut[I].Active and (FLeftOut[I].StartLine < ALine) and (ALine < FLeftOut[I].EndLine) then Exit(True);
  Result:= False;
end;

{ An include that is not found counts when this build takes it in: for the asking file its branch says so, for a file taken
  in the list of the index. }
procedure THiddenNameReader.Take(const AArgument, ABeside: string; ALine: Integer);
begin
  var Name: string:= Trim(AArgument);
  if (Name = '') or StartsText('+', Name) or StartsText('-', Name) then Exit;   { the I/O check switch }
  Name:= if Name.StartsWith('''') then Name.Split([''''])[1] else Name.Split([' ', #9])[0];
  Name:= Name.Replace('/', '\');
  if ExtractFileExt(Name) = '' then Name:= Name + '.pas';
  var Path: string;
  if Find(Name, ABeside, Path) then
    Walk(Path, ALine)
  else if (if SameText(ABeside, FHost) then not IsLeftOut(ALine) else ContainsText(string.Join('|', FKnown), ExtractFileName(Name))) then
  begin
    var Lost: TUnreadInclude;
    Lost.Name:= Name;
    Lost.Line:= ALine;
    FUnread.Add(Lost);
  end;
end;

{ AHostLine = 0: AFile is the asking file, whose code the parser sees; only its directives count. In a file it takes in
  every word of the code counts, except the entries of a uses clause.
  The words of the asking file's own left-out branches are kept apart. }
procedure THiddenNameReader.Walk(const AFile: string; AHostLine: Integer);
begin
  var Key: string:= LowerCase(AFile);
  if FSeen.Contains(Key) then Exit;
  FSeen.Add(Key);
  var Text: string:= TSourceFile.ReadAllText(AFile, TSourcePage.Machine);
  if (AHostLine = 0) and not Text.Contains('$') then Exit;
  var Line: Integer:= 1;
  var At  : Integer:= 1;
  for var M: TMatch in TRegEx.Matches(Text, TOKENS, [roSingleLine]) do
  begin
    while At < M.Index do
    begin
      if Text[At] = #10 then Inc(Line);
      Inc(At);
    end;
    var Place: Integer:= if AHostLine > 0 then AHostLine else Line;
    var Group: Integer:= if M.Value.StartsWith('{$') then BRACE_WORD else STAR_WORD;
    if M.Value.StartsWith('{$') or M.Value.StartsWith('(*$') then
    begin
      if M.Groups.Count <= Group + 1 then Continue;
      if MatchText(M.Groups[Group].Value, ['IF', 'ELSEIF']) then Note(M.Groups[Group + 1].Value, Place, FNames, True)
      else if MatchText(M.Groups[Group].Value, ['I', 'INCLUDE']) then Take(M.Groups[Group + 1].Value, AFile, Place);
    end
    else if M.Value = ';' then FInUses:= False
    else if SameText(M.Value, 'uses') then FInUses:= True
    else if FInUses and (AHostLine > 0) then Continue
    else if IsNameChar(M.Value[1]) then
      if AHostLine > 0 then Note(M.Value, Place, FNames)
      else if IsLeftOut(Line) then Note(M.Value, Line, FOther);
  end;
end;

function THiddenNameReader.Read: THiddenNames;
begin
  Result:= Default(THiddenNames);
  if not TFile.Exists(FHost) then Exit;
  Walk(FHost, 0);
  Result.Names := FNames.ToArray;
  Result.LeftOut:= FOther.ToArray;
  Result.Unread:= FUnread.ToArray;
end;

class function THiddenNames.OfFile(const AFile: string): THiddenNames;
begin
  var Reader: THiddenNameReader:= THiddenNameReader.Create(AFile, nil, nil);
  try
    Result:= Reader.Read;
  finally
    Reader.Free;
  end;
end;

class function THiddenNames.OfIndexed(const AStore: ISymbolStore; AFileId: Int64): THiddenNames;
begin
  var Path: string:= AStore.GetFilePath(AFileId);
  var Reader: THiddenNameReader:= THiddenNameReader.Create(Path,
    AStore.GetMetaValue(FILE_INCLUDES_META_KEY + LowerCase(Path)).Split(['|']), AStore.GetPpRegions(AFileId));
  try
    Result:= Reader.Read;
  finally
    Reader.Free;
  end;
end;

function THiddenNames.UnreadIn(AFrom, ATo: Integer): string;
begin
  for var One: TUnreadInclude in Unread do
    if InRange(One.Line, AFrom, ATo) then Exit(One.Name);
  Result:= '';
end;

function THiddenNames.Has(const AName: string; AFrom, ATo: Integer): Boolean;
begin
  for var One: THiddenName in Names do
    if InRange(One.Line, AFrom, ATo) and SameText(One.Name, AName) then Exit(True);
  Result:= False;
end;

function THiddenNames.HasInFile(const AName: string; AFrom, ATo: Integer): Boolean;
begin
  for var One: THiddenName in Names do
    if not One.InCondition and InRange(One.Line, AFrom, ATo) and SameText(One.Name, AName) then Exit(True);
  Result:= False;
end;

end.