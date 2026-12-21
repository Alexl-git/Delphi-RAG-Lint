unit DRagLint.CLI.Communities;

{ drag-lint 2.1 -- the `communities` verb: groups of own units (or routines) that use and call each other, found by the
  Louvain method (DRagLint.Graph.Community), read from the model Project Explorer loads (DRagLint.Explorer.Store), so the
  own code and the library are told apart as `explorer` and `report` do.

    drag-lint communities --db <project.sqlite> [--level unit|routine] [--resolution <r>] [--exclude-hubs] [--limit <n>]
                          [--algorithm louvain|leiden] [--stability] [--json] [--output <file>]

  Parses its own flags (like explorer): DRagLint.CLI.ParseArgs returns before its flag loop for this verb and
  DRagLint.CLI.RunCommand dispatches here in one line. The accepted flags are the ONE table COMMUNITY_FLAG_NAMES. }

interface

uses
  System.Generics.Collections,
  DRagLint.Graph.Community,  // dl:ok uses-global-census@7ceb -- REVIEWED 2026-12-21 G10 (re-read after the uses line gained a comma) G01: level names and the resolution unit that the community unit owns; nothing to move
  DRagLint.Explorer.Types;  // dl:ok uses-global-census@4fa8 -- REVIEWED 2026-12-21 G10: TExplorerModel (ModelUnitCommunities) and EXPLORER_NONE, the no-position value the explorer model owns; nothing to move

/// <summary>Runs `drag-lint communities ...` from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = written; 1 = the index cannot be read or the file cannot be written; 2 = usage error, no index, or an index
/// without own units; 3 = unknown flag.</returns>
/// <remarks>Without --output the text or the JSON goes to stdout; errors go to stderr. Read-only for the index. Not
/// thread-safe; reads ParamStr.</remarks>
function RunCommunitiesVerb: Integer;

/// <summary>The communities section of `report`: unit level, resolution 1.0, hubs kept.</summary>
/// <param name="pDbPath">The project index.</param>
/// <returns>A computed result, or Computed = False with the reason in Note when the index cannot give one.</returns>
function ReportCommunities(const pDbPath: string): TCommunityResult;

/// <summary>The community of each unit, for graph --communities: unit level, resolution 1.0, hubs kept.</summary>
/// <param name="pDbPath">The project index.</param>
/// <param name="pError">Out: why no map could be made; '' when it was.</param>
/// <returns>Lower-case full path of each unit -> community id, plus the lower-case unit name for a name only one unit has
/// (two same-named units in two folders are looked up by path); nil with pError set. The caller owns it. A unit in no
/// community (it links to nothing) is not in it.</returns>
function UnitCommunityMap(const pDbPath: string; out pError: string): TDictionary<string, Integer>;

/// <summary>The number of cycle groups of units in an index, as the cycles verb counts them: the cycles question of
/// `report`.</summary>
/// <param name="pDbPath">The project index.</param>
/// <returns>The groups; 0 when there is none or the index cannot be read.</returns>
function ReportCycleGroups(const pDbPath: string): Integer;
/// <summary>The unit communities of a model already loaded, as UnitCommunityMap computes them (unit level, resolution 1.0,
/// hubs kept), for graph --interactive.</summary>
/// <param name="pModel">The model of DRagLint.Explorer.Store.LoadExplorerModel; read only.</param>
/// <returns>The result; Members hold unit names. The project file is in no community.</returns>
function ModelUnitCommunities(const pModel: TExplorerModel): TCommunityResult;

implementation

uses
  System.SysUtils, System.IOUtils, DRagLint.CLI.HelpText, DRagLint.CLI.Common, DRagLint.Report.CyclePlan,
  DRagLint.Explorer.Store;

const
  CVerb = 'communities';
  CExitOk = 0;
  CExitFail = 1;
  CExitUsage = 2;
  CExitUnknownFlag = 3;
  CFirstArg = 2; // ParamStr(1) is the verb
  CUsage = 'usage: drag-lint communities --db <project.sqlite> [--level unit|routine] [--resolution <r>] ' +
    '[--exclude-hubs] [--limit <n>] [--algorithm louvain|leiden] [--stability] [--json] [--output <file>]';

type
  TCommunityFlag = (cfDb, cfLevel, cfResolution, cfExcludeHubs, cfLimit, cfJson, cfOutput, cfHelp, cfOutputEncoding,
    cfAlgorithm, cfStability);

