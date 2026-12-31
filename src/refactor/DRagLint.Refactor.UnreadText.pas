unit DRagLint.Refactor.UnreadText;

// ---------------------------------------------------------------------------
// 2.16: what the index did not read, asked by name. It holds no row for the code of a branch that this build leaves out, nor for the
// statements of an include file, nor for an include file that only a left-out branch takes in. lazy-init, narrow-param and redundant-cast
// prove their edits from the rows; a name that stands in such text takes the proof away, so they ask here first and refuse.
// ---------------------------------------------------------------------------

interface

uses
  System.Generics.Collections,
  FireDAC.Comp.Client,
  DRagLint.Refactor.ChangeSignature.Family;

type
  /// <summary>Which uses of a name count.</summary>
  /// <remarks>umAny: each one. umValue: not the name of a routine header and not a call with an argument list, so a routine that is taken as
  /// a value. umDeclared: a declaration of the name (a variable, a parameter, a field, a member, a type, a constant).
  /// umUse: each one that is no declaration.</remarks>
  TUnreadMention = (umAny, umValue, umDeclared, umUse);

  /// <summary>Finds names in the text that a project index holds no rows for.</summary>
  /// <remarks>Reads files on demand and keeps them; one object for one plan. The connection must live longer. Not thread-safe.</remarks>
  TUnreadText = class
  strict private
    type
      { One source file; Code is Raw without comments and texts, line by line. }
      TSourceLines = class
        Raw, Code: TArray<string>;
        Inside: TArray<Boolean>; { the line stands in a conditional }
      end;
      TUnreadLine = record
        Place: TCsPlace;
        Code: string;
      end;
    var
      FConn: TFDConnection;
      FFiles: TObjectDictionary<string, TSourceLines>;
      FKnown: TDictionary<string, Boolean>;
      FProject: TList<TUnreadLine>;
      FWords: TObjectDictionary<string, TList<Integer>>; { lower-case word -> its lines in FProject, ascending }
      FIsLoaded: Boolean;
      FBranches: TDictionary<string, string>; { include file name -> the first conditional that takes it in }
    procedure LoadProject;
    procedure LoadBranches;
    procedure NoteWords(const pCode: string; pLine: Integer);
    function LinesOf(const pPath: string): TSourceLines;
    function CanSee(const pPath, pUnitFile: string): Boolean;
    function InIncludes(const pTexts: TArray<string>; pFirst: Integer; const pFolder, pName: string; pKind: TUnreadMention; pDepth: Integer): string;
  public
    /// <param name="pConn">The connection of the project index.</param>
    constructor Create(const pConn: TFDConnection);
    /// <summary>Frees the files that were read.</summary>
    destructor Destroy; override;
    /// <summary>Is the name at a place of a line a mention of the asked kind?</summary>
    /// <param name="pCode">One line without comments and texts.</param>
    /// <param name="pName">The bare name.</param>
    /// <param name="pKind">Which uses count.</param>
    /// <param name="pAt">1-based place of the name in the line.</param>
    /// <returns>For umUse False when the line declares the name there.</returns>
    class function IsMention(const pCode, pName: string; pKind: TUnreadMention; pAt: Integer): Boolean; static;
    /// <summary>The first use of a name in unread text anywhere in the project.</summary>
    /// <param name="pName">The bare name.</param>
    /// <param name="pKind">Which uses count.</param>
    /// <param name="pNotIn">A file whose own text does not count; '' = every file counts.</param>
    /// <param name="pUnitFile">The unit that declares the name; '' = not asked. A Pascal file that does not name this unit cannot mean the
    /// name with it and does not count; an include file counts always.</param>
    /// <returns>'' when there is none, else the name, the file, the line and why the index does not hold it.</returns>
    /// <remarks>The first call reads every Pascal file of the index.</remarks>
    function InProject(const pName: string; pKind: TUnreadMention; const pNotIn: string = ''; const pUnitFile: string = ''): string;
    /// <summary>The first use of a name in unread text within some lines of one file, the include files taken in there included.</summary>
    /// <param name="pConn">The index that holds the file: the one of the project or a library index.</param>
    /// <param name="pFileId">files.id in that index.</param>
    /// <param name="pPath">The path of the file.</param>
    /// <param name="pFirst">1-based first line.</param>
    /// <param name="pLast">1-based last line; a range that ends before it starts holds nothing.</param>
    /// <param name="pName">The bare name.</param>
    /// <param name="pKind">Which uses count.</param>
    /// <returns>'' when there is none, else a text as InProject gives it. An include file that is not found gives a text too: nobody knows
    /// what it says.</returns>
    function InRange(const pConn: TFDConnection; pFileId: Int64; const pPath: string; pFirst, pLast: Integer; const pName: string; pKind: TUnreadMention): string;
    /// <summary>The conditional that takes in an include file: a declaration in it is not there in every build.</summary>
    /// <param name="pInclude">The path of the include file.</param>
    /// <returns>'' when no indexed file takes it in within a conditional, else the file and the line.</returns>
    /// <remarks>Files are told apart by the name only. The first call reads every Pascal file of the index.</remarks>
    function BranchThatTakes(const pInclude: string): string;
  end;

