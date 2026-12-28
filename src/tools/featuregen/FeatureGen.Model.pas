unit FeatureGen.Model;

{ The feature registry read model: features\entries\*.json, groups.json and
  teams.json. Field set mirrors entry.schema.json; an absent optional field
  reads '' (0 for HomeOrder, empty array for lists). }

interface

uses
  System.SysUtils
  ;

type
  /// <summary>One flag of a cli surface (schema v2 flags[]).</summary>
  TFlag = record
    Name: string;
    Arg: string;
    Summary: string;
    /// <summary>The flag's default value; '' when none.</summary>
    DefaultValue: string;
  end;

  /// <summary>One "I want to ..." question of an entry (schema v2 questions[]).</summary>
  TQuestion = record
    Ask: string;
    Command: string;
  end;

  /// <summary>One entry surface (a cli verb, a menu path, a shortcut ...).</summary>
  /// <remarks>Only the members of this surface's Kind are filled; the rest read ''. Args is the JSON text of a non-string value.</remarks>
  TSurface = record
    Kind: string;
    Verb: string;
    Sub: string;
    Example: string;
    Path: string;
    Host: string;
    Caption: string;
    Keys: string;
    Name: string;
    Method: string;
    Tool: string;
    Args: string;
    Menu: string;
    Doc: string;
    /// <summary>cli: synopsis line (schema v2); '' when absent.</summary>
    Usage: string;
    /// <summary>cli: every flag the verb accepts (schema v2).</summary>
    Flags: TArray<TFlag>;
    /// <summary>cli: position of this surface's block in the --help verb reference (1-based, fractions allowed: 2.5 sorts between 2 and 3); 0 when it has none (P7).</summary>
    HelpOrder: Double;
    /// <summary>cli: the verbatim --help lines of this surface's block, first line (the usage line, original spacing) included (P7).</summary>
    Help: TArray<string>;
    /// <summary>ide-menu / ide-context / ide-about / tool-window: click-by-click steps (schema v2).</summary>
    Steps: TArray<string>;
  end;

  /// <summary>One example row of an entry.</summary>
  TExample = record
    Kind: string;
    Text: string;
    Path: string;
    Note: string;
  end;

  /// <summary>One group or team row (groups.json / teams.json).</summary>
  TNamedRow = record
    Id: string;
    Title: string;
    Order: Integer;
    Summary: string;
  end;

  /// <summary>The verbose help of an entry (help{}, FEATHELP24).</summary>
  /// <remarks>What / When / Example are required on every shipped, experimental or internal hand entry; Flags when a cli surface lists flags. Any text may hold {{shot:n}} markers, and {{questions}} for the ids of all report questions.</remarks>
  THelp = record
    /// <summary>What the feature does, naming its command (cli verb, menu path, MCP tool ...).</summary>
    What: string;
    /// <summary>When to reach for it (the situation, not the title).</summary>
    When: string;
    /// <summary>One worked example: a command line or the clicks, and what comes back.</summary>
    Example: string;
    /// <summary>The flags that matter in practice; '' when the feature has none.</summary>
    Flags: string;
    /// <summary>Further paragraphs, in order.</summary>
    More: TArray<string>;
  end;

  /// <summary>One declared screenshot of an entry (shots[], FEATHELP24).</summary>
  /// <remarks>The file is features\shots\FEATURE_&lt;id&gt;_SHOT&lt;n&gt;.png|svg|jpg (git-ignored); {{shot:n}} in help places it.</remarks>
  TShot = record
    N: Integer;
    Caption: string;
    Alt: string;
  end;

  /// <summary>One registry entry.</summary>
  TFeatureEntry = record
    Id: string;
    Title: string;
    Group: string;
    /// <summary>Title of Group from groups.json; '' when the group is unknown.</summary>
    GroupTitle: string;
    Owner: string;
    Status: string;
    Since: string;
    Summary: string;
    Intro: string;
    WikiPage: string;
    Audience: string;
    Notes: string;
    /// <summary>Review record for an entry with no IDE surface: cli-only, repo-tooling or standalone-app; empty = not reviewed.</summary>
    Access: string;
    /// <summary>True when the entry sets noFlags: true, declaring that its cli verb genuinely takes no flags; the audit then skips no-flags.</summary>
    NoFlags: Boolean;
    SupersededBy: string;
    RemovedIn: string;
    Family: string;
    LastVerifiedDate: string;
    LastVerifiedBy: string;
    LastVerifiedBuild: string;
    /// <summary>helpContext (schema v2); defaults to Id when absent.</summary>
    HelpContext: string;
    /// <summary>verified.* (schema v2, tool-written); '' when absent.</summary>
    VerifiedDate: string;
    VerifiedBy: string;
    VerifiedBuild: string;
    VerifiedSurfaceHash: string;
    /// <summary>0 when absent.</summary>
    HomeOrder: Integer;
    Surfaces: TArray<TSurface>;
    Requires: TArray<string>;
    Aliases: TArray<string>;
    Related: TArray<string>;
    Tests: TArray<string>;
    Examples: TArray<TExample>;
    Pitfalls: TArray<string>;
    Questions: TArray<TQuestion>;
    /// <summary>help{}; every member '' when absent.</summary>
    Help: THelp;
    /// <summary>shots[] in file order.</summary>
    Shots: TArray<TShot>;
  end;

  /// <summary>One row of features\flag-aliases.json: a canonical CLI flag and its other spellings (docs\CLI-FLAG-ALIASES.md).</summary>
  /// <remarks>An alias is accepted wherever its canonical flag is and means exactly the same. --help prints the canonical spelling on verb lines and every alias once, in its "Flag aliases:" section.</remarks>
  TFlagAlias = record
    Canonical: string;
    Aliases: TArray<string>;
    Reason: string;
  end;

  /// <summary>The loaded registry of one repo (or fixture) root.</summary>
  TRegistry = class
  strict private
    FFlagAliases: TArray<TFlagAlias>;
    FEntries: TArray<TFeatureEntry>;
    FGroups: TArray<TNamedRow>;
    FTeams: TArray<TNamedRow>;
    FRoot: string;
  public
    /// <summary>Loads features\entries\*.json, features\groups.json and features\teams.json under pRepo, replacing any earlier load.</summary>
    /// <param name="pRepo">Root holding a features folder.</param>
    /// <exception cref="EFeatureJson">A file is missing or malformed (message names the file).</exception>
    procedure Load(const pRepo: string);
    /// <summary>Entries sorted ordinal by Id.</summary>
    property Entries: TArray<TFeatureEntry> read FEntries;
    /// <summary>Groups in groups.json order.</summary>
    property Groups: TArray<TNamedRow> read FGroups;
    /// <summary>Teams in teams.json order.</summary>
    property Teams: TArray<TNamedRow> read FTeams;
    /// <summary>The root given to the last Load ('' before any load); the registry checks read the raw files under it.</summary>
    property Root: string read FRoot;
    /// <summary>Rows of features\flag-aliases.json in file order; empty when the file is absent.</summary>
    property FlagAliases: TArray<TFlagAlias> read FFlagAliases;
  end;