const
  COMMUNITY_FLAG_NAMES: array[TCommunityFlag] of string = ('--db', '--level', '--resolution', '--exclude-hubs', '--limit',
    '--json', '--output', '--help', '--output-encoding', '--algorithm', '--stability');
  COMMUNITY_VALUE_FLAGS = [cfDb, cfLevel, cfResolution, cfLimit, cfOutput, cfOutputEncoding, cfAlgorithm];

type
  TCommunityArgs = record
    DbPath, Level, OutFile: string;
    Resolution, Limit: Integer;
    ExcludeHubs, Json, ShowHelp, Stability: Boolean;
    Algorithm: TCommunityAlgorithm;
  end;

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, CVerb + ': ' + pWhy);
  Writeln(ErrOutput, CUsage);
  Result:= CExitUsage;
end;

function FlagOf(const pTok: string; out pFlag: TCommunityFlag): Boolean;
begin
  for var F:= Low(TCommunityFlag) to High(TCommunityFlag) do
    if pTok = COMMUNITY_FLAG_NAMES[F] then
    begin
      pFlag:= F;
      Exit(True);
    end;
  pFlag:= cfHelp;
  Result:= (pTok = '-h') or (pTok = '/?');
end;

{ pBadFlag <> '' = an unknown flag (exit 3); else pError <> '' = a usage error (exit 2) }
function ParseCommunityArgs(out pArgs: TCommunityArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TCommunityArgs);
  pArgs.Level:= COMMUNITY_LEVEL_UNIT;
  pArgs.Resolution:= COMMUNITY_RESOLUTION_ONE;
  pError:= '';
  pBadFlag:= '';
  var I:= CFirstArg;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    var Flag: TCommunityFlag;
    if not FlagOf(Tok, Flag) then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end;
    var Value:= '';
    if Flag in COMMUNITY_VALUE_FLAGS then
    begin
      if (I + 1 > ParamCount) or ParamStr(I + 1).StartsWith('--') then
      begin
        pError:= Tok + ' needs a value';
        Exit(False);
      end;
      Inc(I);
      Value:= ParamStr(I);
    end;
    case Flag of
      cfDb: pArgs.DbPath:= ExpandFileName(Value);
      cfLevel: pArgs.Level:= LowerCase(Value);
      cfResolution:
        if not TryCommunityResolution(Value, pArgs.Resolution) then
          pError:= '--resolution takes a positive number such as 1.0 or 0.5 (got "' + Value + '")';
      cfExcludeHubs: pArgs.ExcludeHubs:= True;
      cfLimit:
        if not TryStrToInt(Value, pArgs.Limit) or (pArgs.Limit < 1) then
          pError:= '--limit takes a whole number above 0 (got "' + Value + '")';
      cfJson: pArgs.Json:= True;
      cfOutput: pArgs.OutFile:= ExpandFileName(Value);
      cfHelp: pArgs.ShowHelp:= True;
      cfOutputEncoding: ; { consumed before the dispatch; the output is 7-bit text in any case }
      cfAlgorithm:
        if not TryCommunityAlgorithm(Value, pArgs.Algorithm) then
          pError:= '--algorithm takes louvain or leiden (got "' + Value + '")';
      cfStability: pArgs.Stability:= True;
    end;
    if pError <> '' then
      Exit(False);
    Inc(I);
  end;
  if (pArgs.Level <> COMMUNITY_LEVEL_UNIT) and (pArgs.Level <> COMMUNITY_LEVEL_ROUTINE) then
    pError:= '--level takes unit or routine (got "' + pArgs.Level + '")'
  else if not pArgs.ShowHelp and (pArgs.DbPath = '') then
    pError:= 'needs --db <project.sqlite>';
  Result:= pError = '';
end;

function FolderOf(const pRelPath: string): string;
begin
  var I:= pRelPath.LastIndexOf('/');
  Result:= if I < 0 then '.' else pRelPath.Substring(0, I);
end;

