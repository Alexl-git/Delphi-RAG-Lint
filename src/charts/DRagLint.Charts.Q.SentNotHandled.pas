unit DRagLint.Charts.Q.SentNotHandled;

{ drag-lint 1.56 -- lane CHB-2: the chart question `sent-not-handled` (`ask sent-not-handled`).
  G-71: protocol commands that are sent but never handled, over --counterpart-db.
  The id, its menu caption and its two count labels are a row of V156_QUESTIONS in DRagLint.Charts.Question
  (written by W2FRAME; another wording is a request to INT). The picture of the lint rule of the same name.

  "Sent" and "handled" are DRagLint.Storage.ProtocolCommands.SentCommands, the one implementation the lint rule
  sent-not-handled (lint-all --counterpart-db) reads too, so the two name the same commands (1.69); the chart
  prints both definitions. A command the counterpart merely sends is counted handled: the question accuses no
  command the far side names, and may miss one whose only counterpart use is another send.
  Target is `project` (every sent command) or one command name. With no --counterpart-db the question is
  refused: without the far side "never handled" cannot be told from "handled elsewhere". }

interface

const
  /// <summary>The registered question id.</summary>
  SENT_NOT_HANDLED_ID = 'sent-not-handled';

implementation

uses
  System.SysUtils, System.Classes,
  DRagLint.Charts.Question, DRagLint.Charts.Index, DRagLint.Charts.Text, DRagLint.Charts.Dot, DRagLint.Charts.Tools,
  DRagLint.Storage.ProtocolCommands;

const
  DEFAULT_CAP = 40;
  PROJECT_TARGET = 'project';
  OK_FILL = '#E2F1EF';
  BAD_FILL = '#FDE8E8';
  NOTE_INK = '#8A94A6';

// the commands the project index sends and whether the counterpart handles them; pOnly '' = every command
function CommandsOf(const pArgs: TQuestionArgs; const pOnly: string): TArray<TSentCommand>;
var
  Note: string;
begin
  Result:= nil;
  var Near:= TChartsIndex.Create(pArgs.GuardedDb);
  try
    var Far:= TChartsIndex.Create(CloneDb(pArgs.CounterpartDb, pArgs.CloneRoot, Note));
    try
      for var C in SentCommands(Near.Store, Far.Store) do
        if (pOnly = '') or SameText(C.Name, pOnly) then
          Result:= Result + [C];
    finally
      Far.Free;
    end;
  finally
    Near.Free;
  end;
end;

function NodeLine(pIdx: Integer; const pC: TSentCommand): string;
begin
  var Url:= if pC.Path <> '' then Format(', URL="%s"', [RowHref(pC.Path, pC.Line)]) else '';
  Result:= Format('  c%d [label="%s\n%d sending routine(s)", fillcolor="%s"%s];',
    [pIdx, XmlText(pC.Name), pC.Senders, if pC.Handled then OK_FILL else BAD_FILL, Url]);
end;

/// <summary>Answers `sent-not-handled`: the commands the project index sends that the counterpart index never handles.</summary>
/// <param name="pArgs">The question arguments; Target is `project` or one command name; CounterpartDb is required; Cap bounds the commands drawn.</param>
/// <param name="pOutDir">Where dot, svg, plain, png and pdf are written.</param>
/// <returns>The chart result: LeftCount = commands sent, RightCount = commands never handled.</returns>
/// <exception cref="EChartsQuestion">No counterpart index was given, or no command is sent in this index.</exception>
/// <remarks>Read-only on both indexes (the counterpart goes through the clone guard). Zero never-handled commands is an answer. Meta fields: Sent, Handled, NeverHandled, Shown, Hidden, ClickTargets, Expected, AllClickable.</remarks>
function Emit(const pArgs: TQuestionArgs; const pOutDir: string): TChartResult;
begin
  Result:= Default(TChartResult);
  if pArgs.CounterpartDb = '' then
    raise EChartsQuestion.Create('sent-not-handled needs the other side: give --counterpart-db <index>');
  var Only:= if SameText(Trim(pArgs.Target), PROJECT_TARGET) then '' else Trim(pArgs.Target);
  var Cmds:= CommandsOf(pArgs, Only);
  var Sb:= TStringBuilder.Create;
  try
    if Length(Cmds) = 0 then
      raise EChartsQuestion.Create('no command is sent in this index (a command is an enum constant named on a line that calls a transport unit: ' + TRANSPORT_UNIT_PATTERNS + ')');
    var Never:= 0;
    for var C in Cmds do
      if not C.Handled then
        Inc(Never);
    var CapCmds:= if pArgs.Cap > 0 then pArgs.Cap else DEFAULT_CAP;
    // never-handled first: the cap must not cut the finding
    var Order: TArray<Integer>:= [];
    for var K:= 0 to High(Cmds) do
      if not Cmds[K].Handled then
        Order:= Order + [K];
    for var K:= 0 to High(Cmds) do
      if Cmds[K].Handled then
        Order:= Order + [K];
    var Shown:= Length(Order);
    if Shown > CapCmds then
      Shown:= CapCmds;
    Sb.AppendLine('digraph sentnothandled {');
    Sb.AppendLine('  rankdir=LR; bgcolor="transparent"; nodesep=0.3;');
    Sb.AppendLine('  node [fontname="Consolas", fontsize=12, shape=box, style="rounded,filled"];');
    Sb.AppendLine(Format('  graph [label="%d sent, %d never handled; sent = named on a line that calls a transport unit, handled = the counterpart names it%s", labelloc=b];',
      [Length(Cmds), Never, if Shown < Length(Order) then Format('; %d command(s) not shown (cap %d)', [Length(Order) - Shown, CapCmds]) else '']));
    var Anchored:= 0;
    for var K:= 0 to Shown - 1 do
    begin
      Sb.AppendLine(NodeLine(K, Cmds[Order[K]]));
      if Cmds[Order[K]].Path <> '' then
        Inc(Anchored);
    end;
    if Never = 0 then
      Sb.AppendLine(Format('  none [label="every command sent here is handled by the counterpart", shape=note, fillcolor="white", fontcolor="%s"];', [NOTE_INK]));
    Sb.AppendLine('}');
    var Msgs: TArray<string>;
    Result.Layout:= DotLayout(pArgs.Dot, Sb.ToString, pOutDir, 'sent_not_handled', Msgs);
    Result.LeftCount:= Length(Cmds);
    Result.RightCount:= Never;
    Result.ClickTargets:= Result.Layout.Anchors;
    Result.AllClickable:= Result.Layout.Anchors >= Anchored;
    Result.Fields:= [TMetaField.Int('Sent', Length(Cmds)), TMetaField.Int('Handled', Length(Cmds) - Never),
      TMetaField.Int('NeverHandled', Never), TMetaField.Int('Shown', Shown),
      TMetaField.Int('Hidden', Length(Order) - Shown), TMetaField.Int('ClickTargets', Result.Layout.Anchors),
      TMetaField.Int('Expected', Anchored), TMetaField.Bool('AllClickable', Result.AllClickable)];
  finally
    Sb.Free;
  end;
end;

initialization
  RegisterChartQuestion(SENT_NOT_HANDLED_ID, Emit, DEFAULT_CAP);

end.
