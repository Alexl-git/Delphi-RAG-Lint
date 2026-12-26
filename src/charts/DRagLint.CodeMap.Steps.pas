unit DRagLint.CodeMap.Steps;

{ drag-lint 2.9 -- the steps of `codemap edit`, and the command a click in one of its pages means. The DL Console and the RAD Studio
  plugin share it, so it knows no index and no window.

  A page only says which step, which node and which text. The index and the map are those of the command that drew the page. A page
  that names another map is an old one: nothing runs for it. }

interface

type
  /// <summary>What `codemap edit` can do.</summary>
  TCodeMapStep = (cpOpen, cpNew, cpAdd, cpRemove, cpCallers, cpCallees, cpUses, cpUsedBy, cpAncestors, cpDescendants, cpFields, cpGroup, cpUngroup, cpNote,
    cpSave, cpSaveAs, cpDiscard);

  /// <summary>What a page asks for.</summary>
  TCodeMapClick = record
    /// <summary>The map the page shows; '' for the page that lists the maps.</summary>
    Map: string;
    /// <summary>A word of CODE_MAP_STEPS, or CODE_MAP_LIST.</summary>
    Step: string;
    /// <summary>The node; for the steps open and new the map.</summary>
    Name: string;
    /// <summary>The group, the note or the new name.</summary>
    Text: string;
    /// <summary>Sets every member.</summary>
    /// <param name="pMap">The map the page shows.</param>
    /// <param name="pStep">The step.</param>
    /// <param name="pName">The node or the map to open.</param>
    /// <param name="pText">The text.</param>
    constructor Create(const pMap, pStep, pName, pText: string);
  end;

const
  /// <summary>The words of --do.</summary>
  CODE_MAP_STEPS: array[TCodeMapStep] of string = ('open', 'new', 'add', 'remove', 'callers', 'callees', 'uses', 'used-by', 'ancestors', 'descendants', 'fields',
    'group', 'ungroup', 'note', 'save', 'save-as', 'discard');
  /// <summary>The click that goes back to the list of the maps.</summary>
  CODE_MAP_LIST = 'list';
  /// <summary>The exit code of `codemap edit` for a step that was refused: the page is written and says why.</summary>
  CODE_MAP_REFUSED = 1;
  /// <summary>The words of the command that writes the page with the list of the maps; the index follows.</summary>
  CODE_MAP_LIST_ARGS: TArray<string> = ['codemap', 'list', '--html'];

/// <summary>The command a click means.</summary>
/// <param name="pDrawn">The words of the command that drew the page, without the program.</param>
/// <param name="pClick">What the page asks for. It comes from another process.</param>
/// <returns>The words of the next command without --output; nil when the click does not fit the page or is no step.</returns>
/// <remarks>A double quote in a name or a text becomes a single one: the command line of the engine cannot carry it.</remarks>
function CodeMapCommand(const pDrawn: TArray<string>; const pClick: TCodeMapClick): TArray<string>;  // dl:ok unused-public-symbol@2c01 -- REVIEWED 2026-12-25 SAVEDMAP29-B: called by the DL Console and by the plugin; the index of the command line program does not hold them

/// <summary>The command that draws the page again and changes nothing.</summary>
/// <param name="pRan">The words of a command that wrote a page about maps.</param>
/// <param name="pExit">Its exit code.</param>
/// <returns>The words without --output. After `save-as` that is the new map, unless the step was refused.</returns>
function CodeMapShown(const pRan: TArray<string>; pExit: Integer): TArray<string>;  // dl:ok unused-public-symbol@b4e4 -- REVIEWED 2026-12-25 SAVEDMAP29-B: called by the DL Console and by the plugin; the index of the command line program does not hold them

/// <summary>Whether a command writes a page about maps.</summary>
/// <param name="pArgs">Its words.</param>
/// <returns>True for `codemap edit` and `codemap list --html`.</returns>
function IsCodeMapPage(const pArgs: TArray<string>): Boolean;  // dl:ok unused-public-symbol@164b -- REVIEWED 2026-12-25 SAVEDMAP29-B: called by the DL Console and by the plugin; the index of the command line program does not hold them

/// <summary>The file name of the page of a command: one per map, so that two tabs never share a page.</summary>
/// <param name="pArgs">The words of a command for which IsCodeMapPage is true.</param>
/// <returns>A name without a folder.</returns>
function CodeMapPageFile(const pArgs: TArray<string>): string;  // dl:ok unused-public-symbol@a9f9 -- REVIEWED 2026-12-25 SAVEDMAP29-B: called by the DL Console and by the plugin; the index of the command line program does not hold them

