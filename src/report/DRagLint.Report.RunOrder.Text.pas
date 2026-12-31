unit DRagLint.Report.RunOrder.Text;

{ drag-lint 2.14 -- lane STARTEND314: run-order as text and as JSON. Pure: the report in, one text out. }

interface

uses
  DRagLint.Report.RunOrder, DRagLint.Report.RunOrder.Code;

const
  /// <summary>The schema name in the JSON form.</summary>
  RUN_ORDER_SCHEMA = 'run-order/1';

type
  /// <summary>Which end of the run is wanted.</summary>
  TRunOrderSide = (rsStart, rsEnd);

/// <summary>One side of the report as text.</summary>
/// <param name="pReport">The report.</param>
/// <param name="pSide">Program start or program end.</param>
/// <param name="pOwnOnly">True leaves out the units that are not the project's own.</param>
/// <returns>Lines with CRLF. Every place is written file(line), which the IDE's message view and terminals can open.</returns>
/// <summary>Counts the marks of some steps.</summary>
/// <param name="pSteps">The steps.</param>
/// <param name="pWarnings">Marks for which the source shows a use after the end.</param>
/// <param name="pNotes">The other ones.</param>
procedure CountMarks(const pSteps: TArray<TRunStep>; out pWarnings, pNotes: Integer);

function RunOrderText(const pReport: TRunOrderReport; pSide: TRunOrderSide; pOwnOnly: Boolean): string;

/// <summary>One side of the report as one JSON document (schema run-order/1).</summary>
/// <param name="pReport">The report.</param>
/// <param name="pSide">Program start or program end.</param>
/// <param name="pOwnOnly">As for RunOrderText.</param>
/// <returns>Formatted JSON.</returns>
function RunOrderJson(const pReport: TRunOrderReport; pSide: TRunOrderSide; pOwnOnly: Boolean): string;

/// <summary>Does a step belong into an answer about the project's own units?</summary>
/// <param name="pStep">The step.</param>
/// <param name="pOwnOnly">False = every step does.</param>
/// <returns>True for a step of the project, of Windows or the RTL around the units, and for one with a mark.</returns>
function IsShown(const pStep: TRunStep; pOwnOnly: Boolean): Boolean;
/// <param name="pAction">The action.</param>
/// <returns>It in words, e.g. 'frees GCache' or 'calls Log(...)'.</returns>
function ActionText(const pAction: TCodeAction): string;

/// <summary>Why the content of a call is not listed, for the end of its line.</summary>
/// <param name="pAction">The action.</param>
/// <returns>'' when it is listed, and when no source was found: the limits count those.</returns>
function StopText(const pAction: TRunAction): string;

/// <summary>What one side of the report does not follow, for the limits.</summary>
/// <param name="pReport">The report.</param>
/// <param name="pSide">Program start or program end.</param>
/// <returns>One sentence for the depth and one for each reason that occurs, with its number.</returns>
function NotFollowedTexts(const pReport: TRunOrderReport; pSide: TRunOrderSide): TArray<string>;

/// <param name="pStep">The step.</param>
/// <returns>Unit, class and what runs, e.g. 'uCache: finalization'.</returns>
function StepText(const pStep: TRunStep): string;

/// <param name="pSide">The side.</param>
/// <returns>'Program start' or 'Program end'.</returns>
function SideTitle(pSide: TRunOrderSide): string;

const
  /// <summary>The kinds as JSON writes them.</summary>
  STEP_KINDS: array [TRunStepKind] of string = ('system', 'class-constructor', 'initialization', 'main', 'application-run',
    'exit-procedure', 'finalization', 'unit-variables', 'class-destructor');
  /// <summary>The marks as JSON writes them.</summary>
  MARK_KINDS: array [TRunMarkKind] of string = ('thread-not-waited-for', 'used-after-finalization', 'hook-not-removed');

implementation

uses
  System.SysUtils, System.JSON, DRagLint.Report.RunOrder.Units;

const
  ACTION_KINDS: array [TCodeActionKind] of string = ('call', 'free', 'clear', 'assign');
  VALUE_MAX = 60;
  { 'followed' is not written }
  STOP_KINDS: array [TRunStop] of string = ('', 'depth', 'listed-before', 'delphi-source', 'no-source');
  STEP_INDENT = 8;
  LEVEL_INDENT = 4;