function UnitNodes(const pModel: TExplorerModel; out pEdges: TArray<TCommunityEdge>): TArray<TCommunityNode>;
begin
  var Node: TArray<Integer>;   { unit -> node, -1 for the project file }
  SetLength(Node, Length(pModel.Units));
  Result:= nil;
  for var U:= 0 to High(pModel.Units) do
    if U = pModel.Facts.ProgramUnit then
      Node[U]:= EXPLORER_NONE
    else
    begin
      Node[U]:= Length(Result);
      var N:= Default(TCommunityNode);
      N.Key:= pModel.Units[U].RelPath;
      N.Name:= pModel.Units[U].Name;
      N.UnitName:= N.Name;
      N.Folder:= FolderOf(N.Key);
      Result:= Result + [N];
    end;
  pEdges:= nil;
  for var Link in pModel.Links do
  begin
    if (Node[Link.FromUnit] = EXPLORER_NONE) or (Node[Link.ToUnit] = EXPLORER_NONE) then
      Continue;
    var Weight:= CommunityLinkWeight(Link.UsesCount, Link.Calls);
    if Weight = 0 then
      Continue;
    var E:= Default(TCommunityEdge);
    E.FromNode:= Node[Link.FromUnit];
    E.ToNode:= Node[Link.ToUnit];
    E.Weight:= Weight;
    pEdges:= pEdges + [E];
  end;
end;

function RoutineNodes(const pModel: TExplorerModel; out pEdges: TArray<TCommunityEdge>): TArray<TCommunityNode>;
begin
  SetLength(Result, Length(pModel.Code));
  pEdges:= nil;
  for var C:= 0 to High(pModel.Code) do
  begin
    var Code:= pModel.Code[C];
    var TheUnit:= pModel.Units[Code.UnitIndex];
    Result[C].Key:= Format('%s#%s#%.9d', [TheUnit.RelPath, Code.Name, Code.Line]);
    Result[C].Name:= TheUnit.Name + '.' + Code.Name;
    Result[C].UnitName:= TheUnit.Name;
    Result[C].Folder:= FolderOf(TheUnit.RelPath);
    for var Callee in Code.Calls do
    begin
      var E:= Default(TCommunityEdge);
      E.FromNode:= C;
      E.ToNode:= Callee;
      E.Weight:= 1;
      pEdges:= pEdges + [E];
    end;
  end;
end;

{ The communities of the own code of an index. Unit level: one node per own unit but the project file (its uses clause
  names every unit: membership, not a link); link weight per pair = Project Explorer's. Routine level: one node per own
  routine, weight 1 per certain call between two of them. Raises EExplorerNoUnits for an index without own units. }
function ProjectCommunities(const pDbPath, pLevel: string; pResolution: Integer; pExcludeHubs: Boolean;
  pAlgorithm: TCommunityAlgorithm = caLouvain; pQuality: Boolean = False): TCommunityResult;
begin
  var Model:= LoadExplorerModel(pDbPath);
  var Edges: TArray<TCommunityEdge>;
  var Nodes:= if pLevel = COMMUNITY_LEVEL_ROUTINE then RoutineNodes(Model, Edges) else UnitNodes(Model, Edges);
  Result:= FindCommunities(Nodes, Edges, pLevel, pResolution, pExcludeHubs, pAlgorithm, pQuality);
end;

function ModelUnitCommunities(const pModel: TExplorerModel): TCommunityResult;
begin
  var Edges: TArray<TCommunityEdge>;
  var Nodes:= UnitNodes(pModel, Edges);
  Result:= FindCommunities(Nodes, Edges, COMMUNITY_LEVEL_UNIT, COMMUNITY_RESOLUTION_ONE, False);
end;

function ReportCommunities(const pDbPath: string): TCommunityResult;
begin
  try
    Result:= ProjectCommunities(pDbPath, COMMUNITY_LEVEL_UNIT, COMMUNITY_RESOLUTION_ONE, False);
  except
    on E: Exception do
    begin
      Result:= Default(TCommunityResult);
      Result.Note:= E.Message;
    end;
  end;
end;

