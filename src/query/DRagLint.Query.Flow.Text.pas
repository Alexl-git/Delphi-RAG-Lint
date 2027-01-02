unit DRagLint.Query.Flow.Text;

{ 2.7 -- the answer of `drag-lint flow` as text and as JSON (schema flow/1). }

interface

uses
  System.JSON
  , DRagLint.Query.Flow.Types
  , DRagLint.Query.Flow.Walk
  ;

/// <summary>One event or message that starts a handler, as text.</summary>
/// <param name="AOrigin">The event.</param>
/// <returns>`timer   TfrmMain.tmrAuto.OnTimer after 500 ms  uMain.dfm:23  (on in the form file)`, without a line break.</returns>
function FlowOriginText(const AOrigin: TFlowOrigin): string;

/// <summary>One event or message that starts a handler, as JSON.</summary>
/// <param name="AOrigin">The event.</param>
/// <returns>A new object with kind, name and what is known of file, line, delay_ms and note; the caller frees it.</returns>
function FlowOriginJson(const AOrigin: TFlowOrigin): TJSONObject;

/// <summary>The tree as text, one link per line, two spaces per step.</summary>
/// <param name="AWalk">A walk after Run.</param>
/// <param name="AOnlyProject">Leaves out the lines about calls and messages that leave the project.</param>
/// <returns>Lines with a line break after each.</returns>
function FlowTreeText(AWalk: TFlowWalk; AOnlyProject: Boolean): string;

/// <summary>One way as text, one step per line.</summary>
/// <param name="APath">The answer of TFlowWalk.Find, not empty.</param>
/// <returns>Lines with a line break after each.</returns>
function FlowPathText(const APath: TArray<TFlowStep>): string;

/// <summary>The places where a search lost the trail.</summary>
/// <param name="AWalk">A walk after Find without an answer.</param>
/// <returns>'' when every target was known.</returns>
function FlowUnknownText(AWalk: TFlowWalk): string;

/// <summary>The tree as JSON.</summary>
/// <param name="AWalk">A walk after Run.</param>
/// <param name="AOnlyProject">Leaves out library_calls and messages_without_handler.</param>
/// <returns>A new object; the caller frees it.</returns>
function FlowTreeJson(AWalk: TFlowWalk; AOnlyProject: Boolean): TJSONObject;

/// <summary>One way as JSON.</summary>
/// <param name="AWalk">The walk that gave the way.</param>
/// <param name="APath">The answer of TFlowWalk.Find; may be empty.</param>
/// <returns>A new object with found, path and, when there is no way, unknown; the caller frees it.</returns>
function FlowPathJson(AWalk: TFlowWalk; const APath: TArray<TFlowStep>): TJSONObject;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.Query.Flow
  ;

const
  SCHEMA = 'flow/1';
  INDENT = '  ';
  GAP = '  ';
  COMMA = ', ';
  ARROW = ' -> ';
  ARROW_BACK = ' <- ';
  BACK = '<- ';
  J_KIND = 'kind';
  J_NOTE = 'note';
  J_DELAY = 'delay_ms';
  STARTED_BY = '  is started by';
  NO_SOURCE = '(nothing in the project starts it)';
  UNREAD = 'not complete: %d routine(s) could not be read: their body was not found, or the file changed since the last index run';
  CANDIDATES = 'candidates, not sure:';
  LEFT_OUT = '%d link(s) of lower confidence left out';
  KIND_WIDTH = 8;
  J_SCHEMA = 'schema';
  J_LINKS = 'links';
  J_NAME = 'name';
  J_FILE = 'file';
  J_LINE = 'line';

function PlaceOf(ARoutine: TFlowRoutine): string;
begin
  Result:= Format('%s:%d', [ExtractFileName(ARoutine.Path), ARoutine.Line]);
end;

{ `frmMain.Timer1 after 1000 ms`, `posted WM_USER + 6` }
function CarrierOf(const ALink: TFlowLink): string;
begin
  Result:= ALink.Via;
  if (ALink.Kind = fkMessage) and (Result <> '') then Result:= (if ALink.Time = ftPosted then 'posted ' else 'sent ') + Result;
  if ALink.DelayMs <> FLOW_NO_DELAY then Result:= Trim(Format('%s after %d ms', [Result, ALink.DelayMs]));
