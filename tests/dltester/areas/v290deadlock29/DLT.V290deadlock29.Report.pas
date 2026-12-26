unit DLT.V290deadlock29.Report;

/// <summary>2.9 DEADLOCK29, `flow --deadlocks`: every pair that is proved has both sides with their ways; what is not proved is
/// listed as possible and says what is missing.</summary>
/// <remarks>RED on the base: --deadlocks is no switch of flow there, the answer is the usage. The rows of what stays out differ
/// from a proved pair in one point each. Category v290deadlock29.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The report on one small project with a form, threads and callbacks.</summary>
  [TestFixture]
  [Category('v290deadlock29')]
  TDLTV290DeadlockReportTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes both fixtures once, runs the report as text and JSON and the two rules, and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure DeadlockReportCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths;

const
  PROVED: array[0..2] of string = ('Plain', 'Ended', 'Order');
  { nothing of these in any part of the report: re-entrant and given back before, Queue, CheckSynchronize, a third lock held by both }
  ABSENT: array[0..3] of string = ('Nested', 'Queued', 'Served', 'Gated');
  RULES: array[0..1] of string = ('main-thread-deadlock', 'waitfor-synchronize-deadlock');
  PART_PROVED = 'proved';
  PART_POSSIBLE = 'possible';
  PART_CHECKED = 'checked';
  LF = #10;

{ `file:line` of the line that ends with a mark; the mark itself when there is none. }
function PlaceOf(const pFolder, pMark: string): string;
begin
  Result:= pMark;
  for var F: string in TDirectory.GetFiles(pFolder, '*.pas') do
  begin
    var Lines: TArray<string>:= TFile.ReadAllLines(F);
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].EndsWith(pMark) then Exit(Format('%s:%d', [ExtractFileName(F), I + 1]));
  end;
end;

function PlaceText(const pPlace: TJSONValue): string;
begin
  Result:= Format('%s:%d', [ExtractFileName(pPlace.GetValue<string>('file', '')), pPlace.GetValue<Integer>('line', 0)]);
end;

{ One line per entry: certainty, kind, reason, then per side its thread, way, `holds@place` and `at@place`, then the notes. '' = no JSON. }
function Entries(const pOut: string): string;
begin
  Result:= '';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Substring(pOut.IndexOf('{')));
  try
    if (Doc is not TJSONObject) or (Doc.GetValue<string>('schema', '') <> 'deadlocks/1') then Exit;
    Result:= Format('counts %d %d %d', [Doc.GetValue<Integer>('proved', -1), Doc.GetValue<Integer>('possible', -1), Doc.GetValue<Integer>('checked', -1)]) + LF;
    for var Row: TJSONValue in Doc.GetValue<TJSONArray>('deadlocks') do
    begin
      Result:= Result + Format('%s %s about(%s) reason(%s)', [Row.GetValue<string>('certainty'), Row.GetValue<string>('kind'), Row.GetValue<string>('about'), Row.GetValue<string>('reason')]);
      for var Side: TJSONValue in Row.GetValue<TJSONArray>('sides') do
      begin
        Result:= Result + ' | ' + Side.GetValue<string>('thread') + ' ' + Side.GetValue<TJSONArray>('path').ToJSON;
        var Held: TJSONValue:= Side.FindValue('held_at');
        if Held <> nil then Result:= Result + ' held@' + PlaceText(Held) + ' ';
        Result:= Result + ' at@' + PlaceText(Side.FindValue('at')) + ' ';
      end;
      for var Note: TJSONValue in Row.GetValue<TJSONArray>('notes') do Result:= Result + ' note(' + Note.Value + ')';
      Result:= Result + LF;
    end;
  finally
    Doc.Free;
  end;
end;