function UnitCommunityMap(const pDbPath: string; out pError: string): TDictionary<string, Integer>;
begin
  { v210 TAILS21B (G02): keyed by the unit NAME only, two same-named units in two folders shared one key and the
    last community won. The communities are now computed with the node key (path below the root) as the member name,
    so each unit keeps its own; the map holds the lower-case full path of every member, and the lower-case name only
    for a name that one unit has. The ids and the grouping are those of ReportCommunities: the name takes no part. }
  Result:= nil;
  var R: TCommunityResult;
  var Model: TExplorerModel;
  try
    Model:= LoadExplorerModel(pDbPath);
    var Edges: TArray<TCommunityEdge>;
    var Nodes:= UnitNodes(Model, Edges);
    for var I:= 0 to High(Nodes) do
      Nodes[I].Name:= Nodes[I].Key;
    R:= FindCommunities(Nodes, Edges, COMMUNITY_LEVEL_UNIT, COMMUNITY_RESOLUTION_ONE, False);
  except
    on E: Exception do
    begin
      pError:= E.Message;
      Exit;
    end;
  end;
  pError:= if R.Computed then '' else R.Note;
  if not R.Computed then Exit;
  var PathOf:= TDictionary<string, Integer>.Create; { RelPath -> unit index }
  var NameCount:= TDictionary<string, Integer>.Create;
  try
    for var U:= 0 to High(Model.Units) do
    begin
      PathOf.AddOrSetValue(Model.Units[U].RelPath, U);
      var Seen: Integer;
      var Key:= Model.Units[U].Name.ToLowerInvariant;
      if not NameCount.TryGetValue(Key, Seen) then Seen:= 0;
      NameCount.AddOrSetValue(Key, Seen + 1);
    end;
    Result:= TDictionary<string, Integer>.Create;
    for var C: TCommunity in R.Communities do
      for var Member: string in C.Members do
      begin
        var U: Integer;
        if not PathOf.TryGetValue(Member, U) then Continue;
        if Model.Units[U].Path <> '' then Result.AddOrSetValue(Model.Units[U].Path.ToLowerInvariant, C.Id);
        var Key:= Model.Units[U].Name.ToLowerInvariant;
        if NameCount[Key] = 1 then Result.AddOrSetValue(Key, C.Id);
      end;
  finally
    NameCount.Free;
    PathOf.Free;
  end;
end;

function ReportCycleGroups(const pDbPath: string): Integer;
begin
  Result:= 0;
  try
    var Ok: Boolean;
    var Store:= OpenReadOnlyStore(pDbPath, Ok, True);
    if Ok then
    begin
      var Groups:= ComputeSccs(Store);
      try
        Result:= Groups.Count;  // dl:ok assignment-narrows@d209 -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
      finally
        Groups.Free;
      end;
    end;
  except
    on Exception do
      Result:= 0;
  end;
end;

function Execute(const pArgs: TCommunityArgs): Integer;
begin
  if not TFile.Exists(pArgs.DbPath) then
    Exit(Usage('database not found: ' + pArgs.DbPath));
  var R: TCommunityResult;
  try
    R:= ProjectCommunities(pArgs.DbPath, pArgs.Level, pArgs.Resolution, pArgs.ExcludeHubs, pArgs.Algorithm,
      pArgs.Stability);
  except
    on E: EExplorerNoUnits do
      Exit(Usage(E.Message));
    on E: Exception do
    begin
      Writeln(ErrOutput, 'ERROR: ' + CVerb + ': ' + E.Message);
      Exit(CExitFail);
    end;
  end;
  var Text: string;
  if pArgs.Json then
    Text:= CommunitiesToJson(R, pArgs.Limit)
  else
  begin
    var Sb:= TStringBuilder.Create;
    try
      AppendCommunitiesText(Sb, R, 0, pArgs.Limit);
      Text:= Sb.ToString;
    finally
      Sb.Free;
    end;
  end;
  if pArgs.OutFile = '' then
  begin
    Write(Text);
    Exit(CExitOk);
  end;
  try
    TFile.WriteAllText(pArgs.OutFile, Text, TEncoding.ASCII);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'ERROR: ' + CVerb + ': cannot write ' + pArgs.OutFile + ': ' + E.Message);
      Exit(CExitFail);
    end;
  end;
  Writeln(ErrOutput, Format('%s: %d communities written to %s', [CVerb, Length(R.Communities), pArgs.OutFile]));
  Result:= CExitOk;
end;

function RunCommunitiesVerb: Integer;
begin
  var Args: TCommunityArgs;
  var Error, BadFlag: string;
  if not ParseCommunityArgs(Args, Error, BadFlag) then
  begin
    if BadFlag <> '' then
    begin
      Writeln(ErrOutput, CVerb + ': ' + Error);
      Writeln(ErrOutput, CUsage);
      Exit(CExitUnknownFlag);
    end;
    Exit(Usage(Error));
  end;
  if Args.ShowHelp then
  begin
    WriteVerbHelp(CVerb);
    Exit(CExitOk);
  end;
  Result:= Execute(Args);
end;

end.
