unit DLT.V311guiconv.ConvertBatch;

/// <summary>Two units go to the engine in one call; with the switch CONVRULES_BATCH=off there is one call per unit.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-convert-batch.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>What one conversion of the two units showed.</summary>
  TBatchRun = record
    /// <summary>The columns with the backup files, joined.</summary>
    Backups: string;
    /// <summary>How many units each call of the engine carried.</summary>
    Calls: TArray<Integer>;
    /// <summary>The status line while the engine worked.</summary>
    Progress: string;
    /// <summary>The column with the outcome of each unit, joined.</summary>
    States: string;
    /// <summary>The status line at the end.</summary>
    Status: string;
  end;

  /// <summary>Two units go to the engine in one call; with the switch CONVRULES_BATCH=off there is one call per unit.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiConvertBatchTest = class(TGuiFixture)
  strict private
    function Convert(const pTag, pSwitch, pDb: string): TBatchRun;
    procedure Files;
    function Report: string;
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311ConvertBatchCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.ConvertTab,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..21] of string = (
    'fixture.index', 'batch.main.window', 'batch.menu.convert', 'batch.tab.controls', 'batch.books.listed', 'batch.units.added',
    'batch.run.progress.batch', 'batch.one.engine.call', 'batch.report.batch.note', 'batch.convert.two.converted', 'batch.convert.summary',
    'batch.convert.grid.backups', 'batch.convert.bck1', 'batch.convert.files.changed', 'batch.report.final.reindex', 'proof.env.off.reset',
    'off.main.window', 'off.menu.convert', 'off.tab.controls', 'off.books.listed', 'off.units.added', 'proof.env.off');

  COL_STATUS = 2;
  COL_BACKUP = 5;
  COL_BACKUP_DFM = 6;
  VARIABLE = 'CONVRULES_BATCH';
  APPLY_MS = 4_000; // long enough to read the status line of the call
  BOOK = '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls'#13#10'#link Caption <- Caption'#13#10'#link Left <- Left'#13#10'#link Top <- Top'#13#10;

function Second(const pText: string): string;
begin
  Result:= pText.Replace('FixUnit', 'Second').Replace('FixForm', 'SecondForm').Replace('Label1', 'Label2');
end;

{ The report of the only run; '' = none, or more than one. }
function TV311GuiConvertBatchTest.Report: string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(P('rules'), 'convert-run-*.txt');
  Result:= if Length(Files) = 1 then Load(Files[0]) else '';
end;

function TV311GuiConvertBatchTest.Convert(const pTag, pSwitch, pDb: string): TBatchRun;
begin
  Result:= Default(TBatchRun);
  SetEnvironmentVariable(VARIABLE, if pSwitch = '' then nil else PChar(pSwitch));
  var Ed: TGuiEditor;
  try
    Ed:= TGuiEditor.Create([P('rules\Fix.rules'), '--project-db', pDb]);
  finally
    SetEnvironmentVariable(VARIABLE, nil);
  end;
  try
    if not Check(pTag + '.main.window', Ed.Main <> 0) then Exit;
    Ed.Idle;
    var Tab: TConvertTab:= TConvertTab.Open(Ed);
    Check(pTag + '.menu.convert', Ed.TabUp('Convert'));
    if not Check(pTag + '.tab.controls', Tab.Found, Tab.Text) then Exit;
    Check(pTag + '.books.listed', (TGuiWin.ListCount(Tab.Books) = 1) and TGuiWin.ListTexts(Tab.Books)[0].StartsWith('Fix.rules'), string.Join(' | ', TGuiWin.ListTexts(Tab.Books)));
    Tab.CheckAll;
    var Why: string:= Tab.Add(P('prj\FixUnit.pas'));
    if not Planted('oneunit') then Why:= Why + Tab.Add(P('prj\Second.pas'));
    Check(pTag + '.units.added', (Why = '') and (Tab.Listed = 'FixUnit.pas,Second.pas'), Why + ' ' + Tab.Listed);
    TGuiStage.Slow('convert-apply', APPLY_MS);
    var Since: UInt64:= GetTickCount64;
    TGuiWin.Click(Tab.ConvertButton);
    Result.Progress:= Ed.WaitStatus('applying (units 1-2 of 2 in one batch|\()', STEP_SEC);
    Ed.WaitStatus('^(Converted|\[!\]) ', SLOW_SEC);
    Ed.Idle;
    TGuiStage.Slow('none', 0);
    for var C: TEngineCall in TGuiStage.Calls(Since) do
      if C.Args.Contains('convert-apply') then Result.Calls:= Result.Calls + [Matches(C.Args, '--unit\b')];
    Result.Status:= Ed.Status;
    Result.States:= JoinedColumn(Tab.Grid, COL_STATUS);
    Result.Backups:= JoinedColumn(Tab.Grid, COL_BACKUP) + ';' + JoinedColumn(Tab.Grid, COL_BACKUP_DFM);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiConvertBatchTest.Files;
