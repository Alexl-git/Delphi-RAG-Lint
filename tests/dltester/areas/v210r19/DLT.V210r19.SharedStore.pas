unit DLT.V210r19.SharedStore;

/// <summary>The console's Settings tab hosts the plugin's option frames, which read and write ONE store: a value a page
/// saves is what LoadSettings (the plugin's reader) returns, and a value the plugin saved shows in the page.</summary>
/// <remarks>The test borrows the plugin's registry values for a moment: it keeps the owner's settings and puts them back
/// in TearDown. The page is hosted the way R18 hosts the Linter page (a hidden form). Category v210r19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.Settings;

type
  /// <summary>In-process: the Editor page, as the tab hosts it.</summary>
  [TestFixture]
  [Category('v210r19')]
  TDLTV210R19SharedStoreTest = class
  strict private
    FKept: TDragLintSettings;
  public
    /// <summary>Keeps the stored settings.</summary>
    [Setup] procedure Setup;
    /// <summary>Puts the stored settings back.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Ticking a box on the page and saving changes what the plugin's reader returns, and nothing else.</summary>
    [Test] procedure PageSave_IsWhatThePluginReads;
    /// <summary>A value the plugin saved shows on the page after Load.</summary>
    [Test] procedure PluginSave_ShowsOnThePage;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.StdCtrls,
  DragLint.Plugin.OptionsFrames;

const
  HOVER_CAPTION = 'Enable Hover at Cursor';

function FindCheck(pRoot: TWinControl; const pCaption: string): TCheckBox;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to pRoot.ControlCount - 1 do
  begin
    if (pRoot.Controls[I] is TCheckBox) and (TCheckBox(pRoot.Controls[I]).Caption = pCaption) then
      Exit(TCheckBox(pRoot.Controls[I]));
    if pRoot.Controls[I] is TWinControl then
    begin
      Result := FindCheck(TWinControl(pRoot.Controls[I]), pCaption);
      if Result <> nil then
        Exit;
    end;
  end;
end;

procedure TDLTV210R19SharedStoreTest.Setup;
begin
  FKept := LoadSettings;
end;

procedure TDLTV210R19SharedStoreTest.TearDown;
begin
  SaveSettings(FKept);
end;

procedure TDLTV210R19SharedStoreTest.PageSave_IsWhatThePluginReads;
var
  Form: TForm;
  Page: TDLEditorOptionsFrame;
  Box: TCheckBox;
  S: TDragLintSettings;
begin
  S := FKept;
  S.EnableHover := False;
  SaveSettings(S);
  Form := TForm.CreateNew(nil);
  try
    Page := TDLEditorOptionsFrame.Create(Form);
    Page.Parent := Form;
    Page.Load;
    Box := FindCheck(Page, HOVER_CAPTION);
    Assert.IsNotNull(Box, 'the Editor page has the hover box');
    Assert.IsFalse(Box.Checked, 'the page read the store');
    Box.Checked := True;
    Assert.IsFalse(LoadSettings.EnableHover, 'nothing is stored before Save (positive control)');
    Page.Save;
  finally
    Form.Free;
  end;
  S := LoadSettings;
  Assert.IsTrue(S.EnableHover, 'the plugin reads what the page saved');
  Assert.AreEqual(FKept.ExePath, S.ExePath, 'other fields untouched');
  Assert.AreEqual(FKept.AutoIndex, S.AutoIndex, 'other fields untouched (2)');
end;

procedure TDLTV210R19SharedStoreTest.PluginSave_ShowsOnThePage;
var
  Form: TForm;
  Page: TDLEditorOptionsFrame;
  S: TDragLintSettings;
begin
  S := FKept;
  S.EnableHover := True;
  SaveSettings(S);
  Form := TForm.CreateNew(nil);
  try
    Page := TDLEditorOptionsFrame.Create(Form);
    Page.Parent := Form;
    Page.Load;
    Assert.IsTrue(FindCheck(Page, HOVER_CAPTION).Checked, 'the page shows the stored True');
    S.EnableHover := False;
    SaveSettings(S);
    Page.Load;
    Assert.IsFalse(FindCheck(Page, HOVER_CAPTION).Checked, 'and back: the plugin saved False');
  finally
    Form.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210R19SharedStoreTest);

end.
