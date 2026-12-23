unit DragLint.Plugin.Cmd.LazyInit;

{ 2.1 command (row F09): drag-lint > Refactor > Lazy Initialization... opens the shared refactor dialog
  (DragLint.Plugin.RefactorDialogIde) for the lazy-init verb: scope (the active unit or all), routine name,
  defer, Preview (refactor-preview/1), Apply (the preview's own apply_cmd). Registered in the 1.52 command
  table (DragLint.Plugin.Cmd152) by the initialization section; DragLint.Plugin.Editor is not edited.
  The dialog never saves: an unsaved target unit refuses Apply (1.70 rule). }

interface

implementation

uses
  System.SysUtils,
  Vcl.Dialogs,
  ToolsAPI,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialogIde,
  DragLint.Plugin.LazyInitFields,
  DragLint.Plugin.ThemeHook;

const
  COMMAND_ID = 'lazy-init';

{ The file of the top editor, '' when none is open. }
function ActiveFileName: string;
var
  ESS: IOTAEditorServices;
begin
  Result:= '';
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  if (ESS.TopView <> nil) and (ESS.TopView.Buffer <> nil) then Result:= ESS.TopView.Buffer.FileName;
end;

procedure InvokeLazyInit(Sender: TObject);
var
  Spec  : TRefactorDialogSpec;
  WhyNot: string;
begin
  if not NewIdeRefactorSpec('Lazy Initialization', COMMAND_ID, Spec, WhyNot) then
  begin
    IdeShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  Spec.Fields:= LazyInitFields(UnitNameOfFile(ActiveFileName));
  ShowIdeRefactorDialog(Spec);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'F09';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Enum Record Helper (symbol)...';  { owner order (v210f07 OWNER_ORDER): one anchor per item, a chain }
  Command.Caption:= 'Lazy Initialization...';
  Command.Visible:= True;
  Command.Click:= InvokeLazyInit;
  Command.Surfaces:= [csMainMenu];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
