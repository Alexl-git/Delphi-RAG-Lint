unit DLT.V311guiconv.ValidateScope;

/// <summary>Save checks the whole book for syntax and each changed block with its own pair of classes; a cancelled check is owed to the next Save.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-validate-scope.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>Save checks the whole book for syntax and each changed block with its own pair of classes; a cancelled check is owed to the next Save.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiValidateScopeTest = class(TGuiFixture)
  strict private
    procedure CancelledSave(pEd: TGuiEditor; const pBook: string);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311ValidateScopeCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..17] of string = (
    'main.window', 'automatch.disabled.no.rule', 'newconv.invoke', 'newconv.where.yes', 'newconv.done', 'automatch.enabled.with.rule', 'save1.invoke',
    'save1.window.appears', 'save1.cancel.closes', 'save1.status.cancelled', 'save1.wrote.unreachable.link', 'save2.invoke', 'save2.status.saved',
    'save2.revalidates.cancelled.block', 'resave.invoke', 'resave.unchanged.ok', 'resave.unchanged.fast', 'exit.no.prompt');

  PAIR_CALL = 'convert-validate*--from '; // the check of one block with its pair
  CANCELLED_MS = 60_000;
  OWED_MS = 5_000;

{ Seconds from a File > Save to a status line. }
function TimedSave(pEd: TGuiEditor; const pPattern, pFault: string; out pInvoked: Boolean; out pLine: string): Double;
begin
  var Start: UInt64:= GetTickCount64;
  pInvoked:= not TGuiWin.Planted(pFault) and pEd.Menu('File|Save');
  pEd.Wait(STEP_SEC,
    function: Boolean
    begin
      Result:= TGuiStage.Calls(Start) <> nil;
    end);
  pLine:= pEd.WaitStatus(pPattern, SLOW_SEC);
  Result:= (GetTickCount64 - Start) / MSecsPerSec;
end;

procedure TV311GuiValidateScopeTest.CancelledSave(pEd: TGuiEditor; const pBook: string);
begin
  TGuiStage.Slow(PAIR_CALL, CANCELLED_MS);
  var Since: UInt64:= GetTickCount64;
  Check('save1.invoke', not Planted('nosave') and pEd.Menu('File|Save'));
  var Window: HWND:= pEd.WaitCls(CLS_WAIT, STEP_SEC);
  Check('save1.window.appears', Window <> 0, pEd.Forms);
  { cancel in the check of the pair, after the one of the syntax }
  pEd.Wait(STEP_SEC,
    function: Boolean
    begin
      Result:= False;
      for var C: TEngineCall in TGuiStage.Calls(Since) do
        if C.Args.StartsWith('convert-validate') and C.Args.Contains('--from ') then Exit(True);
    end);
  if not Planted('nocancel') then TGuiWin.Click(TGuiWin.Button(Window, 'Cancel'));
  Check('save1.cancel.closes', (Window <> 0) and pEd.WaitGone(Window, CANCELLED_MS / MSecsPerSec / 2), pEd.Forms);
  TGuiStage.Slow(PAIR_CALL, OWED_MS);
  var Line: string:= pEd.WaitStatus('Validate: ', SLOW_SEC);
  Check('save1.status.cancelled', Match(Line, '^Saved Fix\.rules .*Validate: cancelled -- 1 changed block\(s\) not checked: Bde\.DBTables\.TTable'), Line);
  { the member is protected in the common ancestor: the engine warns about a link to it }
  Check('save1.wrote.unreachable.link', Match(Load(pBook), '^#link FieldOptions\.'), Flat(Load(pBook)));
  pEd.Idle;
end;

procedure TV311GuiValidateScopeTest.Drive;
var
  Invoked: Boolean;
  Line: string;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  { depth 2: a small tree that still reaches FieldOptions.AutoCreateMode; depth 1 does not }
  var Book: string:= Put('Fix.rules', if Planted('depth') then '#depth 1'#13#10 else '#depth 2'#13#10);
  var Ed: TGuiEditor:= TGuiEditor.Create([Book, '--project-db', Db]);
  try
    if not Check('main.window', Ed.Main <> 0) then Exit;
    Ed.Idle;
    Check('automatch.disabled.no.rule', not TGuiWin.MenuEnabled(Ed.Main, 'Mapping|Auto-Match'));
    var Classes: TWnds:= Ed.ClassBoxes;
    TGuiWin.SetText(Classes[0], if Planted('class') then 'Bde.DBTables.TNone' else 'Bde.DBTables.TTable');
    TGuiWin.SetText(Classes[1], 'FireDAC.Comp.Client.TFDTable');
    Check('newconv.invoke', Ed.Menu('Conversion|New Conversion'));
    var Why: string:= Ed.Answer('Yes', SLOW_SEC);
    Check('newconv.where.yes', Why = '', Why);
    Line:= Ed.WaitStatus('set and auto-matched|cancelled|not indexed', SLOW_SEC);
    Check('newconv.done', Match(Line, 'set and auto-matched'), Line);
    Ed.Idle;
    Check('automatch.enabled.with.rule', TGuiWin.MenuEnabled(Ed.Main, 'Mapping|Auto-Match'));

    CancelledSave(Ed, Book);
    var Owed: Double:= TimedSave(Ed, 'Validate: OK, \d+ warning|failed|error', 'latersaves', Invoked, Line);
    Check('save2.invoke', Invoked);
    Check('save2.status.saved', Match(Line, '^Saved Fix\.rules'), Line);
    Check('save2.revalidates.cancelled.block', Match(Line, 'Validate: OK, [1-9]\d* warning\(s\) -- see marked rules'), Format('%s [%.1f s]', [Line, Owed]));
    Ed.Idle;
    if Planted('changed') then
    begin
      Ed.Menu('Mapping|Auto-Match');
      Ed.Idle;
      TGuiStage.Slow('convert-validate', CANCELLED_MS);
    end;
    var Again: Double:= TimedSave(Ed, 'Validate: OK$', 'lostresave', Invoked, Line);
    Check('resave.invoke', Invoked);
    Check('resave.unchanged.ok', Match(Line, 'Validate: OK$'), Format('%s [%.1f s]', [Line, Again]));
    Check('resave.unchanged.fast', Again < Owed, Format('owed %.1f s, unchanged %.1f s', [Owed, Again]));
    Ed.Idle;
    if Planted('dirty') then
    begin
      Ed.Menu('Uses Units|Add unit...');
      Ed.PickTyped('Add unit (#use)', 'LateUnit');
      Ed.Idle;
    end;
    Ed.Menu('File|Exit');
    Check('exit.no.prompt', (Ed.WaitCls(CLS_MESSAGE, ABSENT_SEC) = 0) and Ed.Ended(ABSENT_SEC * 10), Ed.Forms);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiValidateScopeTest.V311ValidateScopeCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311ValidateScopeCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiValidateScopeTest);

end.