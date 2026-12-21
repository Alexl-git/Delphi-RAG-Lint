unit DRagLint.Graph.Obsidian;

// ---------------------------------------------------------------------------
// graph --format obsidian --output <dir>: the unit graph as a Markdown vault,
// one note per unit with [[wikilinks]] for the units it uses and the units
// that use it. Output only: nothing is read back, nothing outside the folder
// is touched.
// ---------------------------------------------------------------------------

interface

uses
  System.Generics.Collections,
  FireDAC.Comp.Client;

type
  /// <summary>Collects the unit edges of `drag-lint graph` and writes them as an Obsidian vault.</summary>
  /// <remarks>Not thread-safe. The same edges, communities and index give the same bytes: units and links are sorted by ordinal name compare, files are written as UTF-8 without a BOM with LF line ends.
  /// Only units that take part in an edge get a note, so the number of [[links]] in the "Uses" sections equals the number of edges of `graph --format json`.</remarks>
  TObsidianVault = class
  strict private
    type
      TUnitInfo = record
        Path: string;
        FileId: Integer;
      end;
    var
      FUnits: TDictionary<string, TUnitInfo>;
      FUses: TDictionary<string, TList<string>>;
      FUsedBy: TDictionary<string, TList<string>>;
      FCommunities: TDictionary<string, Integer>;
    procedure Remember(const pUnit, pPath: string; pFileId: Integer);
    function CommunityOf(const pUnit: string): Integer;
    function NoteText(const pUnit: string; pQuery: TFDQuery): string;
    function RootIndexText(pCommunities: TList<Integer>; pLoose: TList<string>): string;
  public
    /// <summary>Constructor: creates an empty vault.</summary>
    constructor Create;
    /// <summary>Frees the vault; the community map set by Communities stays with its owner.</summary>
    destructor Destroy; override;
    /// <summary>The refusal text for an output folder that must not be written, '' when it may be.</summary>
    /// <param name="pDir">The --output folder; may be missing (it is created).</param>
    /// <param name="pForce">True with --force: a folder that already holds files is written into.</param>
    /// <returns>A message naming the folder, or ''.</returns>
    class function OutputFault(const pDir: string; pForce: Boolean): string;
    /// <summary>Adds one edge: pFromUnit refers to pToUnit.</summary>
    /// <param name="pFromUnit">Unit name of the referring file.</param>
    /// <param name="pFromPath">Path of the referring file (folder and tie-break for equal unit names).</param>
    /// <param name="pFromId">files.id of the referring file.</param>
    /// <param name="pToUnit">Unit name of the defining file.</param>
    /// <param name="pToPath">Path of the defining file.</param>
    /// <param name="pToId">files.id of the defining file.</param>
    procedure AddEdge(const pFromUnit, pFromPath: string; pFromId: Integer; const pToUnit, pToPath: string; pToId: Integer);
    /// <summary>Writes the notes, one index.md and one community note per community into pDir.</summary>
    /// <param name="pDir">Output folder; created when missing. Call OutputFault first.</param>
    /// <param name="pConn">An open read-only connection to the index, for the classes and the summary of each unit.</param>
    /// <returns>The number of unit notes written.</returns>
    /// <exception cref="EInOutError">Raised when a file cannot be written.</exception>
    function WriteTo(const pDir: string; pConn: TFDConnection): Integer;  // dl:ok doc-drift@896c -- REVIEWED 2026-12-21 v210 INTLINT: the EInOutError comes from TFile.WriteAllText inside the note writers; the check does not follow the RTL call
    /// <summary>Number of [[links]] in the "Uses" sections, i.e. the number of distinct unit edges.</summary>
    /// <returns>The link count; 0 before WriteTo.</returns>
    function LinkCount: Integer;
    /// <summary>Lower-case unit name to community id (-1 or absent = none); not owned. Nil = no community tags.</summary>
    property Communities: TDictionary<string, Integer> read FCommunities write FCommunities;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.StrUtils, System.Generics.Defaults;

const
  INDEX_FILE = 'index.md';
  COMMUNITY_DIR = '_communities';
  NO_COMMUNITY = -1;