{ The entry of one certainty that holds every part; '' = none, or more than one. }
function EntryWith(const pEntries, pCertainty: string; const pParts: array of string): string;
begin
  Result:= '';
  for var Line: string in pEntries.Split([LF]) do
  begin
    var Fits: Boolean:= Line.StartsWith(pCertainty + ' ');
    for var Part: string in pParts do Fits:= Fits and Line.Contains(Part);
    if not Fits then Continue;
    if Result <> '' then Exit('');
    Result:= Line;
  end;
end;

{ The number of findings of both rules in the answer of lint-all, stdout and stderr together; -1 = no array. }
function FindingCount(const pOut: string): Integer;
begin
  Result:= -1;
  var First: Integer:= pOut.IndexOf('[');
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Substring(First, pOut.LastIndexOf(']') - First + 1));
  try
    if Doc is not TJSONArray then Exit;
    Result:= 0;
    for var Row: TJSONValue in TJSONArray(Doc) do
      for var Rule: string in RULES do
        if Row.GetValue<string>('rule', '') = Rule then Inc(Result);
  finally
    Doc.Free;
  end;
end;

function CountOfKind(const pEntries, pKind: string): Integer;
begin
  Result:= 0;
  for var Line: string in pEntries.Split([LF]) do
    if Line.Contains(' ' + pKind + ' about(') then Inc(Result);
end;