implementation

uses
  System.SysUtils, System.StrUtils, System.IOUtils, System.RegularExpressions, System.Math,
  DRagLint.Core.DelphiName, DRagLint.Core.Encoding, DRagLint.Preprocess;

const
  INCLUDE_DEPTH = 8; { an include file in an include file, and so on }

{ TUnreadText }

constructor TUnreadText.Create(const pConn: TFDConnection);
begin
  inherited Create;
  FConn:= pConn;
  FFiles:= TObjectDictionary<string, TSourceLines>.Create([doOwnsValues]);
  FKnown:= TDictionary<string, Boolean>.Create;
  FProject:= TList<TUnreadLine>.Create;
  FWords:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
end;

destructor TUnreadText.Destroy;
begin
  FWords.Free;
  FProject.Free;
  FBranches.Free;
  FKnown.Free;
  FFiles.Free;
  inherited Destroy;
end;

function TUnreadText.LinesOf(const pPath: string): TSourceLines;
begin
  var Key: string:= LowerCase(pPath);
  if FFiles.TryGetValue(Key, Result) then Exit;
  Result:= TSourceLines.Create;
  FFiles.Add(Key, Result);
  if not TFile.Exists(pPath) then Exit;
  var Text: string:= ReadSourceFileText(pPath).Replace(#13#10, #10);
  Result.Raw:= Text.Split([#10]);
  Result.Code:= BlankedCode(Text).Split([#10]);
  Result.Inside:= LinesInConditionals(Result.Raw);
end;

procedure TUnreadText.NoteWords(const pCode: string; pLine: Integer);
begin
  var First: Integer:= 1;
  for var I: Integer:= 1 to Length(pCode) + 1 do
  begin
    if (I <= Length(pCode)) and IsNameChar(pCode[I]) then Continue;
    if I > First then
    begin
      var Word: string:= LowerCase(Copy(pCode, First, I - First));
      var Lines: TList<Integer>;
      if not FWords.TryGetValue(Word, Lines) then
      begin
        Lines:= TList<Integer>.Create;
        FWords.Add(Word, Lines);
      end;
      if (Lines.Count = 0) or (Lines.Last <> pLine) then Lines.Add(pLine);
    end;
    First:= I + 1;
  end;
end;

procedure TUnreadText.LoadProject;

  procedure Add(const pFile: TCsPlace; pIsInclude: Boolean; const pWhy: string);
  begin
    var Source: TSourceLines:= LinesOf(pFile.Path);
    for var L: Integer:= 0 to High(Source.Code) do
    begin
      if not (pIsInclude or Source.Inside[L]) or (Trim(Source.Code[L]) = '') then Continue;
      var Line: TUnreadLine;
      Line.Place:= pFile;
      Line.Place.Line:= L + 1;
      Line.Place.Why:= pWhy;
      Line.Code:= Source.Code[L];
      NoteWords(Line.Code, FProject.Add(Line));
    end;
    FFiles.Remove(LowerCase(pFile.Path)); { a large project: only the lines are kept }
  end;

begin
  if FIsLoaded then Exit;
  FIsLoaded:= True;
  for var Source: TCsPlace in IndexedSources(FConn) do
  begin
    var IsInclude: Boolean:= SameText(ExtractFileExt(Source.Path), INCLUDE_EXT);
    Add(Source, IsInclude, if IsInclude then WHY_IN_INCLUDE else WHY_IN_BRANCH);
  end;
  for var Source: TCsPlace in LeftOutIncludes(FConn) do
  begin
    var Taken: TCsPlace:= Source;
    Taken.FileId:= 0; { no rows of its own }
    Add(Taken, True, WHY_IN_LEFT_OUT);
  end;
end;

{ Does the name at pAt (1-based) of a line count? }
class function TUnreadText.IsMention(const pCode, pName: string; pKind: TUnreadMention; pAt: Integer): Boolean;
begin
  if pKind = umAny then Exit(True);
  var Before: string:= Copy(pCode, 1, pAt - 1).TrimRight(['&']);
  var Behind: string:= Copy(pCode, pAt + Length(pName), MaxInt).TrimLeft;
  var IsHeader: Boolean:= TNameRegEx.IsMatch(Before, '\b(?:procedure|function|constructor|destructor|property)\s+(?:\w+\s*\.\s*)*$', [roIgnoreCase]);
  if pKind = umValue then Exit(not IsHeader and not Behind.StartsWith('('));
  var IsTyped: Boolean:= not Before.TrimRight.EndsWith('.') and TNameRegEx.IsMatch(Behind, '^(?:,\s*&?\w+\s*)*:(?!=)');
  var IsDefined: Boolean:= (Before.Trim = '') and TNameRegEx.IsMatch(Behind, '^(?:<[^>]*>\s*)?=');
  var IsDeclared: Boolean:= IsHeader or IsTyped or IsDefined or TNameRegEx.IsMatch(Before, '\b(?:type|const|var)\s+$', [roIgnoreCase]);
  Result:= IsDeclared = (pKind = umDeclared);
end;

{ Can this file see what the unit declares? }
function TUnreadText.CanSee(const pPath, pUnitFile: string): Boolean;
begin
  if (pUnitFile = '') or SameText(pPath, pUnitFile) or SameText(ExtractFileExt(pPath), INCLUDE_EXT) then Exit(True);
  var UnitName: string:= TPath.GetFileNameWithoutExtension(pUnitFile);
  UnitName:= UnitName.Substring(UnitName.LastIndexOf('.') + 1); { a namespace may be left out }
  Result:= TNameRegEx.IsMatch(string.Join(#10, LinesOf(pPath).Code), '(?<!\w)' + TNameRegEx.Escape(UnitName) + '(?!\w)', [roIgnoreCase]);
end;

function TUnreadText.InProject(const pName: string; pKind: TUnreadMention; const pNotIn, pUnitFile: string): string;
begin
  Result:= '';
  LoadProject;
  var Lines: TList<Integer>;
  if not FWords.TryGetValue(LowerCase(pName), Lines) then Exit;
  var Word: TNameRegEx:= TNameRegEx.Create('(?<!\w)' + TNameRegEx.Escape(pName) + '(?!\w)', [roIgnoreCase]);
  var KnownOf: Int64:= -1;
  for var At: Integer in Lines do
  begin
    var Line: TUnreadLine:= FProject[At];
    if (pNotIn <> '') and SameText(Line.Place.Path, pNotIn) then Continue;
    for var Hit: TMatch in Word.Matches(Line.Code) do
    begin
      if not IsMention(Line.Code, pName, pKind, Hit.Index) then Continue;
      if Line.Place.FileId <> KnownOf then LoadKnownPlaces(FConn, Line.Place.FileId, pName, FKnown);
      KnownOf:= Line.Place.FileId;
      if not FKnown.ContainsKey(IntToStr(Line.Place.Line)) and not FKnown.ContainsKey(Format('%d:%d', [Line.Place.Line, Hit.Index])) and
        CanSee(Line.Place.Path, pUnitFile) then
        Exit(Format('%s at %s:%d %s', [pName, ExtractFileName(Line.Place.Path), Line.Place.Line, Line.Place.Why]));
    end;
  end;
end;

{ The include files that some lines take in, and what those take in. pFirst: the number of the first line, for a message. }
function TUnreadText.InIncludes(const pTexts: TArray<string>; pFirst: Integer; const pFolder, pName: string; pKind: TUnreadMention; pDepth: Integer): string;
begin
  Result:= '';
  for var Taken: TPair<Integer, string> in IncludesIn(string.Join(#10, pTexts)) do
  begin
    var Name: string:= Taken.Value.Replace('/', '\');
    if ExtractFileExt(Name) = '' then Name:= Name + '.pas';
    var Path: string:= PPResolveInclude(Name, pFolder, True, nil);
    if Path = '' then Exit(Format('the include file %s of line %d is not found, so nobody knows whether it names %s', [Name, pFirst + Taken.Key - 1, pName]));
    var Source: TSourceLines:= LinesOf(Path);
    for var L: Integer:= 0 to High(Source.Code) do
      for var Hit: TMatch in TNameRegEx.Matches(Source.Code[L], '(?<!\w)' + TNameRegEx.Escape(pName) + '(?!\w)', [roIgnoreCase]) do
        if IsMention(Source.Code[L], pName, pKind, Hit.Index) then Exit(Format('%s at %s:%d %s', [pName, ExtractFileName(Path), L + 1, WHY_IN_INCLUDE]));
    if pDepth < INCLUDE_DEPTH then Result:= InIncludes(Source.Raw, 1, ExtractFilePath(Path), pName, pKind, pDepth + 1);
    if Result <> '' then Exit;
  end;
end;

function TUnreadText.InRange(const pConn: TFDConnection; pFileId: Int64; const pPath: string; pFirst, pLast: Integer; const pName: string;
  pKind: TUnreadMention): string;
begin
  Result:= '';
  var Source: TSourceLines:= LinesOf(pPath);
  var First: Integer:= Max(pFirst, 1);
  var Last: Integer:= Min(pLast, Length(Source.Code));
  if Last < First then Exit;
  var IsKnownRead: Boolean:= False;
  for var L: Integer:= First to Last do
  begin
    if not Source.Inside[L - 1] then Continue;
    for var Hit: TMatch in TNameRegEx.Matches(Source.Code[L - 1], '(?<!\w)' + TNameRegEx.Escape(pName) + '(?!\w)', [roIgnoreCase]) do
    begin
      if not IsMention(Source.Code[L - 1], pName, pKind, Hit.Index) then Continue;
      if not IsKnownRead then LoadKnownPlaces(pConn, pFileId, pName, FKnown);
      IsKnownRead:= True;
      if not FKnown.ContainsKey(IntToStr(L)) and not FKnown.ContainsKey(Format('%d:%d', [L, Hit.Index])) then
        Exit(Format('%s at %s:%d %s', [pName, ExtractFileName(pPath), L, WHY_IN_BRANCH]));
    end;
  end;
  Result:= InIncludes(Copy(Source.Raw, First - 1, Last - First + 1), First, ExtractFilePath(pPath), pName, pKind, 1);
end;

procedure TUnreadText.LoadBranches;
begin
  FBranches:= TDictionary<string, string>.Create;
  for var Host: TCsPlace in IndexedSources(FConn) do
  begin
    var Raw: string:= ReadSourceFileText(Host.Path).Replace(#13#10, #10);
    if not (ContainsText(Raw, '$I ') or ContainsText(Raw, '$INCLUDE')) then Continue;
    var Inside: TArray<Boolean>:= LinesInConditionals(Raw.Split([#10]));
    for var Taken: TPair<Integer, string> in IncludesIn(Raw) do
      if Inside[Taken.Key - 1] then
        FBranches.TryAdd(LowerCase(ExtractFileName(Taken.Value.Replace('/', '\'))), Format('%s:%d', [ExtractFileName(Host.Path), Taken.Key]));
  end;
end;

function TUnreadText.BranchThatTakes(const pInclude: string): string;
begin
  if FBranches = nil then LoadBranches;
  if not FBranches.TryGetValue(LowerCase(ExtractFileName(pInclude)), Result) then Result:= '';
end;

end.