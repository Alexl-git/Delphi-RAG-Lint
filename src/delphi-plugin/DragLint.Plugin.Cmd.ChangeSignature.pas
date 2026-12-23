unit DragLint.Plugin.Cmd.ChangeSignature;

{ 2.1 command, row F12: drag-lint > Refactor > Change Signature... (and the editor context menu).

  Opens the shared refactor dialog (DragLint.Plugin.RefactorDialog) on the routine under the caret with its
  parameters in a grid: Add / Remove / Up / Down rows, Preview (the verb's --preview-json, refactor-preview/1),
  Apply (the preview's own apply_cmd). One operation per Apply -- the verb's rule; the dialog turns the other
  row buttons off after the first change (DragLint.Plugin.ChangeSignatureModel).

  Registered in the 1.52 command table (DragLint.Plugin.Cmd152) by the initialization section below;
  DragLint.Plugin.Editor is not edited. The command never saves: an unsaved target editor refuses Apply
  (RefactorDialogIde). The platform library index is passed so the verb can narrow the uses closure of an
  added type (2.1 R06). }

interface

implementation

uses
  System.SysUtils,
  Vcl.Dialogs,
  ToolsAPI,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.DbResolver,
  DragLint.Plugin.Editor,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.RefactorDialogIde,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.ChangeSignatureModel,  // dl:ok uses-global-census@425a -- REVIEWED 2026-12-21 INT21: uses the unit only for its constants; nothing to move
  DragLint.Plugin.ThemeHook;

const
  COMMAND_ID = 'change-signature';
  { `query --exact` on one name is a database read; longer than this is hung. }
  QUERY_STALL_MS = 15000;

{ The caret's file and 1-based line in the top editor; False when no editor is open. }
function CaretAt(out pFileName: string; out pLine: Integer): Boolean;
var
  ESS: IOTAEditorServices;
  EV : IOTAEditView      ;
begin
  Result:= False;
  pFileName:= '';
  pLine:= 0;
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if (EV = nil) or (EV.Buffer = nil) then Exit;
  pFileName:= EV.Buffer.FileName;
  pLine:= EV.CursorPos.Line;
  Result:= pFileName <> '';
end;

procedure InvokeChangeSignature(Sender: TObject);
var
  Spec    : TRefactorDialogSpec;
  WhyNot  : string;
  FileName: string;
  Line    : Integer;
begin
  var Ident: string:= IdentifierAtCursor;
  if (Ident = '') or not CaretAt(FileName, Line) then
  begin
    IdeShowMessage('drag-lint: put the caret on a procedure, function or method name in an editor first.');
    Exit;
  end;
  if not NewIdeRefactorSpec('Change Signature', CS_VERB, Spec, WhyNot) then
  begin
    IdeShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  var Project: string:= GetActiveProjectFilePath;
  if Project <> '' then Spec.FixedArgs:= Spec.FixedArgs + ['--project', Project];
  var Library_: string:= DLExistingLibraryDb;
  if Library_ <> '' then Spec.FixedArgs:= Spec.FixedArgs + ['--library-db', Library_];
  var Query: string:= Format('"%s" query --name "%s" --exact --json --db "%s"', [Spec.ExePath, Ident, Spec.FixedArgs[1]]);
  DefaultRefactorRunner()(Query, QUERY_STALL_MS,
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      var Routine: TCsRoutine;
      var Why: string:= PickRoutine(pOutput, FileName, Line, Routine);
      if Why <> '' then
      begin
        IdeShowMessage('drag-lint: Change Signature -- ' + Why + '.');
        Exit;
      end;
      FillChangeSignatureSpec(Spec, Routine);
      ShowIdeRefactorDialog(Spec);
    end);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'F12';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Rename Symbol...';  { owner order: Rename -> Change Signature -> Create Overload -> Move Member -> Safe Delete }
  Command.Caption:= 'Change Signature...';
  Command.Visible:= True;
  Command.Click:= InvokeChangeSignature;
  Command.Surfaces:= [csMainMenu, csEditorContext];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