begin
  var Names: TArray<string>:= ['FixUnit.pas', 'FixUnit.dfm', 'Second.pas', 'Second.dfm'];
  var Missing: string:= '';
  for var Name: string in Names do
    if not TFile.Exists(P('prj\' + Name + '.BCK1')) then Missing:= Missing + Name + ' ';
  Check('batch.convert.bck1', (Missing = '') and Load(P('prj\FixUnit.pas.BCK1')).Contains('TLabel') and Load(P('prj\Second.pas.BCK1')).Contains('TLabel'), 'without a backup: ' + Missing);
  Check('batch.convert.files.changed', Load(P('prj\FixUnit.pas')).Contains('TStaticText') and Load(P('prj\Second.pas')).Contains('TStaticText') and
    Load(P('prj\FixUnit.dfm')).StartsWith('object ') and Load(P('prj\Second.dfm')).StartsWith('object '));
end;

procedure TV311GuiConvertBatchTest.Drive;
begin
  Put('rules\Fix.rules', BOOK);
  Put('prj\Second.pas', Second(FIX_PAS));
  Put('prj\Second.dfm', Second(FIX_DFM));
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM, 'Second');
  Check('fixture.index', TFile.Exists(Db));
  var Run: TBatchRun:= Convert('batch', if Planted('nobatch') then 'off' else '', Db);
  var Text: string:= Report;
  Check('batch.run.progress.batch', Match(Run.Progress, '^Book 1 of 1 Fix: applying units 1-2 of 2 in one batch \(\d+:\d\d, total \d+:\d\d\)$'), Run.Progress);
  Check('batch.one.engine.call', (Length(Run.Calls) = 1) and (Run.Calls[0] = 2), Format('calls: %d', [Length(Run.Calls)]));
  Check('batch.report.batch.note', (Matches(Text, '^\t\tnote\t+batch:') = 1) and Match(Text, '^\t\tnote\t+batch: 2 unit\(s\) -- 2 ok'), Flat(Text));
  Check('batch.convert.two.converted', Run.States = 'converted,converted', Run.States);
  Check('batch.convert.summary', Match(Run.Status, '^Converted 2 of 2 unit x book pair\(s\); 0 failed and were restored\..*Report: '), Run.Status);
  Check('batch.convert.grid.backups', Run.Backups = 'FixUnit.pas.BCK1,Second.pas.BCK1;FixUnit.dfm.BCK1,Second.dfm.BCK1', Run.Backups);
  Files;
  Check('batch.report.final.reindex', Text.Contains('Final reindex'#9'ok') and Text.Contains('Run'#9'completed') and Text.Contains('Second.dfm.BCK1'), Flat(Text));

  { the units as they were, and the switch off }
  for var F: string in TDirectory.GetFiles(P('prj'), '*.BCK*') + TDirectory.GetFiles(P('rules'), 'convert-run-*.txt') do TFile.Delete(F);
  Put('prj\Second.pas', Second(FIX_PAS));
  Put('prj\Second.dfm', Second(FIX_DFM));
  Put('prj\FixUnit.pas', FIX_PAS);
  Put('prj\FixUnit.dfm', FIX_DFM);
  TGuiStage.Reindex(P('prj'));
  Check('proof.env.off.reset', not Load(P('prj\FixUnit.pas')).Contains('TStaticText') and (Report = '') and not Planted('noreset'));
  Run:= Convert('off', if Planted('stillbatch') then '' else 'off', Db);
  Text:= Report;
  var OneByOne: Boolean:= (Length(Run.Calls) = 2) and (Run.Calls[0] = 1) and (Run.Calls[1] = 1);
  var Silent: Boolean:= not Run.Progress.Contains('in one batch') and (Text <> '') and not Text.Contains('batch:');
  Check('proof.env.off', OneByOne and Silent and (Run.States = 'converted,converted'), Format('%s; calls: %d; %s; %s', [Run.Progress, Length(Run.Calls), Run.States, Flat(Text)]));
end;

procedure TV311GuiConvertBatchTest.V311ConvertBatchCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311ConvertBatchCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiConvertBatchTest);

end.