unit DLT.T3s6.Formsmap;

/// <summary>Twin of run_formsmap.ps1 (drag-lint forms-csv smoke test): index the formsmap fixture project, run forms-csv and assert the v6 navigation CSV (header, one row per form, how-to-open paths, handler, confidence, provenance footer, no data module, no backup copy, no duplicate row, the call finishes in time); then the same for the v4 fixture (interface dispatch, proc-var hook).</summary>
/// <remarks>32 runner checks -> 32 tests, 1:1. The fixtures tests\fixtures\formsmap and formsmap-v4 are copied into a scratch folder (the engine writes only the --db and --out files there; the runner indexes them in place). Every engine call is a SPAWNED engine (the lane engine as the runner gets it with -Exe). The runner's cwd is neutral; here it is the scratch folder. Category t3s6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_formsmap.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s6')]
  TDLT3s6FormsmapTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FormsmapCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s6.Common;

/// <summary>Copies a fixture project into the scratch folder, indexes it, runs forms-csv and records the runner's three checks of that arm ("index fixture exits 0", "forms-csv exits 0", "csv exists", each behind the prefix).</summary>
/// <param name="pRec">The check recorder.</param>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pFixture">Fixture folder name below tests\fixtures.</param>
/// <param name="pTag">'' for the v6 arm, '4' for the v4 arm: names the scratch sub folder (fx / fx4), the index (fixture.sqlite / fixture4.sqlite), the csv (forms.csv / forms4.csv) and the check id prefix ('' / 'v4: ').</param>
/// <param name="pProj">Project file name inside the fixture.</param>
/// <param name="pSeconds">Wall clock of the forms-csv call.</param>
/// <returns>The csv text; empty when the file was not written.</returns>
function IndexAndCsv(pRec: TC4Rec; pFx: TC4Fx; const pFixture, pProj, pTag: string; out pSeconds: Double): string;
begin
  var Prefix: string:= (if pTag = '' then '' else 'v' + pTag + ': ');
  var Sub: string:= 'fx' + pTag;
  pFx.CopyFixture('tests\fixtures\' + pFixture, Sub);
  var Db: string:= pFx.P('fixture' + pTag + '.sqlite');
  var Csv: string:= pFx.P('forms' + pTag + '.csv');
  var Ri: TDLProcResult:= TT3.Go(pFx, ['index', pFx.P(Sub), '--db', Db]);
  pRec.Add(Prefix + 'index fixture exits 0', Ri.ExitCode = 0, 'exit ' + IntToStr(Ri.ExitCode));
  var Sw: TStopwatch:= TStopwatch.StartNew;
  var Rc: TDLProcResult:= TT3.Go(pFx, ['forms-csv', '--project', pFx.P(Sub + '\' + pProj), '--db', Db, '--out', Csv]);
  Sw.Stop;
  pSeconds:= Sw.Elapsed.TotalSeconds;
  pRec.Add(Prefix + 'forms-csv exits 0', Rc.ExitCode = 0, 'exit ' + IntToStr(Rc.ExitCode) + ' ' + Rc.Both);
  pRec.Add(Prefix + 'csv exists', TFile.Exists(Csv));
  Result:= (if TFile.Exists(Csv) then TFile.ReadAllText(Csv) else '');
end;
procedure TDLT3s6FormsmapTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s6formsmap');
  try
    var Secs: Double;
    var Text: string:= IndexAndCsv(FRec, Fx, 'formsmap', 'Demo.dproj', '', Secs);
    // v6 (forms-csv algorithm 6): rows are parsed against the known header; a text cell is asserted per row, not as a substring.
    var T: TFormsCsv:= TT3s6.ParseFormsCsv(Text, 1);
    FRec.Add('column header is row 1', (Length(T.Lines) > 0) and (T.Lines[0] = TT3s6.V6Header), 'got [' + (if Length(T.Lines) > 0 then T.Lines[0] else '') + ']');
    FRec.Add('frmMain row present', T.HasRow('frmMain'));
    FRec.Add('frmList row present', T.HasRow('frmList'));
    FRec.Add('frmEdit row present', T.HasRow('frmEdit'));
    FRec.Add('data module excluded', not C4Rx(Text, 'dmDemo'));
    // 7 forms + 1 column-header + 1 provenance-footer = 9.
    FRec.Add('row count is 7 forms + 1 header + 1 footer', Length(T.Lines) = 9, 'rows ' + IntToStr(Length(T.Lines)));  // dl:ok magic-literal@57e2 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var Algo: string:= TRegEx.Match(TFile.ReadAllText(TDLPaths.Repo('src\forms\DRagLint.FormsMap.pas')), 'FORMS_CSV_ALGORITHM\s*=\s*''(\d+)''').Groups[1].Value;
    FRec.Add('provenance is footer (last row, in Notes col)', (Algo <> '') and (Length(T.Lines) > 0) and C4Rx(T.Lines[High(T.Lines)], '^,{13}"# forms-csv algorithm v' + Algo + ' '));
    FRec.Add('frmMain is root', SameText(T.Cell('frmMain', 'How to open'), 'Main form (opens at startup)'));
    FRec.Add('frmList via Lists', SameText(T.Cell('frmList', 'How to open'), 'Lists'));
    FRec.Add('frmEdit via Lists > Edit Item', SameText(T.Cell('frmEdit', 'How to open'), 'Lists -> in frmList: Edit Item'));
    FRec.Add('frmChild via named ctor', SameText(T.Cell('frmChild', 'How to open'), 'Lists -> in frmList: Open Child'));
    FRec.Add('action-bound caption (Reports)', SameText(T.Cell('frmReports', 'How to open'), 'Reports'));
    FRec.Add('action-bound handler', SameText(T.Cell('frmReports', 'Handler'), 'TfrmMain.actReportsExecute'));
    FRec.Add('keep-the-gap: handler-only', SameText(T.Cell('frmGap', 'How to open'), '(no control: TfrmMain.OpenGap)') and SameText(T.Cell('frmGap', 'Confidence'), 'handler-only'));
    FRec.Add('frmList opened by helper', SameText(T.Cell('frmList', 'Opened by'), 'TfrmMain.OpenLists'));
    FRec.Add('unreachable form', SameText(T.Cell('frmLonely', 'How to open'), '(no path from frmMain)') and SameText(T.Cell('frmLonely', 'Confidence'), 'unresolved'));
    FRec.Add('traced rows say so', SameText(T.Cell('frmEdit', 'Confidence'), 'traced'));
    // a real bound on the wall clock of the forms-csv call (the runner: 60 s)
    FRec.Add('no hang: forms-csv completed within 60 s', Secs < 60, FormatFloat('0.00', Secs) + 's');  // dl:ok magic-literal@bcff -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    // Task 7b: root regression (bootstrap procedure must not steal root)
    FRec.Add('root regression: frmMain root', SameText(T.Cell('frmMain', 'How to open'), 'Main form (opens at startup)'));
    FRec.Add('root regression: frmEdit still reachable', SameText(T.Cell('frmEdit', 'How to open'), 'Lists -> in frmList: Edit Item'));
    // Task 7b: backup copy exclusion
    FRec.Add('backup copy excluded', not C4Rx(Text, '- Copy'));
    FRec.Add('no duplicate frmEdit', T.CountOf('frmEdit') = 1, 'count ' + IntToStr(T.CountOf('frmEdit')));

    // v4 fixture: interface-dispatch + hook-registration navigation
    var Secs4: Double;
    var T4: TFormsCsv:= TT3s6.ParseFormsCsv(IndexAndCsv(FRec, Fx, 'formsmap-v4', 'Demo4.dproj', '4', Secs4), 1);
    FRec.Add('v4: header present', (Length(T4.Lines) > 0) and (T4.Lines[0] = TT3s6.V6Header));
    FRec.Add('v4: footer/provenance line present', (Length(T4.Lines) > 0) and C4Rx(T4.Lines[High(T4.Lines)], '^,{13}"# forms-csv algorithm v'));
    // Layer 1: interface-dispatch bridge; the index follows the interface hop and says which one (the text scan stays the fallback for the proc-var hook)
    FRec.Add('v4: frmDirect4 via interface dispatch',
      SameText(T4.Cell('frmDirect4', 'How to open'), 'Plan') and SameText(T4.Cell('frmDirect4', 'Notes'), 'found by: index; via uPlanIntf4.IThingPlan4.EditThing (interface dispatch)'),
      'got [' + T4.Cell('frmDirect4', 'How to open') + '] [' + T4.Cell('frmDirect4', 'Notes') + ']');
    // Layer 1 + Layer 2: interface dispatch + proc-var hook
    FRec.Add('v4: frmHooked4 via interface dispatch + hook',
      SameText(T4.Cell('frmHooked4', 'How to open'), 'Plan') and SameText(T4.Cell('frmHooked4', 'Opened by'), 'uHookReg4.ShowThing4'),
      'got [' + T4.Cell('frmHooked4', 'How to open') + '] [' + T4.Cell('frmHooked4', 'Opened by') + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s6FormsmapTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s6FormsmapTest.T1FormsmapCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REG: index fixture exits 0
  //REG: forms-csv exits 0
  //REG: csv exists
  //REG: v4: index fixture exits 0
  //REG: v4: forms-csv exits 0
  //REG: v4: csv exists
  //REGISTRY-BEGIN
  TC4Registry.Add('T1FormsmapCheck', [
    'column header is row 1', 'frmMain row present', 'frmList row present', 'frmEdit row present', 'data module excluded',
    'row count is 7 forms + 1 header + 1 footer', 'provenance is footer (last row, in Notes col)', 'frmMain is root', 'frmList via Lists',
    'frmEdit via Lists > Edit Item', 'frmChild via named ctor', 'action-bound caption (Reports)', 'action-bound handler', 'keep-the-gap: handler-only',
    'frmList opened by helper', 'unreachable form', 'traced rows say so', 'no hang: forms-csv completed within 60 s', 'root regression: frmMain root',
    'root regression: frmEdit still reachable', 'backup copy excluded', 'no duplicate frmEdit', 'v4: header present', 'v4: footer/provenance line present',
    'v4: frmDirect4 via interface dispatch', 'v4: frmHooked4 via interface dispatch + hook', 'index fixture exits 0', 'forms-csv exits 0', 'csv exists',
    'v4: index fixture exits 0', 'v4: forms-csv exits 0', 'v4: csv exists']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s6FormsmapTest);

end.