end;

function FlowOriginText(const AOrigin: TFlowOrigin): string;
begin
  Result:= FLOW_KIND_NAMES[AOrigin.Kind].PadRight(KIND_WIDTH) + AOrigin.Name;
  if AOrigin.DelayMs <> FLOW_NO_DELAY then Result:= Result + Format(' after %d ms', [AOrigin.DelayMs]);
  if AOrigin.Path <> '' then Result:= Result + GAP + Format('%s:%d', [ExtractFileName(AOrigin.Path), AOrigin.Line]);
  if AOrigin.Note <> '' then Result:= Result + GAP + '(' + AOrigin.Note + ')';
end;

{ AIsBack: the routine named is the one that starts the routine above. }
function LinkText(AStep: TFlowStep; AIsBack: Boolean = False): string;
begin
  var LLink: TFlowLink:= AStep.Link;
  Result:= FLOW_KIND_NAMES[LLink.Kind].PadRight(KIND_WIDTH);
  var LCarrier: string:= CarrierOf(LLink);
  if LCarrier <> '' then Result:= Result + LCarrier + (if AIsBack then ARROW_BACK else ARROW)
  else if AIsBack then Result:= Result + BACK;
  Result:= Result + (if AStep.Routine <> nil then AStep.Routine.Name + GAP + PlaceOf(AStep.Routine) else if LLink.Target = '' then '?' else LLink.Target);
  Result:= Result + GAP + (if LLink.Sites > 1 then Format('[line %d, x%d]', [LLink.Line, LLink.Sites]) else Format('[line %d]', [LLink.Line]));
  if LLink.Condition <> '' then
    Result:= Result + GAP + (if StartsStr('while ', LLink.Condition) or StartsStr('case ', LLink.Condition) then '' else 'if ') + LLink.Condition;
  if LLink.Confidence in [fcMedium, fcLow] then Result:= Result + GAP + FLOW_CONFIDENCE_NAMES[LLink.Confidence];
  if LLink.Note <> '' then Result:= Result + GAP + '(' + LLink.Note + ')';
  if AStep.First <> nil then
    Result:= Result + GAP + '<< repeated' + (if AStep.First.Parent = nil then ' (the start)' else Format(' (first in %s)', [AStep.First.Parent.Routine.Name]))
  else if AStep.IsOpen then Result:= Result + GAP + '..';
end;

procedure AddTree(AWalk: TFlowWalk; ABuilder: TStringBuilder; AStep: TFlowStep; AOnlyProject: Boolean);
begin
  var LIndent: string:= DupeString(INDENT, AStep.Depth + 1);
  if (AStep.Routine = nil) or (AStep.First <> nil) or AStep.IsOpen and (AStep.Children.Count = 0) then Exit;
  if AStep.Routine.SourceMissing then
    ABuilder.AppendLine(LIndent + '(no body found: the project has none, or the file changed since the last index run)');
  for var LOrigin: TFlowOrigin in AWalk.OriginsOf(AStep.Routine) do ABuilder.AppendLine(LIndent + FlowOriginText(LOrigin));
  var LHasCandidates: Boolean:= False;
  for var LChild: TFlowStep in AStep.Children do
  begin
    LHasCandidates:= LHasCandidates or LChild.Link.IsCandidate;
    if LChild.Link.IsCandidate then Continue;
    ABuilder.AppendLine(LIndent + LinkText(LChild, AWalk.IsBack));
    AddTree(AWalk, ABuilder, LChild, AOnlyProject);
  end;
  { guesses stand apart; the walk does not follow them }
  if LHasCandidates then ABuilder.AppendLine(LIndent + CANDIDATES);
  for var LChild: TFlowStep in AStep.Children do
    if LChild.Link.IsCandidate then ABuilder.AppendLine(LIndent + INDENT + LinkText(LChild, AWalk.IsBack));
  if AOnlyProject or AWalk.IsBack then Exit;
  var LOutside: TFlowOutside:= AStep.Routine.Outside;
  if LOutside.LibraryCalls <> nil then ABuilder.AppendLine(LIndent + 'library '.PadRight(KIND_WIDTH) + string.Join(COMMA, LOutside.LibraryCalls));
  if LOutside.Messages <> nil then
    ABuilder.AppendLine(LIndent + 'message '.PadRight(KIND_WIDTH) + string.Join(COMMA, LOutside.Messages) + GAP + '(no message method in the project)');