function SideTitle(pSide: TRunOrderSide): string;
begin
  Result:= if pSide = rsStart then 'Program start' else 'Program end';
end;

function IsShown(const pStep: TRunStep; pOwnOnly: Boolean): Boolean;
begin
  Result:= not pOwnOnly or pStep.IsOwn or (pStep.Kind = rkSystem) or (pStep.Marks <> nil);
end;
function Shortened(const pText: string): string;
begin
  Result:= if Length(pText) > VALUE_MAX then Copy(pText, 1, VALUE_MAX) + '...' else pText;
end;

function ActionText(const pAction: TCodeAction): string;
begin
  case pAction.Kind of
    caFree : Result:= 'frees ' + Shortened(if pAction.Value = '' then pAction.Target else pAction.Target + ' (' + pAction.Value + ')');
    caClear: Result:= 'sets ' + pAction.Target + ' to nil';
    caAssign: Result:= 'sets ' + pAction.Target + ' := ' + Shortened(pAction.Value);
  else
    Result:= 'calls ' + pAction.Target + (if pAction.Value = '' then '' else '(' + Shortened(pAction.Value) + ')');
  end;
end;

function StopText(const pAction: TRunAction): string;
begin
  case pAction.Stop of
    rsTooDeep: Result:= 'not followed: deeper than --depth';
    rsListedBefore: Result:= 'listed above';
    rsInsideDelphi: Result:= 'not followed: called inside Delphi''s own code';
  else
    Result:= '';
  end;
end;

function NotFollowedTexts(const pReport: TRunOrderReport; pSide: TRunOrderSide): TArray<string>;
const
  NAMES_SHOWN = 20;
begin
  var Open: TRunNotFollowed:= if pSide = rsStart then pReport.StartNotFollowed else pReport.EndNotFollowed;
  Result:= [Format('Calls are followed %d deep (--depth 1 to %d).', [pReport.Depth, MAX_CALL_DEPTH])];
  if Open.Calls[rsTooDeep] > 0 then
  begin
    var Names: string:= string.Join(', ', Copy(Open.TooDeep, 0, NAMES_SHOWN));
    if Length(Open.TooDeep) > NAMES_SHOWN then Names:= Format('%s and %d more', [Names, Length(Open.TooDeep) - NAMES_SHOWN]);
    Result:= Result + [Format('Not followed, deeper than that: %d call(s) of %d routine(s): %s.', [Open.Calls[rsTooDeep], Length(Open.TooDeep), Names])];
  end;
  if Open.Calls[rsInsideDelphi] > 0 then
    Result:= Result + [Format('Not followed, called by a routine of Delphi''s own sources: %d call(s).', [Open.Calls[rsInsideDelphi]])];
  if Open.Calls[rsNotFound] > 0 then
    Result:= Result + [Format('Not followed, no source found: %d call(s): methods called through an object, routines of Windows and of units without source.', [Open.Calls[rsNotFound]])];
  if Open.LeftOut > 0 then Result:= Result + [Format('Left out of long routines, and not followed: %d action(s).', [Open.LeftOut])];
end;

function StepText(const pStep: TRunStep): string;
begin
  Result:= if pStep.UnitName = '' then pStep.Title else pStep.UnitName + ': ' + pStep.Title;
  if pStep.Subject <> '' then Result:= Result + ' ' + pStep.Subject;
end;

function Place(const pFile: string; pLine: Integer): string;
begin
  Result:= if pFile = '' then '' else if pLine > 0 then Format('%s(%d)', [pFile, pLine]) else pFile;
end;

procedure CountMarks(const pSteps: TArray<TRunStep>; out pWarnings, pNotes: Integer);
begin
  pWarnings:= 0;
  pNotes:= 0;
  for var Step: TRunStep in pSteps do
    for var Mark: TRunMark in Step.Marks do
      if Mark.IsWarning then Inc(pWarnings) else Inc(pNotes);
end;

