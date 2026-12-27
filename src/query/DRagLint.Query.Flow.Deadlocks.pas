unit DRagLint.Query.Flow.Deadlocks;

{ 2.9 -- the report of `drag-lint flow --deadlocks`: where threads of a project can wait for each other for ever. The findings
  come from DRagLint.V270.MainDeadlock (the code of the rules main-thread-deadlock and waitfor-synchronize-deadlock) and
  DRagLint.V270.LockOrders; this unit puts them in order and writes them as text and as JSON (schema deadlocks/1). }

interface

uses
  System.JSON
  , DRagLint.V270.CallPaths
  , DRagLint.V270.DeadlockItems
  ;

type
  /// <summary>The answer for one project.</summary>
  TDeadlockReport = record
    /// <summary>Proved first, then possible, then the callbacks that were checked; by file and line in each part.</summary>
    Items: TArray<TDeadlockItem>;
    /// <summary>Starts of worker threads and of code of the main thread that were followed.</summary>
    Workers: Integer;
    Mains: Integer;
    /// <summary>Files with code, and those of them the index knows only lightly (TCallPaths.IsLight).</summary>
    Files: Integer;
    LightFiles: Integer;
    /// <summary>The number of items of one certainty.</summary>
    /// <param name="ACertainty">The certainty.</param>
    /// <returns>0 when there is none.</returns>
    function CountOf(ACertainty: TDeadlockCertainty): Integer;
    /// <summary>The report for a person.</summary>
    /// <returns>Lines with a line break after each.</returns>
    function Text: string;
    /// <summary>The report as JSON, schema deadlocks/1.</summary>
    /// <returns>A new object; the caller frees it.</returns>
    function Json: TJSONObject;
  end;

/// <summary>Looks for the deadlocks of one project.</summary>
/// <param name="APaths">The calls of the project.</param>
/// <returns>The report.</returns>
/// <remarks>Read-only. Reads the source of every routine that is near a lock; takes seconds to minutes on a large project.</remarks>
function FindDeadlocks(APaths: TCallPaths): TDeadlockReport;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
  , System.Generics.Defaults
  , DRagLint.V270.MainDeadlock
  , DRagLint.V270.LockOrders
  , DRagLint.V270.ThreadStarts
  , DRagLint.Query.Flow.Scope
  ;

const
  SCHEMA = 'deadlocks/1';
  TITLES: array[TDeadlockCertainty] of string = ('PROVED', 'POSSIBLE', 'CHECKED');
  KIND_TEXTS: array[TDeadlockKind] of string = (
    'the main thread waits for %s, its holder needs the main thread',
    'the main thread waits for the end of %s, which needs the main thread',
    'the main thread waits for %s, its holder waits for a thread that needs the main thread',
    '%s are taken in opposite order',
    'a callback runs while %s is held');
  SUMMARY = 'deadlocks: %d proved, %d possible, %d checked  (%d start(s) of worker threads, %d of the main thread)';
  PROVED_NOTE = 'Proved = both sides are shown and can meet; whether they do is a matter of time. Possible = the line "missing" says what is not proved. Checked = a callback under a lock; nothing speaks for a deadlock.';
  LIGHT_NOTE = 'not complete: for %d of %d file(s) the index holds the calls, but not the uses of variables (a platform library, or --shallow). ' +
    'Locks were read from the source there; calls without brackets inside an expression and assigned handlers are missing, so nothing is called proved.';
  WHY_LIGHT = 'both sides are shown, but calls can be missing in a file that the index does not know in full';
  LINE_TITLE = '%s %d  %s: ';
  LINE_WAY = '  %-7s %s';
  LINE_HOLDS = '            holds %s  (%s)';
  LINE_WAITS = '            waits for %s  (%s)';
  LINE_RUNS = '            runs %s  (%s)';
  LINE_WHY: array[TDeadlockCertainty] of string = ('  same     %s', '  missing  %s', '  checked  %s');
  LINE_NOTE = '           %s';
  NO_THREAD = 'code';

function TDeadlockReport.CountOf(ACertainty: TDeadlockCertainty): Integer;
begin
  Result:= 0;
  for var LItem: TDeadlockItem in Items do
    if LItem.Certainty = ACertainty then Inc(Result);
end;

function TDeadlockReport.Text: string;
begin
  var LOut: TStringBuilder:= TStringBuilder.Create;
  try
    LOut.AppendLine(Format(SUMMARY, [CountOf(dcProved), CountOf(dcPossible), CountOf(dcChecked), Workers, Mains]));
    if LightFiles > 0 then LOut.AppendLine(Format(LIGHT_NOTE, [LightFiles, Files]));
    if Items <> nil then LOut.AppendLine(PROVED_NOTE);
    var LNumber: Integer:= 0;
    for var LItem: TDeadlockItem in Items do
    begin
      Inc(LNumber);
      LOut.AppendLine;
      LOut.AppendLine(Format(LINE_TITLE, [TITLES[LItem.Certainty], LNumber, DEADLOCK_KIND_NAMES[LItem.Kind]]) + Format(KIND_TEXTS[LItem.Kind], [LItem.About]));
      for var LSide: TDeadlockSide in LItem.Sides do
      begin
        LOut.AppendLine(Format(LINE_WAY, [if LSide.Thread = '' then NO_THREAD else LSide.Thread, LSide.Way]));
        if LSide.Holds <> '' then LOut.AppendLine(Format(LINE_HOLDS, [LSide.Holds, LSide.HeldAt.Shown]));
        LOut.AppendLine(Format(if LItem.Kind = dkCallback then LINE_RUNS else LINE_WAITS, [LSide.WaitsFor, LSide.WaitAt.Shown]));
      end;
      if LItem.Reason <> '' then LOut.AppendLine(Format(LINE_WHY[LItem.Certainty], [LItem.Reason]));
      for var LNote: string in LItem.Notes do LOut.AppendLine(Format(LINE_NOTE, [LNote]));
    end;
    Result:= LOut.ToString;
  finally
    LOut.Free;
  end;