const
  /// <summary>Registry-relative path of the flag alias table.</summary>
  FLAG_ALIASES_PATH = 'features\flag-aliases.json';
  /// <summary>Repo-relative folder of the screenshots (git-ignored; FEATHELP24).</summary>
  SHOTS_DIR = 'features\shots';

/// <summary>The file name a screenshot of an entry must have, without extension: FEATURE_&lt;id&gt;_SHOT&lt;n&gt;.</summary>
/// <param name="pId">Entry id, as registered.</param>
/// <param name="pN">Shot number, 1-based.</param>
/// <returns>The stem, e.g. FEATURE_outline_SHOT1.</returns>
function ShotStem(const pId: string; pN: Integer): string;

/// <summary>Finds the file of one screenshot under pRepo\features\shots.</summary>
/// <param name="pRepo">Repo root.</param>
/// <param name="pId">Entry id.</param>
/// <param name="pN">Shot number.</param>
/// <returns>The file name (no folder) of the first of .png, .svg, .jpg that exists; '' when none does.</returns>
function FindShotFile(const pRepo, pId: string; pN: Integer): string;

/// <summary>The shot numbers that {{shot:n}} markers place in a text, in order of appearance.</summary>
/// <param name="pText">Any help text.</param>
/// <returns>One n per marker (repeats kept); empty when there is none.</returns>
function ShotMarkers(const pText: string): TArray<Integer>;

/// <summary>Every help text of an entry in render order: what, when, example, flags, more[].</summary>
/// <param name="pHelp">The help record.</param>
/// <returns>The non-empty texts.</returns>
function HelpTexts(const pHelp: THelp): TArray<string>;

/// <summary>Reads the flag alias table under pRepo.</summary>
/// <param name="pRepo">Root holding a features folder.</param>
/// <returns>The rows in file order; an empty array when features\flag-aliases.json does not exist (a fixture without one).</returns>
/// <exception cref="EFeatureJson">The file exists but is malformed (message names the file).</exception>
function LoadFlagAliases(const pRepo: string): TArray<TFlagAlias>;