end;

function FlowTreeText(AWalk: TFlowWalk; AOnlyProject: Boolean): string;
begin
  var LBuilder: TStringBuilder:= TStringBuilder.Create;
  try
    LBuilder.AppendLine(AWalk.Root.Routine.Name + GAP + PlaceOf(AWalk.Root.Routine) + (if AWalk.IsBack then STARTED_BY else ''));
    AddTree(AWalk, LBuilder, AWalk.Root, AOnlyProject);
    if AWalk.IsBack and (AWalk.Root.Children.Count = 0) and (AWalk.OriginsOf(AWalk.Root.Routine) = nil) then LBuilder.AppendLine(INDENT + NO_SOURCE);
    if AWalk.IsBack and (AWalk.Graph.Unread > 0) then LBuilder.AppendLine(Format(UNREAD, [AWalk.Graph.Unread]));
    if AWalk.IsCut then
      LBuilder.AppendLine(Format('only the first %d links are shown: use a smaller --depth, or start at a routine marked with ".."', [FLOW_MAX_LINKS]));
    if AWalk.LeftOut > 0 then LBuilder.AppendLine(Format(LEFT_OUT, [AWalk.LeftOut]));
    Result:= LBuilder.ToString;
  finally
    LBuilder.Free;
  end;
end;

function FlowPathText(const APath: TArray<TFlowStep>): string;
begin
  Result:= APath[0].Routine.Name + GAP + PlaceOf(APath[0].Routine) + sLineBreak;
  for var I: Integer:= 1 to High(APath) do Result:= Result + DupeString(INDENT, I) + LinkText(APath[I]) + sLineBreak;  // dl:ok concat-in-loop@3fc1 -- REVIEWED 2026-12-25 FLOW28: a handful of short lines
end;

function FlowUnknownText(AWalk: TFlowWalk): string;
begin
  Result:= '';
  for var LStep: TFlowStep in AWalk.Unknown do
    Result:= Result + INDENT + LStep.Parent.Routine.Name + ': ' + LinkText(LStep) + sLineBreak;
end;

function RoutineJson(ARoutine: TFlowRoutine): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair(J_NAME, ARoutine.Name);
  Result.AddPair(J_FILE, ARoutine.Path);
  Result.AddPair(J_LINE, TJSONNumber.Create(ARoutine.Line));
end;