end;

function PlaceJson(const APlace: TCodePlace): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('file', APlace.Path);
  Result.AddPair('line', TJSONNumber.Create(APlace.Line));
end;

function SideJson(const ASide: TDeadlockSide; AIsCallback: Boolean): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('thread', if ASide.Thread = '' then 'unknown' else ASide.Thread);
  var LWay: TJSONArray:= TJSONArray.Create;
  for var LStep: string in ASide.Way.Split([WAY_SEP]) do LWay.Add(LStep);
  Result.AddPair('path', LWay);
  if ASide.Holds <> '' then
  begin
    Result.AddPair('holds', ASide.Holds);
    Result.AddPair('held_at', PlaceJson(ASide.HeldAt));
  end;
  Result.AddPair(if AIsCallback then 'runs' else 'waits_for', ASide.WaitsFor);
  Result.AddPair('at', PlaceJson(ASide.WaitAt));
end;

function TDeadlockReport.Json: TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('schema', SCHEMA);
  for var LCertainty: TDeadlockCertainty:= Low(TDeadlockCertainty) to High(TDeadlockCertainty) do
    Result.AddPair(DEADLOCK_CERTAINTY_NAMES[LCertainty], TJSONNumber.Create(CountOf(LCertainty)));
  Result.AddPair('worker_starts', TJSONNumber.Create(Workers));
  Result.AddPair('main_starts', TJSONNumber.Create(Mains));
  Result.AddPair('files', TJSONNumber.Create(Files));
  Result.AddPair('light_files', TJSONNumber.Create(LightFiles));
  var LRows: TJSONArray:= TJSONArray.Create;
  for var LItem: TDeadlockItem in Items do
  begin
    var LRow: TJSONObject:= TJSONObject.Create;
    LRow.AddPair('certainty', DEADLOCK_CERTAINTY_NAMES[LItem.Certainty]);
    LRow.AddPair('kind', DEADLOCK_KIND_NAMES[LItem.Kind]);
    LRow.AddPair('about', LItem.About);
    LRow.AddPair('reason', LItem.Reason);
    var LSides: TJSONArray:= TJSONArray.Create;
    for var LSide: TDeadlockSide in LItem.Sides do LSides.AddElement(SideJson(LSide, LItem.Kind = dkCallback));
    LRow.AddPair('sides', LSides);
    var LNotes: TJSONArray:= TJSONArray.Create;
    for var LNote: string in LItem.Notes do LNotes.Add(LNote.Trim);
    LRow.AddPair('notes', LNotes);
    LRows.AddElement(LRow);
  end;
  Result.AddPair('deadlocks', LRows);
end;

{ Counts the files, and takes back "proved" where a side stands in a light one: a release or a third lock may be missing there. }
procedure WeighLightFiles(APaths: TCallPaths; var AReport: TDeadlockReport);
begin
  var LHasLight: Boolean:= APaths.HasLightFiles;
  var LSeen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var LRoutine: TPathRoutine in APaths.Routines do
    begin
      if (LRoutine.Calls = nil) or not LSeen.TryAdd(LRoutine.Path.ToLower, True) then Continue;
      Inc(AReport.Files);
      if LHasLight and APaths.IsLight(LRoutine.Path) then Inc(AReport.LightFiles);
    end;
  finally
    LSeen.Free;
  end;
  if not LHasLight then Exit;
  for var I: Integer:= 0 to High(AReport.Items) do
  begin
    if AReport.Items[I].Certainty <> dcProved then Continue;
    var LIsLight: Boolean:= False;
    for var LSide: TDeadlockSide in AReport.Items[I].Sides do
      for var LPath: string in [LSide.HeldAt.Path, LSide.WaitAt.Path] do LIsLight:= LIsLight or (LPath <> '') and APaths.IsLight(LPath);
    if not LIsLight then Continue;
    AReport.Items[I].Certainty:= dcPossible;
    AReport.Items[I].Reason:= WHY_LIGHT;
  end;
end;

function FindDeadlocks(APaths: TCallPaths): TDeadlockReport;
begin
  Result:= Default(TDeadlockReport);
  var LScope: TFlowScope:= TFlowScope.Create(APaths);
  try
    var LStarts: TThreadStarts:= TThreadStarts.Create(LScope);
    try
      Result.Workers:= LStarts.Workers.Count;
      Result.Mains:= LStarts.Mains.Count;
      Result.Items:= MainThreadDeadlockItems(LStarts) + LockOrderItems(LStarts);
    finally
      LStarts.Free;
    end;
  finally
    LScope.Free;
  end;
  WeighLightFiles(APaths, Result);
  TArray.Sort<TDeadlockItem>(Result.Items, TComparer<TDeadlockItem>.Construct(
    function(const ALeft, ARight: TDeadlockItem): Integer
    begin
      Result:= Ord(ALeft.Certainty) - Ord(ARight.Certainty);
      if Result = 0 then Result:= CompareText(ALeft.Sides[0].WaitAt.Path, ARight.Sides[0].WaitAt.Path);
      if Result = 0 then Result:= ALeft.Sides[0].WaitAt.Line - ARight.Sides[0].WaitAt.Line;
      if Result = 0 then Result:= CompareText(ALeft.About, ARight.About);
    end));
end;

end.