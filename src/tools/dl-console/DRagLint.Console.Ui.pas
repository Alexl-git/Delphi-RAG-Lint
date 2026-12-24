unit DRagLint.Console.Ui;

/// <summary>Small helpers every part of the DL Console window shares: the file/folder picker and the test marks.</summary>
/// <remarks>VCL, main thread only. The test marks are the window property 'dl:&lt;name&gt;' that the GUI tests of
/// tests\dltester\common\DLT.GuiDriver.pas look for; they are set only after <c>--test-names</c>.</remarks>

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Menus;

/// <summary>Switches the test marks on (the program does it for <c>--test-names</c>).</summary>
/// <param name="pOn">True to mark controls.</param>
procedure SetTestNames(pOn: Boolean);

/// <summary>Marks one control with the window property 'dl:&lt;pName&gt;' when test marks are on.</summary>
/// <param name="pControl">The control; its window handle is created.</param>
/// <param name="pName">The name the driver finds it by.</param>
procedure MarkForTest(pControl: TWinControl; const pName: string);

/// <summary>Publishes the drop-down menus of the main menu for the GUI tests when test marks are on.</summary>
/// <param name="pForm">The window that carries the menu; its window handle is created.</param>
/// <param name="pMenu">Its main menu.</param>
/// <remarks>A VCL style draws the menu bar itself and detaches the native menu (GetMenu returns 0), so a test cannot find
/// the menu through the window. The window property 'dl:menu&lt;n&gt;' (n = zero-based top item) holds the HMENU of the n-th
/// drop-down: the driver reads its item ids and check marks from there and sends WM_COMMAND, as a click does.</remarks>
procedure MarkMenuForTest(pForm: TWinControl; pMenu: TMainMenu);

/// <summary>Marks every windowed component below pRoot (frames and their children) by its component name.</summary>
/// <param name="pRoot">The form or frame whose owned components are walked.</param>
procedure MarkTree(pRoot: TComponent);

/// <summary>Lets the user pick a file or a folder.</summary>
/// <param name="pOwner">The window the dialog belongs to.</param>
/// <param name="pCurrent">The text of the box; it is the start file name unless it holds a path.</param>
/// <param name="pFolder">True to pick a folder.</param>
/// <param name="pPath">The choice; '' when cancelled.</param>
/// <returns>True when the user chose something.</returns>
function PickPath(pOwner: TWinControl; const pCurrent: string; pFolder: Boolean; out pPath: string): Boolean;

implementation

uses
  System.SysUtils,
  Vcl.Dialogs,
  Winapi.Windows;

const
  PROP_PREFIX = 'dl:';

var
  GTestNames: Boolean;

procedure SetTestNames(pOn: Boolean);
begin
  GTestNames := pOn;
end;

procedure MarkForTest(pControl: TWinControl; const pName: string);
begin
  if GTestNames then
    SetProp(pControl.Handle, PChar(PROP_PREFIX + pName), 1);
end;

procedure MarkMenuForTest(pForm: TWinControl; pMenu: TMainMenu);
var
  I: Integer;
begin
  if GTestNames then
    for I := 0 to pMenu.Items.Count - 1 do
      SetProp(pForm.Handle, PChar(PROP_PREFIX + 'menu' + IntToStr(I)), pMenu.Items[I].Handle);
end;

procedure MarkTree(pRoot: TComponent);
var
  I: Integer;
begin
  for I := 0 to pRoot.ComponentCount - 1 do
  begin
    if pRoot.Components[I] is TWinControl then
      MarkForTest(TWinControl(pRoot.Components[I]), pRoot.Components[I].Name);
    MarkTree(pRoot.Components[I]);
  end;
end;

function PickPath(pOwner: TWinControl; const pCurrent: string; pFolder: Boolean; out pPath: string): Boolean;
var
  Dialog: TFileOpenDialog;
begin
  Dialog := TFileOpenDialog.Create(nil);
  try
    Dialog.Options := if pFolder then [fdoPickFolders, fdoPathMustExist] else [fdoNoChangeDir];
    Dialog.FileName := if pCurrent.Contains(PathSep) then '' else pCurrent;
    Result := Dialog.Execute(pOwner.Handle);
    pPath := if Result then Dialog.FileName else '';
  finally
    Dialog.Free;
  end;
end;

end.
