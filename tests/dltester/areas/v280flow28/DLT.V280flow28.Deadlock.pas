unit DLT.V280flow28.Deadlock;

/// <summary>2.8 FLOW28, rule main-thread-deadlock: the main thread waits without a time limit for a lock or a thread, and the
/// worker that holds the lock (or is that thread) needs the main thread first, by Synchronize or SendMessage.</summary>
/// <remarks>The finding stands on the line marked WAIT and names the line marked NEED. RED on the base: the fire_ rows, the rule is
/// not known there. The silent_ rows differ from a firing one in one point each. Category v280flow28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The rule on one small project with a form and a thread per case.</summary>
  [TestFixture]
  [Category('v280flow28')]
  TDLTV280DeadlockTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once, runs lint-all and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure DeadlockCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths;

// positive-control: main-thread-deadlock
const
  RULE = 'main-thread-deadlock';
  FIRES: array[0..10] of string = ('Plain', 'Guarded', 'Api', 'Deep', 'Monitor', 'Thread', 'Field', 'Static', 'Wrapped', 'List', 'Callback');
  SHOWN = 300;   { characters of the output in a failure }
  SILENT: array[0..16] of string = ('Queued', 'Posted', 'Released', 'Other', 'Tried', 'Timed', 'Joined', 'MonitorTimed',
    'NeverMade', 'Objects', 'Aware', 'Local', 'SameName', 'Idle', 'Unwrapped', 'Branch', 'Sibling');

/// <summary>Place of the line that ends with a mark, as `file:line`; the mark itself when there is none.</summary>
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

/// <summary>The findings as `file:line message`, one a line; pParsed is False when the answer holds no array.</summary>
/// <remarks>pOut is stdout and stderr together, so the array is cut out of it.</remarks>
function Findings(const pOut: string; out pParsed: Boolean): string;
begin
  Result:= '';
  var First: Integer:= pOut.IndexOf('[');
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Substring(First, pOut.LastIndexOf(']') - First + 1));
  try
    pParsed:= Doc is TJSONArray;
    if not pParsed then Exit;
    for var F: TJSONValue in TJSONArray(Doc) do
      if F.GetValue<string>('rule', '') = RULE then
        Result:= Result + Format('%s:%d %s'#10, [ExtractFileName(F.GetValue<string>('file_path', '')), F.GetValue<Integer>('start_line', 0),
          F.GetValue<string>('message', '')]);
  finally
    Doc.Free;
  end;
end;

procedure TDLTV280DeadlockTest.SetupFixture;
var
  Parsed: Boolean;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v280dead');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\dltester\areas\v280flow28\fixture\dead')) do
      TFile.Copy(F, Fx.P('src\' + ExtractFileName(F)));
    var Db: string:= Fx.P('dead.sqlite');
    var R: TC4Res:= Fx.Run(['index', '--project', Fx.P('src\DeadDemo.dpr'), '--db', Db, '--library-db', 'none']);
    FRec.Add('dead_index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    R:= Fx.Run(['lint-all', '--db', Db, '--json', '--quiet', '--rule', RULE]);
    var Found: string:= Findings(R.Out, Parsed);
    for var Id: string in FIRES do
    begin
      var At: string:= PlaceOf(Fx.P('src'), '// WAIT ' + Id) + ' ';
      var Need: string:= PlaceOf(Fx.P('src'), '// NEED ' + Id);
      var Hits: Integer:= 0;
      for var Line: string in Found.Split([#10]) do
        if Line.StartsWith(At) and Line.Contains(Need) then Inc(Hits);
      FRec.Add('fire_' + Id, Hits = 1, Format('%d finding(s) at %swith %s in: %s', [Hits, At, Need, Found]));
    end;
    for var Id: string in SILENT do
      FRec.Add('silent_' + Id, Parsed and not Found.Contains('btn' + Id + 'Click') and not Found.Contains('T' + Id + 'Work'), Found + R.Out.Substring(0, SHOWN));
    R:= Fx.Run(['lint-all', '--db', Db, '--json', '--quiet']);
    Found:= Findings(R.Out, Parsed);
    FRec.Add('dead_off_by_default', Parsed and (Found = ''), Found);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV280DeadlockTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV280DeadlockTest.DeadlockCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['dead_index', 'dead_off_by_default'];
  for var Id: string in FIRES do Result:= Result + ['fire_' + Id];
  for var Id: string in SILENT do Result:= Result + ['silent_' + Id];
end;

initialization
  TC4Registry.Add('DeadlockCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV280DeadlockTest);

end.
