unit DRagLint.CLI.CodeMap;

{ drag-lint 2.9 -- the `codemap` verb: a map of units, types, routines and fields that a person puts together and keeps in
  `<index folder>\maps\<name>.dlmap.json`. The links are read from the index at every show.

  Parses its own flags like `map-report`: DRagLint.CLI.ParseArgs returns before its flag loop for this verb. The accepted flags
  are in ONE table named CODE_MAP_FLAG_NAMES, which the docs-sync guard (check 9) reads. }

interface

type
  /// <summary>The flags `codemap` accepts.</summary>
  TCodeMapFlag = (cmfDb, cmfProject, cmfKind, cmfAdd, cmfGroup, cmfText, cmfClear, cmfDo, cmfJson, cmfHtml, cmfDot, cmfOutput, cmfHelp, cmfOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  CODE_MAP_FLAG_NAMES: array[TCodeMapFlag] of string = ('--db', '--project', '--kind', '--add', '--group', '--text', '--clear', '--do', '--json', '--html', '--dot',
    '--output', '--help', '--output-encoding');

/// <summary>Runs the `codemap` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = done. 1 = a name does not stand for one node or symbol: `check` found such a node, or a name typed for another
/// action; a map is then not changed. `edit`: the step was refused, the page is written and says why. 2 = usage, no index, no such map, or a map file that cannot be read or written. 3 = unknown flag.</returns>
/// <remarks>The index is only read. An action on several names does all of them or none.</remarks>
function RunCodeMapVerb: Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the verb reports an unknown flag with the shared cli_err_unknown_flag text every verb uses; the other CliError consts are other verbs' errors
  DRagLint.Core.JsonFile,
  DRagLint.Index.Manifest,
  DRagLint.CLI.Common,
  DRagLint.CLI.HelpText,
  DRagLint.CodeMap.Edit,
  DRagLint.CodeMap.EditPage,
  DRagLint.CodeMap.Model,
  DRagLint.CodeMap.Steps,
  DRagLint.CodeMap.Store,
  DRagLint.CodeMap.Index,  // dl:ok uses-global-census@038a -- constant word tables of the enumerations, read only
  DRagLint.CodeMap.Render;

const
  VERB_NAME = 'codemap';
  EXIT_OK = 0;
  EXIT_NAME = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  VALUE_FLAGS = [cmfDb, cmfProject, cmfKind, cmfGroup, cmfText, cmfDo, cmfOutput, cmfOutputEncoding];
  COMMON_FLAGS = [cmfDb, cmfProject, cmfHelp, cmfOutputEncoding];

type
  TCodeMapAction = (cmaNew, cmaAdd, cmaRemove, cmaRelated, cmaGroup, cmaNote, cmaShow, cmaCheck, cmaList, cmaEdit);
  TCodeMapFlags = set of TCodeMapFlag;

  { What an action takes: how many names after the map, its own flags, and its usage line. }
  TActionRule = record
    Word: string;
    MinNames, MaxNames: Integer;
    Flags: TCodeMapFlags;
    Usage: string;
  end;

  TCodeMapArgs = record
    Action: TCodeMapAction;
    Words: TArray<string>;                       { the action, the map, the names }
    Values: array[TCodeMapFlag] of string;
    Given: TCodeMapFlags;
    DbPath: string;
    function MapName: string;
    function Names: TArray<string>;
  end;

const
  MANY = MaxInt;
  ACTIONS: array[TCodeMapAction] of TActionRule = (
    (Word: 'new';     MinNames: 0; MaxNames: 0;    Flags: [cmfText]; Usage: 'new <map> [--text "<note>"]'),
    (Word: 'add';     MinNames: 1; MaxNames: MANY; Flags: [cmfGroup]; Usage: 'add <map> <qname>... [--group <group>]'),
    (Word: 'remove';  MinNames: 1; MaxNames: MANY; Flags: []; Usage: 'remove <map> <qname>...'),
    (Word: 'related'; MinNames: 1; MaxNames: 1;    Flags: [cmfKind, cmfAdd, cmfGroup, cmfJson]; Usage: 'related <map> <qname> --kind callers|callees|uses|used-by|ancestors|descendants|fields [--add [--group <group>]] [--json]'),
    (Word: 'group';   MinNames: 1; MaxNames: MANY; Flags: [cmfGroup, cmfClear]; Usage: 'group <map> <qname>... --group <group> | --clear   (--clear = out of its group)'),
    (Word: 'note';    MinNames: 0; MaxNames: 1;    Flags: [cmfText, cmfClear]; Usage: 'note <map> [<qname>] --text "<note>" | --clear   (--clear = remove the note)'),
    (Word: 'show';    MinNames: 0; MaxNames: 0;    Flags: [cmfJson, cmfHtml, cmfDot, cmfOutput]; Usage: 'show <map> [--html | --dot | --json] [--output <file>]'),
    (Word: 'check';   MinNames: 0; MaxNames: 0;    Flags: [cmfJson]; Usage: 'check <map> [--json]'),
    (Word: 'list';    MinNames: 0; MaxNames: 0;    Flags: [cmfJson, cmfHtml, cmfOutput]; Usage: 'list [--json | --html [--output <file>]]'),
    (Word: 'edit';    MinNames: 0; MaxNames: 1;    Flags: [cmfDo, cmfText, cmfOutput]; Usage: 'edit <map> [<qname>] --do <step> [--text <text>] --output <file>'));
  { the steps of `edit` that need --text, and the ones that need a name }
  TEXT_STEPS = [cpGroup, cpSaveAs];
  NAME_STEPS = [cpAdd..cpNote];

function TCodeMapArgs.MapName: string;
begin
  Result:= if Length(Words) > 1 then Words[1] else '';
end;

function TCodeMapArgs.Names: TArray<string>;
begin
  Result:= Copy(Words, 2);
end;

function Fail(const pWhy: string; pCode: Integer): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', pWhy);
  Flush(ErrOutput);
  Result:= pCode;
end;

function UsageError(const pWhy: string): Integer;
begin
  Result:= Fail(pWhy, EXIT_USAGE);
  for var Rule: TActionRule in ACTIONS do Writeln(ErrOutput, '       drag-lint ', VERB_NAME, ' ', Rule.Usage);
  Writeln(ErrOutput, '       each with --db <file.sqlite> or --project <X.dproj>');
  Flush(ErrOutput);
end;

{ ---------- the command line ---------- }

function FlagOf(const pTok: string; out pFlag: TCodeMapFlag): Boolean;
begin
  for var Flag: TCodeMapFlag:= Low(TCodeMapFlag) to High(TCodeMapFlag) do
    if pTok = CODE_MAP_FLAG_NAMES[Flag] then
    begin
      pFlag:= Flag;
      Exit(True);
    end;
  pFlag:= cmfHelp;
  Result:= MatchStr(pTok, ['-h', '/?']);
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(out pArgs: TCodeMapArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TCodeMapArgs);
  pError:= '';
  pBadFlag:= '';
  var I: Integer:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Tok: string:= ParamStr(I);
    Inc(I);
    var Flag: TCodeMapFlag;
    if not Tok.StartsWith('-') and (Tok <> '/?') then
    begin
      pArgs.Words:= pArgs.Words + [Tok];
      Continue;
    end;
    if not FlagOf(Tok, Flag) then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end;
    Include(pArgs.Given, Flag);
    if Flag not in VALUE_FLAGS then Continue;
    pArgs.Values[Flag]:= ParamStr(I);
    if (pArgs.Values[Flag] = '') or pArgs.Values[Flag].StartsWith('--') then
    begin
      pError:= Tok + ' needs a value';
      Exit(False);
    end;
    Inc(I);
  end;
  Result:= True;
end;

function StepOf(const pArgs: TCodeMapArgs): TCodeMapStep;
begin
  Result:= TCodeMapStep(IndexStr(pArgs.Values[cmfDo], CODE_MAP_STEPS));
end;

{ False with the reason: what is typed after `edit` must fit the step. }
function StepFits(const pArgs: TCodeMapArgs; out pWhy: string): Boolean;
begin
  if not MatchStr(pArgs.Values[cmfDo], CODE_MAP_STEPS) then pWhy:= '--do takes one of: ' + string.Join(', ', CODE_MAP_STEPS)
  else if cmfOutput not in pArgs.Given then pWhy:= 'edit needs --output <file>'
  else if (StepOf(pArgs) in NAME_STEPS) <> (pArgs.Names <> nil) then
    pWhy:= Format('--do %s %s a qualified name', [pArgs.Values[cmfDo], if pArgs.Names = nil then 'needs' else 'does not take'])
  else if (StepOf(pArgs) in TEXT_STEPS) and (pArgs.Values[cmfText].Trim = '') then pWhy:= Format('--do %s needs --text <text>', [pArgs.Values[cmfDo]])
  else if (cmfText in pArgs.Given) and (StepOf(pArgs) not in TEXT_STEPS + [cpNote]) then pWhy:= Format('--do %s does not take --text', [pArgs.Values[cmfDo]])
  else pWhy:= '';
  Result:= pWhy = '';
end;

{ '' when the words and the flags fit together; sets the action. }
function ArgsProblem(var pArgs: TCodeMapArgs): string;  // dl:ok too-many-exit-points@f6d8 -- REVIEWED 2026-12-26 SELFLZ29: grown to too-many-exit-points 16, the reason stands; a list of guard clauses, one usage error each
begin
  if pArgs.Words = nil then Exit('say what to do');
  var Known: Boolean:= False;
  for var Action: TCodeMapAction:= Low(TCodeMapAction) to High(TCodeMapAction) do
    if SameText(pArgs.Words[0], ACTIONS[Action].Word) then
    begin
      pArgs.Action:= Action;
      Known:= True;
    end;
  if not Known then Exit('unknown action: ' + pArgs.Words[0]);
  var Rule: TActionRule:= ACTIONS[pArgs.Action];
  if pArgs.Action = cmaList then
  begin
    if Length(pArgs.Words) > 1 then Exit('list takes no name');
  end
  else if pArgs.MapName.Trim = '' then Exit(Rule.Word + ' needs the name of a map')
  else if Length(pArgs.Names) < Rule.MinNames then Exit(Rule.Word + ' needs a qualified name')
  else if Length(pArgs.Names) > Rule.MaxNames then Exit(Rule.Word + ' does not take: ' + pArgs.Names[Rule.MaxNames]);
  for var Name: string in pArgs.Names do
    if Name.Trim = '' then Exit('a name is empty');
  for var Flag: TCodeMapFlag in pArgs.Given - Rule.Flags - COMMON_FLAGS do Exit(Rule.Word + ' does not take ' + CODE_MAP_FLAG_NAMES[Flag]);
  if (pArgs.Action = cmaRelated) and (IndexStr(pArgs.Values[cmfKind], CODE_MAP_KINS) < 0) then Exit('--kind takes one of: ' + string.Join(', ', CODE_MAP_KINS));
  if (pArgs.Action = cmaGroup) and ((cmfGroup in pArgs.Given) = (cmfClear in pArgs.Given)) then Exit('group needs --group <group> or --clear');
  if (pArgs.Action = cmaNote) and ((cmfText in pArgs.Given) = (cmfClear in pArgs.Given)) then Exit('note needs --text "<note>" or --clear');
  if (pArgs.Action = cmaRelated) and (cmfGroup in pArgs.Given) and (cmfAdd not in pArgs.Given) then Exit('--group goes with --add');
  if (pArgs.Action = cmaEdit) and not StepFits(pArgs, Result) then Exit;
  if (pArgs.Action = cmaList) and (cmfOutput in pArgs.Given) and (cmfHtml not in pArgs.Given) then Exit('list --output goes with --html');
  var Formats: Integer:= Ord(cmfJson in pArgs.Given) + Ord(cmfHtml in pArgs.Given) + Ord(cmfDot in pArgs.Given);
  if Formats > 1 then Exit('--json, --html and --dot exclude each other');
  if (cmfDb in pArgs.Given) = (cmfProject in pArgs.Given) then Exit('give --db <file.sqlite> or --project <X.dproj>, one of them');
  Result:= '';
end;

{ --db, else the index that owns the project. '' = found; else why not. }
function DbProblem(var pArgs: TCodeMapArgs): string;
begin
  Result:= '';
  if cmfDb in pArgs.Given then pArgs.DbPath:= ExpandFileName(pArgs.Values[cmfDb])
  else
  begin
    var Project: string:= ExpandFileName(pArgs.Values[cmfProject]);
    if not TFile.Exists(Project) then Exit('project file not found: ' + Project);
    var Manifest: TIndexManifest;
    try
      Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    except
      on E: Exception do Manifest:= Default(TIndexManifest); { no manifest: the _D-RAG folder of the project }
    end;
    var Claimants: TArray<string>;
    if ResolveOwnProjectDb(Manifest, Project, pArgs.DbPath, Claimants) = pdmAmbiguous then
      Exit(Format('%d indexes hold %s; name one with --db: %s', [Length(Claimants), Project, string.Join('; ', Claimants)]));
  end;
  if not TFile.Exists(pArgs.DbPath) then Result:= Format('no index: %s. Build it with `drag-lint index --project <X.dproj>`', [pArgs.DbPath]);
end;

{ ---------- the actions ---------- }

function NewNode(const pTarget: TCodeMapTarget; const pGroup: string): TCodeMapNode;
begin
  Result:= Default(TCodeMapNode);
  Result.Name:= pTarget.Name;
  Result.Kind:= pTarget.Kind;
  Result.Group:= pGroup;
end;

function FileOf(const pArgs: TCodeMapArgs): string;
begin
  Result:= TCodeMapStore.FileOf(pArgs.DbPath, pArgs.MapName);
end;

function DoNew(const pArgs: TCodeMapArgs): Integer;
begin
  if TFile.Exists(FileOf(pArgs)) then Exit(Fail('the map is there already: ' + FileOf(pArgs), EXIT_USAGE));
  var Map: TCodeMap:= TCodeMap.Create;
  try
    Map.Note:= pArgs.Values[cmfText];
    TCodeMapStore.Save(Map, FileOf(pArgs));
  finally
    Map.Free;
  end;
  Writeln('new map: ', FileOf(pArgs));
  Result:= EXIT_OK;
end;

{ Every name is looked up before the first one is added. }
procedure AddNodes(const pArgs: TCodeMapArgs; const pMap: TCodeMap);
begin
  var Targets: TArray<TCodeMapTarget>:= nil;
  var Index: TCodeMapIndex:= TCodeMapIndex.Create(pArgs.DbPath);
  try
    for var Name: string in pArgs.Names do Targets:= Targets + [Index.Resolve(Name)];
  finally
    Index.Free;
  end;
  for var Target: TCodeMapTarget in Targets do
    if pMap.Add(NewNode(Target, pArgs.Values[cmfGroup])) then Writeln('added: ', Target.Name, '  (', Target.Kind, ')')
    else Writeln('there already: ', Target.Name);
end;

{ remove, group, note: what is done to nodes that are on the map. }
procedure ChangeNodes(const pArgs: TCodeMapArgs; const pMap: TCodeMap);
begin
  var Names: TArray<string>:= nil;
  for var Typed: string in pArgs.Names do Names:= Names + [pMap.NodeNamed(Typed)];
  if (pArgs.Action = cmaNote) and (Names = nil) then
  begin
    pMap.Note:= pArgs.Values[cmfText];
    Writeln('note on the map: ', if pMap.Note = '' then 'removed' else pMap.Note);
  end;
  for var Name: string in Names do
    case pArgs.Action of
      cmaRemove:
        begin
          pMap.Remove(Name);
          Writeln('removed: ', Name);
        end;
      cmaGroup:
        begin
          pMap.SetGroup(Name, pArgs.Values[cmfGroup]);
          Writeln(if pArgs.Values[cmfGroup] = '' then 'out of its group: ' else 'in group ' + pArgs.Values[cmfGroup] + ': ', Name);
        end;
    else
      pMap.SetNote(Name, pArgs.Values[cmfText]);
      Writeln(if pArgs.Values[cmfText] = '' then 'note removed: ' else 'note: ', Name);
    end;
end;

function DoChange(const pArgs: TCodeMapArgs): Integer;
begin
  var Map: TCodeMap:= TCodeMapStore.Load(FileOf(pArgs));
  try
    if pArgs.Action = cmaAdd then AddNodes(pArgs, Map) else ChangeNodes(pArgs, Map);
    TCodeMapStore.Save(Map, FileOf(pArgs));
  finally
    Map.Free;
  end;
  Result:= EXIT_OK;
end;

function RelatedJson(const pMap: TCodeMap; const pSubject: TCodeMapTarget; const pKind: string; const pFound: TArray<TCodeMapCandidate>;
  const pOutside: TArray<string>): string;
begin
  var Root: TJSONObject:= TJSONObject.Create;
  try
    Root.AddPair('schema', 'codemap-related/1').AddPair('of', pSubject.Name).AddPair('kind', pKind);
    var Items: TJSONArray:= TJSONArray.Create;
    Root.AddPair('found', Items);
    for var One: TCodeMapCandidate in pFound do
      Items.AddElement(TJSONObject.Create.AddPair('name', One.Target.Name).AddPair('kind', One.Target.Kind)
        .AddPair('file', One.Target.FilePath).AddPair('line', TJSONNumber.Create(One.Target.Line))
        .AddPair('relation', CODE_MAP_RELATIONS[One.Relation]).AddPair('count', TJSONNumber.Create(One.Count))
        .AddPair('certain', TJSONBool.Create(One.Certain)).AddPair('on_map', TJSONBool.Create(pMap.Has(One.Target.Name))));
    var Outside: TJSONArray:= TJSONArray.Create;
    Root.AddPair('not_in_index', Outside);
    for var Name: string in pOutside do Outside.Add(Name);
    Result:= AsciiJson(JsonDocText(Root));
  finally
    Root.Free;
  end;
end;

procedure PrintRelated(const pMap: TCodeMap; const pSubject: TCodeMapTarget; const pKind: string; const pFound: TArray<TCodeMapCandidate>;
  const pOutside: TArray<string>);
begin
  Writeln(Format('%s of %s: %d', [pKind, pSubject.Name, Length(pFound)]));
  for var One: TCodeMapCandidate in pFound do
    Writeln(Format('  %s %-11s %s  %s:%d%s%s', [if pMap.Has(One.Target.Name) then '*' else ' ', One.Target.Kind, One.Target.Name, One.Target.FilePath,
      One.Target.Line, if One.Relation in [cmrHands, cmrStarts] then '  (' + CODE_MAP_RELATIONS[One.Relation] + ')' else '', if One.Certain then '' else '  (not certain)']));
  if pFound <> nil then Writeln('  (* = on the map)');
  if pOutside <> nil then Writeln('  not in this index: ', string.Join(', ', pOutside));
end;

function DoRelated(const pArgs: TCodeMapArgs): Integer;
begin
  var Map: TCodeMap:= TCodeMapStore.Load(FileOf(pArgs));
  try
    var Index: TCodeMapIndex:= TCodeMapIndex.Create(pArgs.DbPath);
    try
      var Subject: TCodeMapTarget:= Index.Resolve(pArgs.Names[0]);
      var Kind: string:= pArgs.Values[cmfKind];
      var Found: TArray<TCodeMapCandidate>:= Index.Related(Subject, TCodeMapKin(IndexStr(Kind, CODE_MAP_KINS)));
      if cmfAdd in pArgs.Given then
      begin
        var Added: Integer:= 0;
        for var One: TCodeMapCandidate in Found do
          if Map.Add(NewNode(One.Target, pArgs.Values[cmfGroup])) then Inc(Added);
        if Added > 0 then TCodeMapStore.Save(Map, FileOf(pArgs));
        Writeln(ErrOutput, Format('%s: %d added', [VERB_NAME, Added]));
      end;
      if cmfJson in pArgs.Given then Writeln(RelatedJson(Map, Subject, Kind, Found, Index.Outside))
      else PrintRelated(Map, Subject, Kind, Found, Index.Outside);
    finally
      Index.Free;
    end;
  finally
    Map.Free;
  end;
  Result:= EXIT_OK;
end;

function PictureOf(const pArgs: TCodeMapArgs): TCodeMapPicture;
begin
  var Map: TCodeMap:= TCodeMapStore.Load(FileOf(pArgs));
  try
    var Index: TCodeMapIndex:= TCodeMapIndex.Create(pArgs.DbPath);
    try
      Result:= Index.Picture(Map, TCodeMapStore.NameOf(FileOf(pArgs)));
    finally
      Index.Free;
    end;
  finally
    Map.Free;
  end;
end;

procedure WriteOut(const pArgs: TCodeMapArgs; const pText: string);
begin
  var OutFile: string:= ExpandFileName(pArgs.Values[cmfOutput]);
  WriteFileAtomic(OutFile, TEncoding.UTF8.GetBytes(pText));
  Writeln(ErrOutput, VERB_NAME, ': written: ', OutFile);
end;

{ One click in a window of drag-lint. A refused step still writes its page, which says why. }
function DoEdit(const pArgs: TCodeMapArgs): Integer;
begin
  var Edit: TCodeMapEdit:= TCodeMapEdit.Create(pArgs.DbPath, pArgs.MapName, StepOf(pArgs) = cpNew);
  try
    Edit.Run(StepOf(pArgs), string.Join('', pArgs.Names), pArgs.Values[cmfText]);
    WriteOut(pArgs, Edit.Page);
    if Edit.State.Said <> '' then Writeln(Edit.State.Said);
    Result:= if Edit.State.Refused then CODE_MAP_REFUSED else EXIT_OK;
  finally
    Edit.Free;
  end;
end;

function DoShow(const pArgs: TCodeMapArgs): Integer;
begin
  Result:= EXIT_OK;
  var Picture: TCodeMapPicture:= PictureOf(pArgs);
  if Picture.Broken > 0 then
    Writeln(ErrOutput, Format('%s: %d of %d nodes are not found or not clear; `codemap check` names them', [VERB_NAME, Picture.Broken, Length(Picture.Spots)]));
  var Text: string;
  if cmfJson in pArgs.Given then Text:= CodeMapJson(Picture) + sLineBreak
  else if cmfHtml in pArgs.Given then Text:= CodeMapHtml(Picture)
  else if cmfDot in pArgs.Given then Text:= CodeMapDot(Picture)
  else Text:= CodeMapText(Picture);
  if cmfOutput not in pArgs.Given then
  begin
    Write(Text);
    Exit;
  end;
  WriteOut(pArgs, Text);
end;

function DoCheck(const pArgs: TCodeMapArgs): Integer;
begin
  var Picture: TCodeMapPicture:= PictureOf(pArgs);
  Result:= if Picture.Broken > 0 then EXIT_NAME else EXIT_OK;
  if cmfJson in pArgs.Given then
  begin
    Writeln(CodeMapCheckJson(Picture));
    Exit;
  end;
  for var Spot: TCodeMapSpot in Picture.Spots do
    if Spot.State <> cmsOk then
      Writeln(Format('%s: %s%s', [CODE_MAP_STATES[Spot.State], Spot.Node.Name, if Spot.Instead = nil then '' else
        (if Spot.State = cmsMissing then '  -- nearest: ' else '  -- one of: ') + string.Join('; ', Spot.Instead)]));
  Writeln(Format('map %s: %d nodes, %d not found or not clear', [Picture.Name, Length(Picture.Spots), Picture.Broken]));
end;

{ A map that cannot be read is listed with the reason. }
function ListedMaps(const pDbPath: string): TArray<TCodeMapListItem>;
begin
  Result:= nil;
  for var Each: string in TCodeMapStore.Files(pDbPath) do
  begin
    var Item: TCodeMapListItem:= Default(TCodeMapListItem);
    Item.Name:= TCodeMapStore.NameOf(Each);
    try
      var Map: TCodeMap:= TCodeMapStore.Load(Each);
      try
        Item.Nodes:= Length(Map.Nodes);
        Item.Note:= Map.Note;
      finally
        Map.Free;
      end;
    except
      on E: ECodeMap do Item.Problem:= E.Message;
    end;
    Result:= Result + [Item];
  end;
end;

function ListJson(const pItems: TArray<TCodeMapListItem>): string;
begin
  var Root: TJSONObject:= TJSONObject.Create;
  try
    var Maps: TJSONArray:= TJSONArray.Create;
    Root.AddPair('schema', 'codemap-list/1').AddPair('maps', Maps);
    for var Item: TCodeMapListItem in pItems do
    begin
      var One: TJSONObject:= TJSONObject.Create;
      Maps.AddElement(One);
      One.AddPair('name', Item.Name);
      if Item.Problem <> '' then One.AddPair('problem', Item.Problem)
      else One.AddPair('nodes', TJSONNumber.Create(Item.Nodes)).AddPair('note', Item.Note);
    end;
    Result:= AsciiJson(JsonDocText(Root));
  finally
    Root.Free;
  end;
end;

function DoList(const pArgs: TCodeMapArgs): Integer;
begin
  Result:= EXIT_OK;
  var Items: TArray<TCodeMapListItem>:= ListedMaps(pArgs.DbPath);
  if cmfHtml in pArgs.Given then
  begin
    var Page: string:= CodeMapListHtml(Items, TCodeMapStore.Folder(pArgs.DbPath), ListJson(Items));
    if cmfOutput in pArgs.Given then WriteOut(pArgs, Page) else Write(Page);
    Exit;
  end;
  if cmfJson in pArgs.Given then
  begin
    Writeln(ListJson(Items));
    Exit;
  end;
  for var Item: TCodeMapListItem in Items do
    Writeln(Item.Name, '  ', if Item.Problem <> '' then Item.Problem else Format('%d nodes', [Item.Nodes]) + (if Item.Note = '' then '' else '  ' + Item.Note));
  if Items = nil then Writeln('no maps in ', TCodeMapStore.Folder(pArgs.DbPath));
end;
function RunCodeMapVerb: Integer;
begin
  var Args: TCodeMapArgs;
  var Error, BadFlag: string;
  if not ParseArgs(Args, Error, BadFlag) then
  begin
    if BadFlag = '' then Exit(UsageError(Error));
    WriteCliError(CLI_ERR_UNKNOWN_FLAG, Error, CommandLineWantsJson, 'flag', BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if cmfHelp in Args.Given then
  begin
    WriteVerbHelp(VERB_NAME);
    Exit(EXIT_OK);
  end;
  Error:= ArgsProblem(Args);
  if Error <> '' then Exit(UsageError(Error));
  Error:= DbProblem(Args);
  if Error <> '' then Exit(Fail(Error, EXIT_USAGE));
  try
    case Args.Action of
      cmaNew: Result:= DoNew(Args);
      cmaRelated: Result:= DoRelated(Args);
      cmaShow: Result:= DoShow(Args);
      cmaCheck: Result:= DoCheck(Args);
      cmaList: Result:= DoList(Args);
      cmaEdit: Result:= DoEdit(Args);
    else
      Result:= DoChange(Args);
    end;
  except
    on E: ECodeMapName do Result:= Fail(E.Message, EXIT_NAME);
    on E: Exception do Result:= Fail(E.Message, EXIT_USAGE);
  end;
end;

end.