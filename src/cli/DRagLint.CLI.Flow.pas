unit DRagLint.CLI.Flow;

{ 2.7 -- the verb `drag-lint flow`: what can run after a routine. }

interface

uses
  DRagLint.CLI.Common
  ;

/// <summary>Prints what can run after a routine, through calls and run-time links, or the way to one target; with --deadlocks where
/// threads of the project can wait for each other for ever.</summary>
/// <param name="AArgs">Deadlocks, or CallFrom = --from, RenameTo = --to (without --from: what starts it), Depth when DepthGiven, OnlyProject, AsJson, DbPath.</param>
/// <returns>0; 1 when --to is given and no way leads there; 2 for a usage error, an unknown or ambiguous name, or an index
/// that cannot be read.</returns>
/// <remarks>Read-only: opens the index without write access and reads the sources.</remarks>
function DoFlow(const AArgs: TArgs): Integer;

/// <summary>call-path --run-time: the shortest way over calls and run-time links.</summary>
/// <param name="AArgs">CallFrom = --from, RenameTo = --to, MaxDepth, AsJson, DbPath.</param>
/// <returns>0; 1 when there is no way; 2 for a usage error, an unknown name or an index that cannot be read.</returns>
/// <remarks>Read-only. The JSON is that of call-path with one more field, links; conditional is there too.</remarks>
function DoFlowPath(const AArgs: TArgs): Integer;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.JSON
  , System.Generics.Collections
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , DRagLint.Core.JsonFile
  , DRagLint.Query.CallPath
  , DRagLint.Query.Flow
  , DRagLint.Query.Flow.Walk
  , DRagLint.Query.Flow.Text
  , DRagLint.Query.Flow.Types  // dl:unit DRagLint.Query.Flow.Types accepted -- the cell kinds of the answer are declared with its records
  , DRagLint.Query.Flow.Route
  , DRagLint.Query.Flow.Deadlocks
  , DRagLint.V270.CallPaths
  , DRagLint.CLI.PathConditions
  ;

const
  EXIT_OK = 0;
  EXIT_NO_WAY = 1;
  EXIT_USAGE = 2;
  DOT = '.';
  USAGE = 'Usage: drag-lint flow --from <name> [--to <name>] [--depth N] [--min-confidence high|medium|low] [--only-project] [--json] --db PATH' + sLineBreak +
    '       drag-lint flow --to <name> [--depth N] [--min-confidence high|medium|low] [--json] --db PATH   (what starts it, back to the timer, event or message)' + sLineBreak +
    '       drag-lint flow --deadlocks [--json] --db PATH';
  ONLY_DEADLOCKS = '--deadlocks looks at the whole project; it takes only --json and --db';
  ROUTINE_KINDS = [skProcedure, skFunction, skMethod, skConstructor, skDestructor];

{ The routines a name means: a bare or qualified name, or the end of a qualified name in any case. }
function RoutinesNamed(const AStore: ISymbolStore; const AName: string): TArray<TSymbol>;
begin
  Result:= nil;
  for var LId: Int64 in ResolveCallPathEndpoint(AStore, AName) do
  begin
    var LSymbol: TSymbol:= AStore.GetSymbolById(LId);
    if LSymbol.Kind in ROUTINE_KINDS then Result:= Result + [LSymbol];
  end;
  if Result <> nil then Exit;
  for var LSymbol: TSymbol in AStore.FindSymbolsByNameOfKinds(AName.Substring(AName.LastIndexOf(DOT) + 1), ROUTINE_KINDS, True) do
    if SameText(LSymbol.QualifiedName, AName) or EndsText(DOT + AName, LSymbol.QualifiedName) then Result:= Result + [LSymbol];
  { the name of a program stands for its main block }
  if Result = nil then Result:= AStore.FindSymbolsByNameOfKinds(AName, [skProgram], True);
end;

