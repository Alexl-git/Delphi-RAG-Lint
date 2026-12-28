unit DLT.V300charts.Results;

/// <summary>Every question of the charts sets every field of its result: a field that nobody set holds what the memory held
/// before, so facts.json could list events by chance.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v300charts')]
  TDLV300chartsResultsTest = class
  public
    /// <summary>Each question gets a result full of wrong values; none of them is left after its answer.</summary>
    [Test] procedure EveryAnswerSetsEveryField;
    /// <summary>Every function that fills a chart result starts from an empty one, also those the project of the test cannot answer.</summary>
    [Test] procedure EveryFillerStartsEmpty;
    /// <summary>Counter example: the source check finds a filler without the first line, and lets a function pass that hands a result on.</summary>
    [Test] procedure TheSourceCheckSeesAFault;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.Charts.ReportHeader,
  DRagLint.Charts.Question,
  DRagLint.Charts.Producer.Delphi, // dl:ok unused-unit-in-uses -- registers every question
  DLT.V300charts.Fixture,
  DLT.Paths;

const
  WRONG = -7777;
  FIELD_JOURNEY = 'field-journey';

type
  { The same call with its hidden result in sight (Win64: self, result, arguments), so that the test can fill it before. }
  TRawEmitter = reference to procedure(var pResult: TChartResult; const pArgs: TQuestionArgs; const pOutDir: string);
  PRawEmitter = ^TRawEmitter;

function TargetOf(const pId: string): string;
const
  KNOWN: array[0..27, 0..1] of string = (
    ('who-writes', 'uCount.TCounter.FTotal'), ('who-reads', 'uCount.TCounter.FTotal'), ('value-origin', 'uCount.TCounter.FTotal'),
    ('value-use', 'uCount.TCounter.FTotal'), ('feeds-from', 'frmShow.edtStatus'), ('round-trip', 'frmShow.edtStatus'),
    ('consumers', 'ORDERS.STATUS'), ('lands-where', 'ORDERS.STATUS'), ('field-journey', 'ORDERS.STATUS'), ('shown-where', 'STATUS'),
    ('deps', 'uRingA'), ('hierarchy', 'uReg.TStore'), ('implementors', 'uReg.IStore'), ('wiring', 'uReg.IStore'),
    ('class-diagram', 'uReg.TStore'), ('class-surface', 'uCount.TCounter'), ('event-wiring', 'TdmShop'), ('lifecycle', 'uShow.TfrmShow'),
    ('change-impact', 'uCount.TakeVar'), ('cycles', 'uPairA'), ('sequence', 'uReg.UseMuch'), ('path', 'uCount.TCounter.ByVar'),
    ('form-data-map', 'frmShow'), ('datamodule-map', 'dmShop'), ('table-relations', 'ORDERS'), ('change-coupling', 'uData'),
    ('thread-map', 'all'), ('container-map', 'all'));
begin
  for var K: Integer:= Low(KNOWN) to High(KNOWN) do
    if KNOWN[K, 0] = pId then
      Exit(KNOWN[K, 1]);
  Result:= 'uReg.TStore.Save';
end;

function ArgsOf(const pFx: TChartFx; const pId: string): TQuestionArgs;
begin
  Result:= Default(TQuestionArgs);
  Result.Question:= pId;
  Result.Target:= TargetOf(pId);
  Result.DbPath:= pFx.Fx.Db;
  Result.ServerDbPath:= pFx.Fx.Db;
  Result.CounterpartDb:= pFx.Fx.Db;
  Result.SqlDbPath:= pFx.SqlDb;
  Result.OutRoot:= TPath.Combine(pFx.Fx.Work, 'raw');
  Result.ChartsRoot:= TDLPaths.Repo('charts');
  Result.Cap:= QuestionDefaultCap(pId);
  Result.Depth:= 2;
  Result.SurfaceCap:= Result.Cap;
  Result.MaxRows:= Result.Cap;
  Result.AskedOn:= Now;
  Result.EngineVersion:= 'test';
  Result.Command.Question:= pId;
  SetLength(Result.Command.Args, 1);
  Result.Command.Args[0].Name:= 'To';
  Result.Command.Args[0].Value:= 'uCount.TakeVar';
end;

procedure TDLV300chartsResultsTest.EveryAnswerSetsEveryField;
const
  LIVE = 'DRAGLINT_CHARTS_ALLOW_LIVE_DB';