function RunOrderText(const pReport: TRunOrderReport; pSide: TRunOrderSide; pOwnOnly: Boolean): string;
var
  Text: TStringBuilder;
  Number, Warnings, Notes: Integer;

  procedure Line(const pLine: string);
  begin
    Text.Append(pLine).Append(sLineBreak);
  end;

  { What a stretch does; what a called routine does stands below its call. }
  procedure AddActions(const pActions: TArray<TRunAction>; pIndent: Integer);
  begin
    var Blanks: string:= StringOfChar(' ', pIndent);
    for var Action: TRunAction in pActions do
    begin
      var Stop: string:= StopText(Action);
      Line(Format('%s%s  %s%s', [Blanks, ActionText(Action.Action), Place(Action.FileName, Action.Action.Line), if Stop = '' then '' else '  [' + Stop + ']']));
      AddActions(Action.Inner, pIndent + LEVEL_INDENT);
      if Action.LeftOut > 0 then Line(Format('%s.. and %d more action(s)', [Blanks + StringOfChar(' ', LEVEL_INDENT), Action.LeftOut]));
    end;
  end;

  { The marks of one weight; nothing when there are none. }
  procedure AddMarks(const pSteps: TArray<TRunStep>; pWarnings: Boolean; const pTitle: string);
  begin
    var HasTitle: Boolean:= False;
    for var I: Integer:= 0 to High(pSteps) do
      for var Mark: TRunMark in pSteps[I].Marks do
      begin
        if Mark.IsWarning <> pWarnings then Continue;
        if not HasTitle then Line('');
        if not HasTitle then Line(pTitle);
        HasTitle:= True;
        Line(Format('  step %d  [%s] %s: %s', [I + 1, MARK_KINDS[Mark.Kind], Place(Mark.FileName, Mark.Line), Mark.Text]));
      end;
  end;