{ A component or an event stands for its handler: TfrmMain.tmrAuto. One handler can have several events. }
function HandlerNamed(const AArgs: TArgs; AGraph: TFlowGraph; const AName: string; out AOrigin: TFlowOrigin): Boolean;
begin
  AOrigin:= Default(TFlowOrigin);
  var LFound: TArray<TFlowOrigin>:= AGraph.OriginsNamed(AName);
  var LLines: TArray<string>:= [Format('%d events are named %s; give the class and the event:', [Length(LFound), AName])];
  var LIsOne: Boolean:= LFound <> nil;
  for var LOrigin: TFlowOrigin in LFound do
  begin
    LIsOne:= LIsOne and (LOrigin.HandlerId = LFound[0].HandlerId);
    LLines:= LLines + ['  ' + FlowOriginText(LOrigin)];
  end;
  if LIsOne then AOrigin:= LFound[0]
  else ReportNotFound(AArgs, if LFound = nil then Format('routine not found: %s', [AName]) else string.Join(sLineBreak, LLines));
  Result:= LIsOne;
end;

{ Fails with a message when nothing has the name, or several routines do. Overloads share one name: the search takes all,
  a start needs one. }
function Named(const AArgs: TArgs; const AStore: ISymbolStore; const AName: string; AOnlyOne: Boolean; out AIds: TArray<Int64>): Boolean;
begin
  AIds:= nil;
  var LFound: TArray<TSymbol>:= RoutinesNamed(AStore, AName);
  for var LSymbol: TSymbol in LFound do AIds:= AIds + [LSymbol.Id];
  if LFound = nil then ReportNotFound(AArgs, Format('routine not found: %s', [AName]))
  else if AOnlyOne and (Length(LFound) > 1) then
  begin
    var LText: string:= Format('%d routines are named %s; give the qualified name, or the unit and line:', [Length(LFound), AName]);
    for var LSymbol: TSymbol in LFound do
      LText:= LText + sLineBreak + Format('  %s  line %d%s', [LSymbol.QualifiedName, LSymbol.StartLine, LSymbol.Signature.Insert(0, '  ')]);  // dl:ok concat-in-loop@fe2f -- REVIEWED 2026-12-25 FLOW28: a handful of short lines
    ReportNotFound(AArgs, LText);
  end;
  Result:= (LFound <> nil) and not (AOnlyOne and (Length(LFound) > 1));
end;

{ One routine: by its name, or by the component event it handles; then AOrigin has a HandlerId. }
function StartNamed(const AArgs: TArgs; const AStore: ISymbolStore; AGraph: TFlowGraph; const AName: string; out AId: Int64;
  out AOrigin: TFlowOrigin): Boolean;
var
  LIds: TArray<Int64>;
begin
  AOrigin:= Default(TFlowOrigin);
  if RoutinesNamed(AStore, AName) = nil then
  begin
    Result:= HandlerNamed(AArgs, AGraph, AName, AOrigin);
    AId:= AOrigin.HandlerId;
    Exit;
  end;
  Result:= Named(AArgs, AStore, AName, True, LIds);
  AId:= if Result then LIds[0] else 0;
end;

procedure Answer(const AArgs: TArgs; AObject: TJSONObject);
begin
  try
    AddStalenessPairs(AObject, AArgs.DbPath);
    Writeln(JsonDocText(AObject));
  finally
    AObject.Free;  // dl:ok free-of-parameter@dac8 -- REVIEWED 2026-12-25 FLOW28: takes ownership of a new object, every call builds it in the argument
  end;
end;

function RunSearch(const AArgs: TArgs; AWalk: TFlowWalk; AFromId: Int64; const ATargets: TArray<Int64>): Integer;
begin
  var LDepth: Integer:= if AArgs.DepthGiven then AArgs.Depth else FLOW_DEFAULT_SEARCH_DEPTH;
  var LPath: TArray<TFlowStep>:= AWalk.Find(AFromId, ATargets, LDepth);
  Result:= if LPath = nil then EXIT_NO_WAY else EXIT_OK;
  if AArgs.AsJson then
  begin
    Answer(AArgs, FlowPathJson(AWalk, LPath));
    Exit;
  end;
  if LPath <> nil then
  begin
    Write(FlowPathText(LPath));
    Exit;
  end;
  Writeln(Format('no way from %s to %s within %d steps', [AArgs.CallFrom, AArgs.RenameTo, LDepth]));
  var LUnknown: string:= FlowUnknownText(AWalk);
  if LUnknown = '' then Exit;
  Writeln('targets on the way that are only known at run time:');
  Write(LUnknown);