procedure IndexFixture(const pFx: TC4Fx; const pRec: TC4Rec; const pFrom, pName, pProject: string);
begin
  TDirectory.CreateDirectory(pFx.P(pName));
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(pFrom)) do TFile.Copy(F, pFx.P(pName + '\' + ExtractFileName(F)));
  var R: TC4Res:= pFx.Run(['index', '--project', pFx.P(pName + '\' + pProject), '--db', pFx.P(pName + '.sqlite'), '--library-db', 'none']);
  pRec.Add('index_' + pName, R.Code = 0, Format('exit=%d %s', [R.Code, R.Out]));
end;

procedure TDLTV290DeadlockReportTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v290dead');
  try
    IndexFixture(Fx, FRec, 'tests\dltester\areas\v290deadlock29\fixture', 'own', 'LockDemo.dpr');
    var Db: string:= Fx.P('own.sqlite');
    var Src: string:= Fx.P('own');
    var R: TC4Res:= Fx.Run(['flow', '--deadlocks', '--json', '--db', Db]);
    var All: string:= Entries(R.Out);
    FRec.Add('json_schema', (R.Code = 0) and (All <> ''), Format('exit=%d %s', [R.Code, R.Out]));
    FRec.Add('counts', All.StartsWith('counts 3 5 1' + LF), All);
    FRec.Add('proved_Plain', EntryWith(All, PART_PROVED, ['main-thread-lock about(GPlain)', '| main ["TfrmMain.btnPlainClick (', 'at@' + PlaceOf(Src, '// WAIT Plain') + ' ',
      '| worker ["TPlainWork.Execute","TPlainWork.Tell"]', 'held@' + PlaceOf(Src, '// HOLD Plain') + ' ', 'at@' + PlaceOf(Src, '// NEED Plain') + ' ']) <> '', All);
    FRec.Add('proved_Ended', EntryWith(All, PART_PROVED, ['main-thread-wait about(FEnded)', '| main ["TfrmMain.btnEndedClick (', 'at@' + PlaceOf(Src, '// WAIT Ended') + ' ',
      '| worker ["TEndedWork.Execute"]', 'at@' + PlaceOf(Src, '// NEED Ended') + ' ']) <> '', All);
    FRec.Add('proved_Order', EntryWith(All, PART_PROVED, ['lock-order', '| main ["TfrmMain.btnOrderClick (', 'at@' + PlaceOf(Src, '// WAIT Order') + ' ',
      '| worker ["TOrderWork.Execute","TOrderWork.TakeA"]', 'held@' + PlaceOf(Src, '// HOLD Order') + ' ', 'at@' + PlaceOf(Src, '// NEED Order') + ' ']) <> '', All);
    for var Id: string in ABSENT do FRec.Add('absent_' + Id, (All <> '') and not All.Contains('G' + Id) and not All.Contains('btn' + Id), All);
    FRec.Add('possible_one_thread', EntryWith(All, PART_POSSIBLE, ['lock-order', 'GAloneA', 'GAloneB', 'two different threads']) <> '', All);
    FRec.Add('possible_two_objects', EntryWith(All, PART_POSSIBLE, ['lock-order', 'FLeft', 'FRight', 'of one object']) <> '', All);
    FRec.Add('callback_opposite', EntryWith(All, PART_POSSIBLE, ['callback-under-lock about(GLoud)', PlaceOf(Src, '// RUNS Loud') + ' ', 'handler: WriteLoud',
      'takes GLoudList', 'opposite order: LoudListFirst holds GLoudList']) <> '', All);
    FRec.Add('callback_checked', EntryWith(All, PART_CHECKED, ['callback-under-lock about(GQuiet)', PlaceOf(Src, '// RUNS Quiet') + ' ',
      'handler: anonymous method in SetHandlers', 'takes GQuietList']) <> '', All);
    FRec.Add('callback_unknown', EntryWith(All, PART_POSSIBLE, ['callback-under-lock about(GNobody)', 'no handler was found']) <> '', All);
    FRec.Add('callback_param', EntryWith(All, PART_POSSIBLE, ['callback-under-lock about(GGiven)', 'as a parameter']) <> '', All);

    R:= Fx.Run(['flow', '--deadlocks', '--db', Db]);
    FRec.Add('text', (R.Code = 0) and R.Out.Contains('deadlocks: 3 proved, 5 possible, 1 checked') and R.Out.Contains('PROVED 1') and
      R.Out.Contains('POSSIBLE 4') and R.Out.Contains('missing  '), R.Out);
    R:= Fx.Run(['flow', '--deadlocks', '--from', 'Quiet', '--db', Db]);
    FRec.Add('no_start', (R.Code = 2) and R.Out.Contains('--deadlocks looks at the whole project'), Format('exit=%d %s', [R.Code, R.Out]));

    { the report and both rules agree, here and on the fixture of the rule }
    IndexFixture(Fx, FRec, 'tests\dltester\areas\v280flow28\fixture\dead', 'dead', 'DeadDemo.dpr');
    for var Name: string in TArray<string>.Create('own', 'dead') do
    begin
      Db:= Fx.P(Name + '.sqlite');
      All:= Entries(Fx.Run(['flow', '--deadlocks', '--json', '--db', Db]).Out);
      var Found: Integer:= CountOfKind(All, 'main-thread-lock') + CountOfKind(All, 'main-thread-wait') + CountOfKind(All, 'worker-wait');
      R:= Fx.Run(['lint-all', '--db', Db, '--json', '--quiet', '--enable', string.Join(',', RULES)]);
      FRec.Add('agrees_' + Name, (Found > 0) and (FindingCount(R.Out) = Found), Format('report %d, rules %d'#10'%s', [Found, FindingCount(R.Out), All]));
    end;
    FRec.Add('one_creation_is_possible', EntryWith(All, PART_POSSIBLE, ['main-thread-lock about(', '| main ["TfrmMain.btnFieldClick', 'may run more than once']) <> '', All);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV290DeadlockReportTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV290DeadlockReportTest.DeadlockReportCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['index_own', 'json_schema', 'counts', 'possible_one_thread', 'possible_two_objects', 'callback_opposite', 'callback_checked', 'callback_unknown',
    'callback_param', 'text', 'no_start', 'index_dead', 'agrees_own', 'agrees_dead', 'one_creation_is_possible'];
  for var Id: string in PROVED do Result:= Result + ['proved_' + Id];
  for var Id: string in ABSENT do Result:= Result + ['absent_' + Id];
end;

initialization
  TC4Registry.Add('DeadlockReportCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV290DeadlockReportTest);

end.