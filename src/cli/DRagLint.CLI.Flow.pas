unit DRagLint.CLI.Flow;

{ 2.7 -- the verb `drag-lint flow`: what can run after a routine. }

interface

uses
  DRagLint.CLI.Common
  ;

/// <summary>Prints what can run after a routine, through calls and run-time links, or the way to one target.</summary>
/// <param name="AArgs">CallFrom = --from, RenameTo = --to, Depth when DepthGiven, OnlyProject, AsJson, DbPath.</param>
/// <returns>0; 1 when --to is given and no way leads there; 2 for a usage error, an unknown or ambiguous name, or an index
/// that cannot be read.</returns>
/// <remarks>Read-only: opens the index without write access and reads the sources.</remarks>
function DoFlow(const AArgs: TArgs): Integer;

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
  ;

const
  EXIT_OK = 0;
  EXIT_NO_WAY = 1;
  EXIT_USAGE = 2;
  DOT = '.';
  USAGE = 'Usage: drag-lint flow --from <name> [--to <name>] [--depth N] [--only-project] [--json] --db PATH';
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

function DoFlow(const AArgs: TArgs): Integer;
var
  LIsOpen: Boolean;
  LFrom, LTo: TArray<Int64>;
begin
  Result:= EXIT_USAGE;
  if (AArgs.CallFrom = '') or AArgs.DepthGiven and (StrToIntDef(AArgs.DepthRaw, 0) < 1) then
  begin
    Writeln(USAGE);
    Exit;
  end;
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit;
  end;
  var LStore: ISymbolStore:= OpenReadOnlyStore(AArgs.DbPath, LIsOpen);
  if not LIsOpen or not Named(AArgs, LStore, AArgs.CallFrom, True, LFrom) then Exit;
  if (AArgs.RenameTo <> '') and not Named(AArgs, LStore, AArgs.RenameTo, False, LTo) then Exit;
  var LGraph: TFlowGraph:= TFlowGraph.Create(LStore);
  var LWalk: TFlowWalk:= TFlowWalk.Create(LGraph);
  try
    if LTo <> nil then Exit(RunSearch(AArgs, LWalk, LFrom[0], LTo));
    LWalk.Run(LFrom[0], if AArgs.DepthGiven then AArgs.Depth else FLOW_DEFAULT_DEPTH);
    if AArgs.AsJson then Answer(AArgs, FlowTreeJson(LWalk, AArgs.OnlyProject))
    else Write(FlowTreeText(LWalk, AArgs.OnlyProject));
    Result:= EXIT_OK;
  finally
    LWalk.Free;
    LGraph.Free;
  end;
end;

end.