function NamesJson(const ANames: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var LName: string in ANames do Result.Add(LName);
end;

function FlowOriginJson(const AOrigin: TFlowOrigin): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair(J_KIND, FLOW_KIND_NAMES[AOrigin.Kind]);
  Result.AddPair(J_NAME, AOrigin.Name);
  if AOrigin.Path <> '' then Result.AddPair(J_FILE, AOrigin.Path);
  if AOrigin.Line > 0 then Result.AddPair(J_LINE, TJSONNumber.Create(AOrigin.Line));
  if AOrigin.DelayMs <> FLOW_NO_DELAY then Result.AddPair(J_DELAY, TJSONNumber.Create(AOrigin.DelayMs));
  if AOrigin.Note <> '' then Result.AddPair(J_NOTE, AOrigin.Note);
end;

{ `line` is the place in the starting routine, `target` is where the other routine begins; backward `source` is the routine that starts. }
function LinkJson(AStep: TFlowStep; AIsBack: Boolean = False): TJSONObject;
begin
  var LLink: TFlowLink:= AStep.Link;
  Result:= TJSONObject.Create;
  Result.AddPair(J_KIND, FLOW_KIND_NAMES[LLink.Kind]);
  Result.AddPair('confidence', FLOW_CONFIDENCE_NAMES[LLink.Confidence]);
  Result.AddPair('runs', FLOW_TIME_NAMES[LLink.Time]);
  Result.AddPair(J_LINE, TJSONNumber.Create(LLink.Line));
  if AStep.Routine <> nil then Result.AddPair(if AIsBack then 'source' else 'target', RoutineJson(AStep.Routine))
  else
  begin
    Result.AddPair('target', TJSONNull.Create);
    if LLink.Target <> '' then Result.AddPair('written_as', LLink.Target);
  end;
  if LLink.Via <> '' then Result.AddPair('via', LLink.Via);
  if LLink.DelayMs <> FLOW_NO_DELAY then Result.AddPair(J_DELAY, TJSONNumber.Create(LLink.DelayMs));
  if LLink.Condition <> '' then Result.AddPair('condition', LLink.Condition);
  if LLink.Note <> '' then Result.AddPair(J_NOTE, LLink.Note);
  if LLink.IsCandidate then Result.AddPair('candidate', TJSONBool.Create(True));
  if LLink.Sites > 1 then Result.AddPair('sites', TJSONNumber.Create(LLink.Sites));
  if AStep.First <> nil then Result.AddPair('repeated', TJSONBool.Create(True));
  if AStep.IsOpen then Result.AddPair('not_followed', TJSONBool.Create(True));
end;

procedure AddBody(AWalk: TFlowWalk; AObject: TJSONObject; AStep: TFlowStep; AOnlyProject: Boolean);
begin
  if (AStep.Routine = nil) or (AStep.First <> nil) or AStep.IsOpen and (AStep.Children.Count = 0) then Exit;
  if AStep.Routine.SourceMissing then AObject.AddPair('no_body', TJSONBool.Create(True));
  var LOrigins: TArray<TFlowOrigin>:= AWalk.OriginsOf(AStep.Routine);
  if LOrigins <> nil then
  begin
    var LStarts: TJSONArray:= TJSONArray.Create;
    AObject.AddPair('starts', LStarts);
    for var LOrigin: TFlowOrigin in LOrigins do LStarts.AddElement(FlowOriginJson(LOrigin));
  end;
  var LLinks: TJSONArray:= TJSONArray.Create;
  AObject.AddPair(J_LINKS, LLinks);
  for var LChild: TFlowStep in AStep.Children do
  begin
    var LItem: TJSONObject:= LinkJson(LChild, AWalk.IsBack);
    LLinks.AddElement(LItem);
    AddBody(AWalk, LItem, LChild, AOnlyProject);
  end;
  if AOnlyProject or AWalk.IsBack then Exit;
  if AStep.Routine.Outside.LibraryCalls <> nil then AObject.AddPair('library_calls', NamesJson(AStep.Routine.Outside.LibraryCalls));
  if AStep.Routine.Outside.Messages <> nil then AObject.AddPair('messages_without_handler', NamesJson(AStep.Routine.Outside.Messages));
end;

function FlowTreeJson(AWalk: TFlowWalk; AOnlyProject: Boolean): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair(J_SCHEMA, SCHEMA);
  Result.AddPair(if AWalk.IsBack then 'to' else 'from', RoutineJson(AWalk.Root.Routine));
  if AWalk.IsBack and (AWalk.Graph.Unread > 0) then Result.AddPair('routines_not_read', TJSONNumber.Create(AWalk.Graph.Unread));
  Result.AddPair('truncated', TJSONBool.Create(AWalk.IsCut));
  if AWalk.LeftOut > 0 then Result.AddPair('left_out', TJSONNumber.Create(AWalk.LeftOut));
  AddBody(AWalk, Result, AWalk.Root, AOnlyProject);
end;

function FlowPathJson(AWalk: TFlowWalk; const APath: TArray<TFlowStep>): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair(J_SCHEMA, SCHEMA);
  Result.AddPair('from', RoutineJson(AWalk.Root.Routine));
  Result.AddPair('found', TJSONBool.Create(APath <> nil));
  var LPath: TJSONArray:= TJSONArray.Create;
  Result.AddPair('path', LPath);
  for var I: Integer:= 1 to High(APath) do LPath.AddElement(LinkJson(APath[I]));
  if APath <> nil then Exit;
  var LUnknown: TJSONArray:= TJSONArray.Create;
  Result.AddPair('unknown', LUnknown);
  for var LStep: TFlowStep in AWalk.Unknown do
  begin
    var LItem: TJSONObject:= LinkJson(LStep);
    LItem.AddPair('in', RoutineJson(LStep.Parent.Routine));
    LUnknown.AddElement(LItem);
  end;
end;

end.