end;

{ --min-confidence; without it all links are listed. }
function ReadLowest(const AArgs: TArgs; out ALowest: TFlowConfidence): Boolean;
begin
  ALowest:= fcLow;
  Result:= AArgs.MinConfidence = '';
  for var LWord: TFlowConfidence:= fcHigh to fcLow do
    if SameText(AArgs.MinConfidence, FLOW_CONFIDENCE_NAMES[LWord]) then
    begin
      ALowest:= LWord;
      Exit(True);
    end;
  if not Result then Writeln(Format('--min-confidence takes high, medium or low, not %s', [AArgs.MinConfidence]));
end;

function HasDb(const AArgs: TArgs): Boolean;
begin
  Result:= FileExists(AArgs.DbPath);
  if not Result then Writeln(Format('Database not found: %s', [AArgs.DbPath]));
end;

{ --deadlocks: about the whole project, so none of the options about one start go with it. }
function DoDeadlocks(const AArgs: TArgs): Integer;
var
  LIsOpen: Boolean;
begin
  Result:= EXIT_USAGE;
  if (AArgs.CallFrom <> '') or (AArgs.RenameTo <> '') or AArgs.DepthGiven or (AArgs.MinConfidence <> '') or AArgs.OnlyProject then
  begin
    Writeln(ONLY_DEADLOCKS);
    Exit;
  end;
  if not HasDb(AArgs) then Exit;
  var LStore: ISymbolStore:= OpenReadOnlyStore(AArgs.DbPath, LIsOpen);
  if not LIsOpen then Exit;
  var LPaths: TCallPaths:= ProjectPaths(LStore);
  try
    var LReport: TDeadlockReport:= FindDeadlocks(LPaths);
    if AArgs.AsJson then Answer(AArgs, LReport.Json) else Write(LReport.Text);
    Result:= EXIT_OK;
  finally
    LPaths.Free;
  end;
end;

function RunFlow(const AArgs: TArgs): Integer;
var
  LLowest: TFlowConfidence;
  LIsOpen: Boolean;
  LStart, LEnd: Int64;
  LOrigin, LEndOrigin: TFlowOrigin;
  LTo: TArray<Int64>;
begin
  Result:= EXIT_USAGE;
  if (AArgs.CallFrom = '') and (AArgs.RenameTo = '') or AArgs.DepthGiven and (StrToIntDef(AArgs.DepthRaw, 0) < 1) then
  begin
    Writeln(USAGE);
    Exit;
  end;
  if not ReadLowest(AArgs, LLowest) or not HasDb(AArgs) then Exit;
  var LStore: ISymbolStore:= OpenReadOnlyStore(AArgs.DbPath, LIsOpen);
  if not LIsOpen then Exit;
  var LGraph: TFlowGraph:= TFlowGraph.Create(LStore);
  var LWalk: TFlowWalk:= TFlowWalk.Create(LGraph);
  try
    LWalk.Lowest:= LLowest;
    var LDepth: Integer:= if AArgs.DepthGiven then AArgs.Depth else FLOW_DEFAULT_DEPTH;
    var LIsBack: Boolean:= AArgs.CallFrom = '';
    if not StartNamed(AArgs, LStore, LGraph, if LIsBack then AArgs.RenameTo else AArgs.CallFrom, LStart, LOrigin) then Exit;
    if not LIsBack and (AArgs.RenameTo <> '') then
    begin
      { overloads share one name: the search takes all }
      if RoutinesNamed(LStore, AArgs.RenameTo) <> nil then
      begin
        if not Named(AArgs, LStore, AArgs.RenameTo, False, LTo) then Exit;
      end
      else if StartNamed(AArgs, LStore, LGraph, AArgs.RenameTo, LEnd, LEndOrigin) then LTo:= [LEnd]
      else Exit;
      Exit(RunSearch(AArgs, LWalk, LStart, LTo));
    end;
    if LIsBack then LWalk.RunBack(LStart, LDepth) else LWalk.Run(LStart, LDepth);
    Result:= if LIsBack and (LWalk.Root.Children.Count = 0) and (LWalk.OriginsOf(LWalk.Root.Routine) = nil) then EXIT_NO_WAY else EXIT_OK;
    if AArgs.AsJson then
    begin
      var LObject: TJSONObject:= FlowTreeJson(LWalk, AArgs.OnlyProject);
      if LOrigin.HandlerId <> 0 then LObject.AddPair('start', FlowOriginJson(LOrigin));
      Answer(AArgs, LObject);
      Exit;
    end;
    if LOrigin.HandlerId <> 0 then Writeln(FlowOriginText(LOrigin) + ' runs');
    Write(FlowTreeText(LWalk, AArgs.OnlyProject));
  finally
    LWalk.Free;
    LGraph.Free;
  end;
