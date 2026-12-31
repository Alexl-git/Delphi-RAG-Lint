program AskChild;

{ Shows a message box with the text ParamStr(1) and the caption ParamStr(2) and waits for an answer, for ever.
  The program under test of DLT.SelfTest.GuiWatch. }

uses
  Winapi.Windows;

begin
  MessageBox(0, PChar(ParamStr(1)), PChar(ParamStr(2)), MB_OK);
end.