begin
  var Left: string:= '';
  var Refused: string:= '';
  var Answered: Integer:= 0;
  var Fx: TChartFx:= TChartFx.Make('results');
  var Before: string:= GetEnvironmentVariable(LIVE);
  Winapi.Windows.SetEnvironmentVariable(LIVE, '1');
  try
    for var Id: string in PortedQuestionIds do
    begin
      var Emitter: TChartEmitter;
      Assert.IsTrue(FindChartQuestion(Id, Emitter), Id);
      var Folder: string:= TPath.Combine(Fx.Fx.Work, 'raw\' + Id);
      TDirectory.CreateDirectory(Folder);
      var Chart: TChartResult:= Default(TChartResult);
      Chart.ListsEvents:= True;
      Chart.EventsNote:= 'wrong';
      Chart.EventsAnchor:= 'wrong';
      Chart.ChartError:= 'wrong';
      Chart.TracePath:= 'wrong';
      Chart.LeftLabel:= 'wrong';
      Chart.LeftCount:= WRONG;
      Chart.RightCount:= WRONG;
      Chart.ClickTargets:= WRONG;
      try
        PRawEmitter(@Emitter)^(Chart, ArgsOf(Fx, Id), Folder);
      except
        on E: Exception do
        begin
          Refused:= Refused + Id + ': ' + E.Message + sLineBreak;
          Continue;
        end;
      end;
      Inc(Answered);
      if Chart.ListsEvents <> (Id = FIELD_JOURNEY) then
        Left:= Left + ' ' + Id + '.ListsEvents';
      if MatchStr('wrong', [Chart.EventsNote, Chart.EventsAnchor, Chart.ChartError, Chart.TracePath, Chart.LeftLabel]) then
        Left:= Left + ' ' + Id + '.text';
      if (Chart.LeftCount = WRONG) or (Chart.RightCount = WRONG) or (Chart.ClickTargets = WRONG) then
        Left:= Left + ' ' + Id + '.count';
    end;
  finally
    Winapi.Windows.SetEnvironmentVariable(LIVE, if Before = '' then nil else PChar(Before));
    Fx.Drop;
  end;
  Assert.AreEqual('', Left, 'fields left as they were');
  Assert.IsTrue(Answered >= 30, Format('only %d questions answered; refused: %s', [Answered, Refused]));
end;

{ The functions of a source that fill a TChartResult without an empty one first. }
function Faults(const pSource: string; out pFillers: Integer): string;
const
  FUNC = '(?ms)^function (?:(?!^(?:begin|var|const|end)\b).)*?: TChartResult;[^\r\n]*$.*?^end;';
begin
  Result:= '';
  pFillers:= 0;
  for var One: TMatch in TRegEx.Matches(pSource, FUNC) do
  begin
    if not One.Value.Contains('Result.') then
      Continue;
    Inc(pFillers);
    if not TRegEx.IsMatch(One.Value, '(?m)^begin\s+Result:= Default\(TChartResult\);') then // dl:ok regex-created-in-loop@1248 -- a test, few passes
      Result:= Result + ' ' + One.Value.Split([sLineBreak])[0];
  end;
end;

procedure TDLV300chartsResultsTest.EveryFillerStartsEmpty;
begin
  var Bad: string:= '';
  var Seen: Integer:= 0;
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo('src\charts'), 'DRagLint.Charts.Q.*.pas') do
  begin
    var Fillers: Integer;
    var Found: string:= Faults(TFile.ReadAllText(FileName, TEncoding.ANSI), Fillers);
    Inc(Seen, Fillers);
    if Found <> '' then
      Bad:= Bad + ' ' + ExtractFileName(FileName) + ':' + Found;
  end;
  Assert.AreEqual('', Bad);
  Assert.IsTrue(Seen >= 40, Format('only %d fillers seen', [Seen]));
end;

procedure TDLV300chartsResultsTest.TheSourceCheckSeesAFault;
const
  HEAD = 'function Emit(const pArgs: TQuestionArgs; const pOutDir: string): TChartResult; // a remark' + sLineBreak + 'begin' + sLineBreak;
  TAIL = 'end;' + sLineBreak;
  FILLS = '  Result.LeftCount:= 1;' + sLineBreak;
begin
  var Fillers: Integer;
  Assert.IsTrue(Faults(HEAD + FILLS + TAIL, Fillers) <> '', 'fault not seen');
  Assert.AreEqual('', Faults(HEAD + '  Result:= Default(TChartResult);' + sLineBreak + FILLS + TAIL, Fillers));
  Assert.AreEqual(1, Fillers);
  Assert.AreEqual('', Faults(HEAD + '  Result:= Map.Run;' + sLineBreak + TAIL, Fillers));
  Assert.AreEqual(0, Fillers);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300chartsResultsTest);

end.
