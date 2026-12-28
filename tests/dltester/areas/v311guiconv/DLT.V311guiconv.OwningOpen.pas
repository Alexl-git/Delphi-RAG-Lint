unit DLT.V311guiconv.OwningOpen;

/// <summary>A double-click on a class whose rule is in another book is an Open: it asks before unsaved changes are lost, and only then.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-owning-open.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>A double-click on a class whose rule is in another book is an Open: it asks before unsaved changes are lost, and only then.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiOwningOpenTest = class(TGuiFixture)
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311OwningOpenCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..5] of string = (
    'main.window', 'owning.row.found', 'use.invoke', 'use.picker', 'owning.dirty.prompts.cancel.keeps.book', 'owning.clean.opens.without.prompt');

procedure TV311GuiOwningOpenTest.Drive;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  var Book: string:= Put('books\Book1.rules', '#use AnchorUnit1'#13#10);
  Put('books\Book2.rules', '#convert Zed.TZedPanel -> Zed.TZedPanelNew'#13#10'#link Caption <- Caption'#13#10);
  var Dfm: string:= Put('books\Fx.dfm', 'object Fx: TFx'#13#10'  object P1: TZedPanel'#13#10'  end'#13#10'end'#13#10);
  var Ed: TGuiEditor:= TGuiEditor.Create([Book, '--form', Dfm, '--project-db', Db]);
  try
    if not Check('main.window', Ed.Main <> 0) then Exit;
    Ed.Idle;
    Ed.ShowTab('Classes');
    var Rows: string:= string.Join(' | ', TGuiWin.ListTexts(Ed.ClassList));
    Check('owning.row.found', Match(Rows, '\bTZedPanel\b'), 'rows: ' + Rows);

    Check('use.invoke', Ed.Menu('Uses Units|Add unit...'));
    var Why: string:= Ed.PickTyped('Add unit (#use)', 'GuardUnitY');
    Check('use.picker', Why = '', Why);
    Ed.Idle;
    Why:= Ed.OpenClass('TZedPanel');
    if Why = '' then Why:= Ed.Answer('Cancel');
    Ed.Idle;
    var Raw: string:= Ed.Raw;
    Check('owning.dirty.prompts.cancel.keeps.book', (Why = '') and Match(Raw, '^#use GuardUnitY\s*$') and not Match(Raw, 'TZedPanel'), Format('answer: %s raw: %s', [Why, Flat(Raw)]));

    Ed.Menu('File|Save');
    TGuiEditor.Wait(STEP_SEC,
      function: Boolean
      begin
        Result:= Load(Book).Contains('GuardUnitY');
      end);
    Ed.Idle;
    if Planted('unsaved') then
    begin
      Ed.Menu('Uses Units|Add unit...');
      Ed.PickTyped('Add unit (#use)', 'GuardUnitZ');
      Ed.Idle;
    end;
    Why:= Ed.OpenClass('TZedPanel');
    var Prompt: HWND:= 0;
    TGuiEditor.Wait(SLOW_SEC,
      function: Boolean
      begin
        Prompt:= Ed.WaitCls(CLS_MESSAGE, 0);
        if Prompt = 0 then Raw:= Ed.Raw;
        Result:= (Prompt <> 0) or Match(Raw, '^#convert Zed\.TZedPanel');
      end);
    Check('owning.clean.opens.without.prompt', (Why = '') and (Prompt = 0) and Match(Raw, '^#convert Zed\.TZedPanel'), Format('%s prompt=%s forms: %s raw: %s',
      [Why, BoolToStr(Prompt <> 0, True), Ed.Forms, Flat(Raw)]));
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiOwningOpenTest.V311OwningOpenCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311OwningOpenCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiOwningOpenTest);

end.