/// <summary>The title of the tab.</summary>
/// <param name="pArgs">The words of a command for which IsCodeMapPage is true.</param>
/// <returns>`maps`, or `map` and its name.</returns>
function CodeMapPageTitle(const pArgs: TArray<string>): string;  // dl:ok unused-public-symbol@edde -- REVIEWED 2026-12-25 SAVEDMAP29-B: called by the DL Console and by the plugin; the index of the command line program does not hold them

implementation

uses
  System.Hash,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils;

const
  VERB = 'codemap';
  EDIT = 'edit';
  FLAG_DO = '--do';
  FLAG_TEXT = '--text';
  INDEX_FLAGS: TArray<string> = ['--db', '--project'];
  { the places of the words in `codemap edit <map>` }
  AT_ACTION = 1;
  AT_MAP = 2;

constructor TCodeMapClick.Create(const pMap, pStep, pName, pText: string);
begin
  Map:= pMap;
  Step:= pStep;
  Name:= pName;
  Text:= pText;
end;

function ValueOf(const pArgs: TArray<string>; const pFlag: string): string;
begin
  for var I: Integer:= 0 to High(pArgs) - 1 do
    if pArgs[I] = pFlag then Exit(pArgs[I + 1]);
  Result:= '';
end;

function IndexWords(const pArgs: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Flag: string in INDEX_FLAGS do
    if (Result = nil) and (ValueOf(pArgs, Flag) <> '') then Result:= [Flag, ValueOf(pArgs, Flag)];
end;

function MapOf(const pArgs: TArray<string>): string;
begin
  Result:= if (Length(pArgs) > AT_MAP) and (pArgs[AT_ACTION] = EDIT) then pArgs[AT_MAP] else '';
end;

function IsCodeMapPage(const pArgs: TArray<string>): Boolean;
begin
  Result:= (Length(pArgs) > AT_MAP) and (pArgs[0] = VERB) and ((pArgs[AT_ACTION] = EDIT) or
    (pArgs[AT_ACTION] = CODE_MAP_LIST_ARGS[AT_ACTION]) and MatchStr('--html', pArgs));
end;

{ The engine reads its arguments with ParamStr, which has no way to write a double quote. }
function Word(const pText: string): string;
begin
  Result:= pText.Replace('"', '''');
end;

function CodeMapCommand(const pDrawn: TArray<string>; const pClick: TCodeMapClick): TArray<string>;
begin
  Result:= nil;
  if not IsCodeMapPage(pDrawn) or (pClick.Map <> MapOf(pDrawn)) or pClick.Name.StartsWith('-') or pClick.Text.StartsWith('--') then Exit;
  var Index: TArray<string>:= IndexWords(pDrawn);
  if pClick.Step = CODE_MAP_LIST then Exit(CODE_MAP_LIST_ARGS + Index);
  if not MatchStr(pClick.Step, CODE_MAP_STEPS) then Exit;
  var OtherMap: Boolean:= MatchStr(pClick.Step, [CODE_MAP_STEPS[cpOpen], CODE_MAP_STEPS[cpNew]]);
  var Map: string:= if OtherMap then Word(pClick.Name) else pClick.Map;
  if Map = '' then Exit;
  Result:= [VERB, EDIT, Map];
  if not OtherMap and (pClick.Name <> '') then Result:= Result + [Word(pClick.Name)];
  Result:= Result + [FLAG_DO, pClick.Step];
  if pClick.Text <> '' then Result:= Result + [FLAG_TEXT, Word(pClick.Text)];
  Result:= Result + Index;
end;

{ The map that is on the page after the command. }
function MapAfter(const pArgs: TArray<string>; pExit: Integer): string;
begin
  Result:= if (pExit = 0) and (ValueOf(pArgs, FLAG_DO) = CODE_MAP_STEPS[cpSaveAs]) then ValueOf(pArgs, FLAG_TEXT) else MapOf(pArgs);
end;

function CodeMapShown(const pRan: TArray<string>; pExit: Integer): TArray<string>;
begin
  Result:= CODE_MAP_LIST_ARGS;
  if MapOf(pRan) <> '' then Result:= [VERB, EDIT, MapAfter(pRan, pExit), FLAG_DO, CODE_MAP_STEPS[cpOpen]];
  Result:= Result + IndexWords(pRan);
end;

function CodeMapPageFile(const pArgs: TArray<string>): string;
begin
  var Map: string:= MapAfter(pArgs, 0);
  Result:= if Map = '' then 'codemaps.html' else Format('codemap-%.8x.html', [THashFNV1a32.GetHashValue(Map.ToLowerInvariant)]);
end;

function CodeMapPageTitle(const pArgs: TArray<string>): string;
begin
  var Map: string:= MapAfter(pArgs, 0);
  Result:= if Map = '' then 'maps' else 'map ' + TPath.GetFileName(Map).Replace('.dlmap.json', '', [rfIgnoreCase]);
end;

end.