begin
  Text:= TStringBuilder.Create;
  try
    var Steps: TArray<TRunStep>:= if pSide = rsStart then pReport.StartSteps else pReport.EndSteps;
    Line(Format('%s of %s  (%s, %s%s)', [SideTitle(pSide), pReport.ProgramFile, pReport.Platform_, pReport.Config,
      if pReport.Defines = nil then '' else ', defines ' + string.Join(';', pReport.Defines)]));
    CountMarks(Steps, Warnings, Notes);
    Line(Format('%d units, %d without source; %d steps, %d warning(s), %d note(s). %s', [Length(pReport.UnitNames), Length(pReport.WithoutSource), Length(Steps),
      Warnings, Notes, if pReport.HasRun then 'The main block calls Application.Run.' else 'The main block does not call Application.Run: it counts as a whole.']));
    AddMarks(Steps, True, 'WARNINGS (the source shows a use after the end; look here first)');
    AddMarks(Steps, False, 'NOTES (still there at the end; no harm is shown)');
    Line('');
    Line('STEPS (in the order of the run)');
    Number:= 0;
    for var Step: TRunStep in Steps do
    begin
      Inc(Number);
      if not IsShown(Step, pOwnOnly) then Continue;
      Line(Format('%5d%s %s%s', [Number, if Step.Certain then ' ' else '?', StepText(Step), if Step.FileName = '' then '' else '  ' + Place(Step.FileName, Step.Line)]));
      if Step.Note <> '' then Line('        ' + Step.Note);
      for var Mark: TRunMark in Step.Marks do Line(Format('      %s [%s] %s  %s', [if Mark.IsWarning then '! warning' else '- note', MARK_KINDS[Mark.Kind], Mark.Text, Place(Mark.FileName, Mark.Line)]));
      AddActions(Step.Actions, STEP_INDENT);
    end;
    Line('');
    Line('LIMITS');
    for var Limit: string in NotFollowedTexts(pReport, pSide) + pReport.Limits do Line('  ' + Limit);
    Line('  A step with "?" may be missing in the run or stand at another place.');
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function StringsJson(const pTexts: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Text: string in pTexts do Result.Add(Text);
end;

function ActionsJson(const pActions: TArray<TRunAction>): TJSONArray; forward;

function ActionJson(const pAction: TRunAction): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('kind', ACTION_KINDS[pAction.Action.Kind]).AddPair('target', pAction.Action.Target);
  if pAction.Action.Value <> '' then Result.AddPair('value', pAction.Action.Value);
  Result.AddPair('line', TJSONNumber.Create(pAction.Action.Line));
  if pAction.Stop <> rsFollowed then Result.AddPair('not_followed', STOP_KINDS[pAction.Stop]);
  if pAction.CalledFile = '' then Exit;
  Result.AddPair('called_file', pAction.CalledFile).AddPair('called_line', TJSONNumber.Create(pAction.CalledLine));
  if pAction.Stop = rsFollowed then Result.AddPair('does', ActionsJson(pAction.Inner));
  if pAction.LeftOut > 0 then Result.AddPair('left_out', TJSONNumber.Create(pAction.LeftOut));
end;

function ActionsJson(const pActions: TArray<TRunAction>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Action: TRunAction in pActions do Result.AddElement(ActionJson(Action));
end;

function NotFollowedJson(const pOpen: TRunNotFollowed): TJSONObject;
begin
  Result:= TJSONObject.Create;
  for var Stop: TRunStop:= Succ(rsFollowed) to High(TRunStop) do Result.AddPair(STOP_KINDS[Stop], TJSONNumber.Create(pOpen.Calls[Stop]));
  Result.AddPair('left-out', TJSONNumber.Create(pOpen.LeftOut)).AddPair('below-depth', StringsJson(pOpen.TooDeep));
end;
function StepJson(const pStep: TRunStep; pNumber: Integer): TJSONObject;
var
  Marks: TJSONArray;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('step', TJSONNumber.Create(pNumber)).AddPair('kind', STEP_KINDS[pStep.Kind]).AddPair('title', pStep.Title);
  Result.AddPair('unit', pStep.UnitName).AddPair('subject', pStep.Subject).AddPair('file', pStep.FileName);
  Result.AddPair('line', TJSONNumber.Create(pStep.Line)).AddPair('own', TJSONBool.Create(pStep.IsOwn));
  Result.AddPair('content_known', TJSONBool.Create(pStep.ContentKnown)).AddPair('certain', TJSONBool.Create(pStep.Certain)).AddPair('note', pStep.Note);
  Result.AddPair('actions', ActionsJson(pStep.Actions));
  Marks:= TJSONArray.Create;
  Result.AddPair('marks', Marks);
  for var Mark: TRunMark in pStep.Marks do
    Marks.AddElement(TJSONObject.Create.AddPair('kind', MARK_KINDS[Mark.Kind]).AddPair('severity', if Mark.IsWarning then 'warning' else 'note').AddPair('text', Mark.Text).AddPair('file', Mark.FileName)
      .AddPair('line', TJSONNumber.Create(Mark.Line)));
end;

function RunOrderJson(const pReport: TRunOrderReport; pSide: TRunOrderSide; pOwnOnly: Boolean): string;
var
  Number: Integer;
  Steps: TArray<TRunStep>;
begin
  Steps:= if pSide = rsStart then pReport.StartSteps else pReport.EndSteps;
  var Root: TJSONObject:= TJSONObject.Create;
  try
    Root.AddPair('schema', RUN_ORDER_SCHEMA).AddPair('side', if pSide = rsStart then 'start' else 'end').AddPair('program', pReport.ProgramFile);
    Root.AddPair('platform', pReport.Platform_).AddPair('config', pReport.Config).AddPair('defines', StringsJson(pReport.Defines));
    Root.AddPair('application_run', TJSONBool.Create(pReport.HasRun)).AddPair('units', StringsJson(pReport.UnitNames));
    Root.AddPair('units_without_source', StringsJson(pReport.WithoutSource)).AddPair('depth', TJSONNumber.Create(pReport.Depth));
    Root.AddPair('not_followed', NotFollowedJson(if pSide = rsStart then pReport.StartNotFollowed else pReport.EndNotFollowed));
    var List: TJSONArray:= TJSONArray.Create;
    Root.AddPair('steps', List);
    Number:= 0;
    for var Step: TRunStep in Steps do
    begin
      Inc(Number);
      if not IsShown(Step, pOwnOnly) then Continue;
      List.AddElement(StepJson(Step, Number));
    end;
    Root.AddPair('limits', StringsJson(NotFollowedTexts(pReport, pSide) + pReport.Limits));
    Result:= Root.Format;
  finally
    Root.Free;
  end;
end;

end.
