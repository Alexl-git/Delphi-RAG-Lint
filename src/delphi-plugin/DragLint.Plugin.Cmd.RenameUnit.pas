unit DragLint.Plugin.Cmd.RenameUnit;

{ 2.13 command: Rename Unit... in drag-lint > Refactor, beside Rename Symbol.

  Opens the shared refactor dialog (RefactorDialogIde) for the unit in the editor: a new name, and the other projects of the open group. Preview shows
  every file with its new name, Apply runs the preview's own apply_cmd (compile gate, one undo record) and refuses while a file of the change has
  unsaved text. Afterwards the module of the old file is closed, because its file is gone, and the new file is opened. The IDE reloads the project when
  it sees the changed .dproj; the last message says what to do when the Project Manager still shows the old name.

  Registered in the 1.52 command table (DragLint.Plugin.Cmd152) by the initialization section below. }

interface

implementation

uses
  System.SysUtils,
  ToolsAPI,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.MessageLoop,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialogIde,
  DragLint.Plugin.RenameUnitSpec,
  DragLint.Plugin.Telemetry,
  DragLint.Plugin.ThemeHook;

const
  COMMAND_ID = 'change-name-of-unit'; { the table is laid out by id, and Change Signature is placed after this item: this id has to come first }
  EXT_PAS = '.pas';

{ The other projects of the open group. }
function OtherGroupProjects(const pActive: string): TArray<string>;
var
  Services: IOTAModuleServices;
begin
  Result:= nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, Services) then Exit;
  var Group: IOTAProjectGroup:= Services.MainProjectGroup;
  if Group = nil then Exit;
  for var I:= 0 to Group.ProjectCount - 1 do
    if not SameText(Group.Projects[I].FileName, pActive) then Result:= Result + [Group.Projects[I].FileName];
end;

{ The editor follows the file. Only strings are captured: no OTAPI interface may outlive the callback. }
procedure FollowFile(const pOld, pNew: string);
begin
  RunInMessageLoop(
    procedure
    var
      Services: IOTAModuleServices;
      Actions: IOTAActionServices;
      Messages: IOTAMessageServices;
    begin
      try
        if Supports(BorlandIDEServices, IOTAModuleServices, Services) and (Services.FindModule(pOld) <> nil) then
          Services.FindModule(pOld).CloseModule(True); { forced: the engine refused while it had unsaved text }
        if Supports(BorlandIDEServices, IOTAActionServices, Actions) then Actions.OpenFile(pNew);
        if Supports(BorlandIDEServices, IOTAMessageServices, Messages) then
          Messages.AddTitleMessage(RenamedNote(pNew));
      except
        on E: Exception do DLT(COMMAND_ID, 'cannot follow ' + pNew + ': ' + E.ClassName + ': ' + E.Message); { nothing may be thrown into the message loop }
      end;
    end);
end;

{ The file in the editor. A routine of its own: its interfaces end here, and none holds the edit buffer while the dialog runs (RAD Studio may be closed then). }
function FileInEditor: string;
var
  Editor: IOTAEditorServices;
begin
  Result:= '';
  if Supports(BorlandIDEServices, IOTAEditorServices, Editor) and (Editor.TopView <> nil) and (Editor.TopView.Buffer <> nil) then
    Result:= Editor.TopView.Buffer.FileName;
end;

procedure InvokeRenameUnit(Sender: TObject);
var
  Spec: TRefactorDialogSpec;
  WhyNot: string;
begin
  var UnitFile:= FileInEditor;
  if not SameText(ExtractFileExt(UnitFile), EXT_PAS) then
  begin
    IdeShowMessage('drag-lint: ' + RENAME_UNIT_WHAT + ': open the unit in the editor first.');
    Exit;
  end;
  var Project:= GetActiveProject;
  if not NewIdeRefactorSpec(RENAME_UNIT_WHAT, RENAME_UNIT_VERB, Spec, WhyNot) then
  begin
    IdeShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  if Project = nil then
  begin
    IdeShowMessage('drag-lint: ' + RENAME_UNIT_WHAT + ': no project is open.');
    Exit;
  end;
  var NewName:= '';
  Spec.FixedArgs:= Spec.FixedArgs + ['--kind', 'unit', '--in', UnitFile, '--project', Project.FileName, '--platform', Project.CurrentPlatform];
  Spec.Fields:= RenameUnitFields(UnitFile, OtherGroupProjects(Project.FileName));
  Project:= nil; { for the same reason }
  Spec.Compose:=
    function(const pValues: TArray<string>; out pArgs: TArray<string>): string
    begin
      Result:= RenameUnitArgs(pValues, pArgs);
      if Result = '' then NewName:= pArgs[1];
    end;
  if not RunIdeRefactorDialog(Spec) then Exit;
  var NewFile:= RenamedUnitFile(UnitFile, NewName);
  if IsRenamedOnDisk(UnitFile, NewFile) then FollowFile(UnitFile, NewFile);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'RENUNIT314';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Rename Symbol...';
  Command.Caption:= 'Rename Unit...';
  Command.Visible:= True;
  Command.Click:= InvokeRenameUnit;
  Command.Surfaces:= [csMainMenu];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