implementation

uses
  System.Classes
  , System.IOUtils
  , System.JSON
  , System.Generics.Collections
  , System.Generics.Defaults
  , System.RegularExpressions
  , FeatureGen.Json
  ;

function ShotStem(const pId: string; pN: Integer): string;
begin
  Result := 'FEATURE_' + pId + '_SHOT' + IntToStr(pN);
end;

function FindShotFile(const pRepo, pId: string; pN: Integer): string;
var
  lExt: string;
begin
  for lExt in ['.png', '.svg', '.jpg'] do
    if TFile.Exists(TPath.Combine(TPath.Combine(pRepo, SHOTS_DIR), ShotStem(pId, pN) + lExt)) then
      Exit(ShotStem(pId, pN) + lExt);
  Result := '';
end;

function ShotMarkers(const pText: string): TArray<Integer>;
var
  lM: TMatch;
begin
  Result := nil;
  for lM in TRegEx.Matches(pText, '\{\{shot:(\d+)\}\}') do
    Result := Result + [StrToIntDef(lM.Groups[1].Value, 0)];
end;

function HelpTexts(const pHelp: THelp): TArray<string>;
var
  lS: string;
  lAll: TArray<string>;
begin
  Result := nil;
  lAll := [pHelp.What, pHelp.When, pHelp.Example, pHelp.Flags];
  lAll := lAll + pHelp.More;
  for lS in lAll do
    if lS <> '' then
      Result := Result + [lS];
end;

function StrList(pObj: TJSONValue; const pName: string): TArray<string>;
var
  lV: TJSONValue;
  i: Integer;
begin
  SetLength(Result, 0);
  if pObj is not TJSONObject then
    Exit;
  lV := TJSONObject(pObj).GetValue(pName);
  if lV is not TJSONArray then
    Exit;
  SetLength(Result, TJSONArray(lV).Count);
  for i := 0 to TJSONArray(lV).Count - 1 do
    Result[i] := TJSONArray(lV).Items[i].Value;
end;

function ObjList(pObj: TJSONValue; const pName: string): TArray<TJSONValue>;
var
  lV: TJSONValue;
  i: Integer;
begin
  SetLength(Result, 0);
  if pObj is not TJSONObject then
    Exit;
  lV := TJSONObject(pObj).GetValue(pName);
  if lV is not TJSONArray then
    Exit;
  SetLength(Result, TJSONArray(lV).Count);
  for i := 0 to TJSONArray(lV).Count - 1 do
    Result[i] := TJSONArray(lV).Items[i];
end;

function ArgsText(pObj: TJSONValue): string;
var
  lV: TJSONValue;
begin
  Result := '';
  if pObj is not TJSONObject then
    Exit;
  lV := TJSONObject(pObj).GetValue('args');
  if lV is TJSONString then
    Result := TJSONString(lV).Value
  else if lV <> nil then
    Result := lV.ToString;
end;

function ToSurface(pObj: TJSONValue): TSurface;
var
  lItems: TArray<TJSONValue>;
  i: Integer;