{ A name safe as a file name and as a wikilink target on every platform. }
function SafeName(const pName: string): string;
begin
  Result:= pName;
  for var i: Integer:= 1 to Length(Result) do
    if CharInSet(Result[i], ['<', '>', ':', '"', '/', '\', '|', '?', '*', '[', ']', '#', '^']) or (Result[i] < ' ') then Result[i]:= '_';
  { v210 TAILS21B (G08): a unit named `index` wrote index.md and the root index then overwrote its note; a Windows
    device name (con, nul, com1 ...) is no file name at all. Both get a trailing underscore, in the file and the links. }
  if SameText(Result, 'index') or (Result <> '') and MatchText(Result.Split(['.'])[0], ['con', 'prn', 'aux', 'nul', 'com1', 'com2', 'com3', 'com4', 'com5',
    'com6', 'com7', 'com8', 'com9', 'lpt1', 'lpt2', 'lpt3', 'lpt4', 'lpt5', 'lpt6', 'lpt7', 'lpt8', 'lpt9']) then
    Result:= Result + '_';
end;

{ One line of text: runs of white space become one blank. }
function OneLine(const pText: string): string;
begin
  Result:= Trim(pText.Replace(#13, ' ').Replace(#10, ' ').Replace(#9, ' '));
  while Result.Contains('  ') do Result:= Result.Replace('  ', ' ');
end;

function SortedKeys(pMap: TDictionary<string, TList<string>>; const pKey: string): TArray<string>;
begin
  var List: TList<string>;
  if pMap.TryGetValue(pKey, List) then
  begin
    Result:= List.ToArray;
    TArray.Sort<string>(Result, TComparer<string>.Construct(function(const pA, pB: string): Integer begin Result:= CompareStr(pA, pB); end));
  end
  else Result:= nil;
end;

constructor TObsidianVault.Create;
begin
  inherited Create;
  FUnits:= TDictionary<string, TUnitInfo>.Create;
  FUses:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  FUsedBy:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
end;

destructor TObsidianVault.Destroy;
begin
  FUsedBy.Free;
  FUses.Free;
  FUnits.Free;
  inherited Destroy;
end;

class function TObsidianVault.OutputFault(const pDir: string; pForce: Boolean): string;
begin
  Result:= '';
  if TFile.Exists(pDir) then Result:= 'obsidian: --output "' + pDir + '" is a file; give a folder'
  else if (not pForce) and TDirectory.Exists(pDir) and
    (Length(TDirectory.GetFileSystemEntries(pDir)) > 0) then
    Result:= 'obsidian: --output folder "' + pDir + '" is not empty; use an empty or new folder, or --force to write into it';
end;

procedure TObsidianVault.Remember(const pUnit, pPath: string; pFileId: Integer);
begin
  var Known: TUnitInfo;
  if (not FUnits.TryGetValue(pUnit, Known)) or (CompareStr(pPath, Known.Path) < 0) then
  begin
    Known.Path:= pPath;
    Known.FileId:= pFileId;
    FUnits.AddOrSetValue(pUnit, Known);
  end;
end;

procedure Link(pMap: TDictionary<string, TList<string>>; const pFrom, pTo: string);
begin
  var List: TList<string>;
  if not pMap.TryGetValue(pFrom, List) then
  begin
    List:= TList<string>.Create;
    pMap.Add(pFrom, List);
  end;
  if not List.Contains(pTo) then List.Add(pTo);
end;

procedure TObsidianVault.AddEdge(const pFromUnit, pFromPath: string; pFromId: Integer; const pToUnit, pToPath: string; pToId: Integer);
begin
  Remember(pFromUnit, pFromPath, pFromId);
  Remember(pToUnit, pToPath, pToId);
  Link(FUses, pFromUnit, pToUnit);
  Link(FUsedBy, pToUnit, pFromUnit);
end;

function TObsidianVault.LinkCount: Integer;
begin
  Result:= 0;
  for var List: TList<string> in FUses.Values do Inc(Result, List.Count);
end;

function TObsidianVault.CommunityOf(const pUnit: string): Integer;
begin
  Result:= NO_COMMUNITY;
  if FCommunities = nil then Exit;
  { v210 TAILS21B (G02): the note's own file first -- two units of one name in two folders are two keys of the map }
  var Known: TUnitInfo;
  if FUnits.TryGetValue(pUnit, Known) and (Known.Path <> '') and FCommunities.TryGetValue(Known.Path.ToLowerInvariant, Result) then Exit;
  if not FCommunities.TryGetValue(pUnit.ToLowerInvariant, Result) then Result:= NO_COMMUNITY;
end;

function TObsidianVault.NoteText(const pUnit: string; pQuery: TFDQuery): string;
begin
  var Info: TUnitInfo;
  if not FUnits.TryGetValue(pUnit, Info) then Exit('');
  var UsesList: TArray<string>:= SortedKeys(FUses, pUnit);
  var UsedBy: TArray<string>:= SortedKeys(FUsedBy, pUnit);
  var Community: Integer:= CommunityOf(pUnit);
  var Folder: string:= ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFilePath(Info.Path)));
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    Text.Append('---'#10).Append('unit: ').Append(pUnit).Append(#10).Append('folder: "').Append(Folder.Replace('"', '''')).Append('"'#10);
    Text.Append('community: ').Append(Community).Append(#10);
    Text.Append('fan_in: ').Append(Length(UsedBy)).Append(#10).Append('fan_out: ').Append(Length(UsesList)).Append(#10);
    if Community >= 0 then Text.Append('tags:'#10'  - community-').Append(Community).Append(#10);
    Text.Append('---'#10#10).Append('# ').Append(pUnit).Append(#10#10);

    pQuery.SQL.Text:= 'SELECT d.summary AS summary FROM symbols s JOIN symbol_docs d ON d.symbol_id = s.id ' +
      'WHERE s.file_id = :f AND s.kind = ''unit'' AND d.summary IS NOT NULL ORDER BY s.id LIMIT 1';
    pQuery.ParamByName('f').AsInteger:= Info.FileId;
    pQuery.Open;
    try
      if (not pQuery.Eof) and (OneLine(pQuery.Fields[0].AsString) <> '') then Text.Append(OneLine(pQuery.Fields[0].AsString)).Append(#10#10);
    finally
      pQuery.Close;
    end;

    Text.Append('## Uses'#10#10);
    for var Name: string in UsesList do Text.Append('- [[').Append(SafeName(Name)).Append(']]'#10);
    if Length(UsesList) = 0 then Text.Append('_none_'#10);
    Text.Append(#10'## Used by'#10#10);
    for var Name: string in UsedBy do Text.Append('- [[').Append(SafeName(Name)).Append(']]'#10);
    if Length(UsedBy) = 0 then Text.Append('_none_'#10);

    pQuery.SQL.Text:= 'SELECT s.name AS name, d.summary AS summary FROM symbols s LEFT JOIN symbol_docs d ON d.symbol_id = s.id ' +
      'WHERE s.file_id = :f AND s.kind IN (''class'', ''interface'', ''record'') ORDER BY s.name, s.id';
    pQuery.ParamByName('f').AsInteger:= Info.FileId;
    pQuery.Open;
    try
      if not pQuery.Eof then Text.Append(#10'## Classes'#10#10);
      while not pQuery.Eof do
      begin
        var Summary: string:= OneLine(pQuery.Fields[1].AsString);
        Text.Append('- `').Append(pQuery.Fields[0].AsString).Append('`').Append(if Summary = '' then '' else ' -- ' + Summary).Append(#10);
        pQuery.Next;
      end;
    finally
      pQuery.Close;
    end;
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function CommunityIndexText(pCommunity: Integer; pUnits: TList<string>): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    Text.Append('---'#10'tags:'#10'  - community-').Append(pCommunity).Append(#10'---'#10#10);
    Text.Append('# Community ').Append(pCommunity).Append(#10#10).Append(pUnits.Count).Append(' units'#10#10);
    for var Name: string in pUnits do Text.Append('- [[').Append(SafeName(Name)).Append(']]'#10);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function TObsidianVault.RootIndexText(pCommunities: TList<Integer>; pLoose: TList<string>): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    Text.Append('# Unit graph'#10#10).Append(FUnits.Count).Append(' units, ').Append(LinkCount).Append(' uses links'#10#10);
    if pCommunities.Count > 0 then Text.Append('## Communities'#10#10);
    for var Id: Integer in pCommunities do Text.Append('- [[').Append(COMMUNITY_DIR).Append('/community-').Append(Id).Append('|Community ').Append(Id).Append(']]'#10);
    if pLoose.Count > 0 then Text.Append(#10'## Units without a community'#10#10);
    for var Name: string in pLoose do Text.Append('- [[').Append(SafeName(Name)).Append(']]'#10);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function TObsidianVault.WriteTo(const pDir: string; pConn: TFDConnection): Integer;
const
  FIRST_COMMUNITY_DIR_NOTE = 'community-';
begin
  var Names: TArray<string>:= FUnits.Keys.ToArray;
  TArray.Sort<string>(Names, TComparer<string>.Construct(function(const pA, pB: string): Integer begin Result:= CompareStr(pA, pB); end));
  var Utf8: TEncoding:= TUTF8Encoding.Create(False);
  var Query: TFDQuery:= TFDQuery.Create(nil);
  var ByCommunity: TObjectDictionary<Integer, TList<string>>:= TObjectDictionary<Integer, TList<string>>.Create([doOwnsValues]);
  var Loose: TList<string>:= TList<string>.Create;
  var Ids: TList<Integer>:= TList<Integer>.Create;
  try
    Query.Connection:= pConn;
    TDirectory.CreateDirectory(pDir);
    Result:= 0;
    for var Name: string in Names do
    begin
      TFile.WriteAllText(TPath.Combine(pDir, SafeName(Name) + '.md'), NoteText(Name, Query), Utf8);
      Inc(Result);
      var Community: Integer:= CommunityOf(Name);
      if Community < 0 then Loose.Add(Name)
      else
      begin
        var Members: TList<string>;
        if not ByCommunity.TryGetValue(Community, Members) then
        begin
          Members:= TList<string>.Create;
          ByCommunity.Add(Community, Members);
        end;
        Members.Add(Name);
      end;
    end;
    Ids.AddRange(ByCommunity.Keys);
    Ids.Sort;
    if Ids.Count > 0 then TDirectory.CreateDirectory(TPath.Combine(pDir, COMMUNITY_DIR));
    for var Id: Integer in Ids do
      TFile.WriteAllText(TPath.Combine(TPath.Combine(pDir, COMMUNITY_DIR), FIRST_COMMUNITY_DIR_NOTE + IntToStr(Id) + '.md'),
        CommunityIndexText(Id, ByCommunity[Id]), Utf8);
    TFile.WriteAllText(TPath.Combine(pDir, INDEX_FILE), RootIndexText(Ids, Loose), Utf8);
  finally
    Ids.Free;
    Loose.Free;
    ByCommunity.Free;
    Query.Free;
    Utf8.Free;
  end;
end;

end.