end;

function DoFlow(const AArgs: TArgs): Integer;
begin
  Result:= if AArgs.Deadlocks then DoDeadlocks(AArgs) else RunFlow(AArgs);
end;

function DoFlowPath(const AArgs: TArgs): Integer;
var
  LIsOpen: Boolean;
  LFrom, LTo: TArray<Int64>;
begin
  Result:= EXIT_USAGE;
  if (AArgs.CallFrom = '') or (AArgs.RenameTo = '') or AArgs.CallsOnly then
  begin
    Writeln('Usage: drag-lint call-path --from A --to B --run-time [--max-depth N] [--json] --db PATH   (not with --calls-only)');
    Exit;
  end;
  if not HasDb(AArgs) then Exit;
  var LStore: ISymbolStore:= OpenReadOnlyStore(AArgs.DbPath, LIsOpen);
  if not LIsOpen or not Named(AArgs, LStore, AArgs.CallFrom, False, LFrom) or not Named(AArgs, LStore, AArgs.RenameTo, False, LTo) then Exit;
  var LDepth: Integer:= if AArgs.MaxDepth <= 0 then CALL_PATH_DEFAULT_DEPTH else AArgs.MaxDepth;
  var LRoute: TFlowRoute:= FindFlowRoute(LStore, LFrom, LTo, LDepth);
  Result:= if LRoute.Names = nil then EXIT_NO_WAY else EXIT_OK;
  var LConditions: TArray<TPathCondition>:= ConditionsOnPath(AArgs.DbPath, LStore, LRoute.CallIds, AArgs.CallsOnly);
  if AArgs.AsJson then
  begin
    var LObject: TJSONObject:= TJSONObject.Create;
    LObject.AddPair('found', TJSONBool.Create(LRoute.Names <> nil));
    var LNames: TJSONArray:= TJSONArray.Create;
    for var LName: string in LRoute.Names do LNames.Add(LName);
    LObject.AddPair('path', LNames);
    LObject.AddPair('links', LRoute.LinksJson);
    LObject.AddPair('conditional', PathConditionsJson(LConditions));
    Answer(AArgs, LObject);
    Exit;
  end;
  if LRoute.Names = nil then
  begin
    Writeln(Format('no path from %s to %s (within max-depth %d)', [AArgs.CallFrom, AArgs.RenameTo, LDepth]));
    Exit;
  end;
  Writeln(string.Join(' -> ', LRoute.Names));
  for var LLink: TFlowLink in LRoute.Links do
    if LLink.Kind <> fkCall then Writeln(Format('  %s %s  [line %d]  %s', [FLOW_KIND_NAMES[LLink.Kind], LLink.Via, LLink.Line, FLOW_CONFIDENCE_NAMES[LLink.Confidence]]));
  for var LCondition: TPathCondition in LConditions do Writeln(LCondition.Line);
end;
end.
