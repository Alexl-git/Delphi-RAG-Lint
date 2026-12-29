unit DLT.Hyg.Style;

/// <summary>A VCL style one fixture leaves behind is gone when the next one starts.</summary>
/// <remarks>Category hyg. Found in 2.12: the first form with the shared theme sets a style for the whole process, and DLT.V311forms.Window and
/// DLT.V270idefix27.Dialogs were red, but only behind such a form. The two fixtures run in the order of their registration.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The fixture that leaves a style behind.</summary>
  [TestFixture]
  [Category('hyg')]
  THygStyle1LeavesOneTest = class
  public
    /// <summary>Sets a VCL style of this program and does not take it back.</summary>
    [Test] procedure SetsAStyle;
  end;

  /// <summary>The fixture behind it.</summary>
  [TestFixture]
  [Category('hyg')]
  THygStyle2IsGoneTest = class
  public
    /// <summary>The system style is active again, and a form has its menu bar: the client area is lower by one menu.</summary>
    [Test] procedure NextFixtureHasTheSystemStyle;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.Forms,
  Vcl.Menus,
  Vcl.Themes;

type
  TMenuHost = class(TForm)
  end;

var
  GLeft: Boolean;

procedure THygStyle1LeavesOneTest.SetsAStyle;
begin
  for var Name: string in TStyleManager.StyleNames do
    if not GLeft and not SameText(Name, TStyleManager.SystemStyleName) then GLeft:= TStyleManager.TrySetStyle(Name, False);
  Assert.IsTrue(GLeft and TStyleManager.IsCustomStyleActive, 'control: this program has a style and it is active');
end;

procedure THygStyle2IsGoneTest.NextFixtureHasTheSystemStyle;
begin
  if not GLeft then Assert.Pass('SKIP: runs behind THygStyle1LeavesOneTest');
  Assert.IsFalse(TStyleManager.IsCustomStyleActive, 'a style is active');
  var Host: TMenuHost:= TMenuHost.CreateNew(nil);
  try
    Host.Menu:= TMainMenu.Create(Host);
    Host.Menu.Items.Add(NewItem('File', 0, False, True, nil, 0, 'File1'));
    Host.HandleNeeded;
    Assert.IsTrue(GetMenu(Host.Handle) <> 0, 'the window has no menu');
  finally
    Host.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(THygStyle1LeavesOneTest);
  TDUnitX.RegisterTestFixture(THygStyle2IsGoneTest);

end.