begin
  Result.Kind := Prop(pObj, 'type');
  Result.Verb := Prop(pObj, 'verb');
  Result.Sub := Prop(pObj, 'sub');
  Result.Example := Prop(pObj, 'example');
  Result.Path := Prop(pObj, 'path');
  Result.Host := Prop(pObj, 'host');
  Result.Caption := Prop(pObj, 'caption');
  Result.Keys := Prop(pObj, 'keys');
  Result.Name := Prop(pObj, 'name');
  Result.Method := Prop(pObj, 'method');
  Result.Tool := Prop(pObj, 'tool');
  Result.Args := ArgsText(pObj);
  Result.Menu := Prop(pObj, 'menu');
  Result.Doc := Prop(pObj, 'doc');
  Result.Usage := Prop(pObj, 'usage');
  Result.Steps := StrList(pObj, 'steps');
  Result.Help := StrList(pObj, 'help');
  Result.HelpOrder := StrToFloatDef(Prop(pObj, 'helpOrder'), 0, TFormatSettings.Invariant); { C24 #8: was StrToIntDef, which read 2.5 as 0 and dropped the block }
  lItems := ObjList(pObj, 'flags');
  SetLength(Result.Flags, Length(lItems));
  for i := 0 to High(lItems) do
  begin
    Result.Flags[i].Name := Prop(lItems[i], 'name');
    Result.Flags[i].Arg := Prop(lItems[i], 'arg');
    Result.Flags[i].Summary := Prop(lItems[i], 'summary');
    Result.Flags[i].DefaultValue := Prop(lItems[i], 'default');
  end;
end;

function ToEntry(pObj: TJSONValue): TFeatureEntry;
var
  lLv, lVer, lHelp: TJSONValue;
  lItems: TArray<TJSONValue>;
  i: Integer;
begin
  Result := Default(TFeatureEntry);
  Result.Id := Prop(pObj, 'id');
  Result.Title := Prop(pObj, 'title');
  Result.Group := Prop(pObj, 'group');
  Result.Owner := Prop(pObj, 'owner');
  Result.Status := Prop(pObj, 'status');
  Result.Since := Prop(pObj, 'since');
  Result.Summary := Prop(pObj, 'summary');
  Result.Intro := Prop(pObj, 'intro');
  Result.WikiPage := Prop(pObj, 'wikiPage');
  Result.Audience := Prop(pObj, 'audience');
  Result.Notes := Prop(pObj, 'notes');
  Result.Access := Prop(pObj, 'access');
  Result.NoFlags := SameText(Prop(pObj, 'noFlags'), 'true');
  Result.SupersededBy := Prop(pObj, 'supersededBy');
  Result.RemovedIn := Prop(pObj, 'removedIn');
  Result.Family := Prop(pObj, 'family');
  Result.HomeOrder := StrToIntDef(Prop(pObj, 'homeOrder'), 0);
  lLv := TJSONObject(pObj).GetValue('lastVerified');
  Result.LastVerifiedDate := Prop(lLv, 'date');
  Result.LastVerifiedBy := Prop(lLv, 'by');
  Result.LastVerifiedBuild := Prop(lLv, 'build');
  Result.HelpContext := Prop(pObj, 'helpContext');
  if Result.HelpContext = '' then
    Result.HelpContext := Result.Id;
  lVer := TJSONObject(pObj).GetValue('verified');
  Result.VerifiedDate := Prop(lVer, 'date');
  Result.VerifiedBy := Prop(lVer, 'by');
  Result.VerifiedBuild := Prop(lVer, 'build');
  Result.VerifiedSurfaceHash := Prop(lVer, 'surfaceHash');
  Result.Pitfalls := StrList(pObj, 'pitfalls');
  lItems := ObjList(pObj, 'questions');
  SetLength(Result.Questions, Length(lItems));
  for i := 0 to High(lItems) do
  begin
    Result.Questions[i].Ask := Prop(lItems[i], 'ask');
    Result.Questions[i].Command := Prop(lItems[i], 'command');
  end;
  Result.Requires := StrList(pObj, 'requires');
  lHelp := TJSONObject(pObj).GetValue('help');
  Result.Help.What := Prop(lHelp, 'what');
  Result.Help.When := Prop(lHelp, 'when');
  Result.Help.Example := Prop(lHelp, 'example');
  Result.Help.Flags := Prop(lHelp, 'flags');
  Result.Help.More := StrList(lHelp, 'more');
  lItems := ObjList(pObj, 'shots');
  SetLength(Result.Shots, Length(lItems));
  for i := 0 to High(lItems) do
  begin
    Result.Shots[i].N := StrToIntDef(Prop(lItems[i], 'n'), 0);
    Result.Shots[i].Caption := Prop(lItems[i], 'caption');
    Result.Shots[i].Alt := Prop(lItems[i], 'alt');
  end;  Result.Aliases := StrList(pObj, 'aliases');
  Result.Related := StrList(pObj, 'related');
  Result.Tests := StrList(pObj, 'tests');
  lItems := ObjList(pObj, 'surfaces');
  SetLength(Result.Surfaces, Length(lItems));
  for i := 0 to High(lItems) do
    Result.Surfaces[i] := ToSurface(lItems[i]);
  lItems := ObjList(pObj, 'examples');
  SetLength(Result.Examples, Length(lItems));
  for i := 0 to High(lItems) do
  begin
    Result.Examples[i].Kind := Prop(lItems[i], 'kind');
    Result.Examples[i].Text := Prop(lItems[i], 'text');
    Result.Examples[i].Path := Prop(lItems[i], 'path');
    Result.Examples[i].Note := Prop(lItems[i], 'note');
  end;
end;

function LoadRows(const pPath, pArrayName: string): TArray<TNamedRow>;
var
  lRoot: TJSONValue;
  lItems: TArray<TJSONValue>;
  i: Integer;
begin
  lRoot := ReadJsonFile(pPath);
  try
    lItems := ObjList(lRoot, pArrayName);
    SetLength(Result, Length(lItems));
    for i := 0 to High(lItems) do
    begin
      Result[i].Id := Prop(lItems[i], 'id');
      Result[i].Title := Prop(lItems[i], 'title');
      Result[i].Order := StrToIntDef(Prop(lItems[i], 'order'), 0);
      Result[i].Summary := Prop(lItems[i], 'summary');
    end;
  finally
    lRoot.Free;
  end;
end;

function LoadFlagAliases(const pRepo: string): TArray<TFlagAlias>;
var
  lPath: string;
  lRoot: TJSONValue;
  lItems: TArray<TJSONValue>;
  i: Integer;
begin
  Result := nil;
  lPath := TPath.Combine(pRepo, FLAG_ALIASES_PATH);
  if not TFile.Exists(lPath) then
    Exit;
  lRoot := ReadJsonFile(lPath);
  try
    lItems := ObjList(lRoot, 'aliases');
    SetLength(Result, Length(lItems));
    for i := 0 to High(lItems) do
    begin
      Result[i].Canonical := Prop(lItems[i], 'canonical');
      Result[i].Aliases := StrList(lItems[i], 'aliases');
      Result[i].Reason := Prop(lItems[i], 'reason');
    end;
  finally
    lRoot.Free;
  end;
end;

const
  { in a help text: the ids of all report questions, from the family file, so no text lists them by hand }
  QUESTIONS_MARK = '{{questions}}';
  QUESTIONS_FILE = 'features\families\chart-questions.json';

{ `butterfly`, `who-calls` and `path` }
function QuestionList(const pRepo: string): string;
begin
  Result := '';
  var lFile := TPath.Combine(pRepo, QUESTIONS_FILE);
  if not TFile.Exists(lFile) then
    Exit;
  var lRoot := ReadJsonFile(lFile);
  try
    var lChildren := lRoot.FindValue('children');
    if lChildren is not TJSONObject then
      Exit;
    var lAll := TJSONObject(lChildren);
    for var i := 0 to lAll.Count - 1 do
    begin
      if i > 0 then
        Result := Result + (if i = lAll.Count - 1 then ' and ' else ', ');
      Result := Result + '`' + lAll.Pairs[i].JsonString.Value + '`';
    end;
  finally
    lRoot.Free;
  end;
end;

{ puts the list of the questions in the place of its mark }
procedure FillQuestions(const pRepo: string; var pHelp: THelp);
begin
  if not string.Join('', HelpTexts(pHelp)).Contains(QUESTIONS_MARK) then
    Exit;
  var lList := QuestionList(pRepo);
  pHelp.What := pHelp.What.Replace(QUESTIONS_MARK, lList);
  pHelp.When := pHelp.When.Replace(QUESTIONS_MARK, lList);
  pHelp.Example := pHelp.Example.Replace(QUESTIONS_MARK, lList);
  pHelp.Flags := pHelp.Flags.Replace(QUESTIONS_MARK, lList);
  for var i := 0 to High(pHelp.More) do
    pHelp.More[i] := pHelp.More[i].Replace(QUESTIONS_MARK, lList);
end;

procedure TRegistry.Load(const pRepo: string);
var
  lFiles: TArray<string>;
  lFile: string;
  lRoot: TJSONValue;
  lList: TList<TFeatureEntry>;
  lE: TFeatureEntry;
  lRow: TNamedRow;
  i: Integer;
begin
  FRoot := pRepo;
  FFlagAliases := LoadFlagAliases(pRepo);
  FGroups := LoadRows(TPath.Combine(pRepo, 'features\groups.json'), 'groups');
  FTeams := LoadRows(TPath.Combine(pRepo, 'features\teams.json'), 'teams');
  lFiles := TDirectory.GetFiles(TPath.Combine(pRepo, 'features\entries'), '*.json');
  lList := TList<TFeatureEntry>.Create;
  try
    for lFile in lFiles do
    begin
      lRoot := ReadJsonFile(lFile);
      try
        if lRoot is not TJSONObject then
          raise EFeatureJson.CreateFmt('Entry is not a JSON object: %s', [lFile]);
        lE := ToEntry(lRoot);
      finally
        lRoot.Free;
      end;
      FillQuestions(pRepo, lE.Help);
      for lRow in FGroups do
        if lRow.Id = lE.Group then
          lE.GroupTitle := lRow.Title;
      lList.Add(lE);
    end;
    lList.Sort(TComparer<TFeatureEntry>.Construct(
      function(const pA, pB: TFeatureEntry): Integer
      begin
        Result := CompareStr(pA.Id, pB.Id);
      end));
    SetLength(FEntries, lList.Count);
    for i := 0 to lList.Count - 1 do
      FEntries[i] := lList[i];
  finally
    lList.Free;
  end;
end;

end.
