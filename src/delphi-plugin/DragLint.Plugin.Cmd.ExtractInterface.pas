unit DragLint.Plugin.Cmd.ExtractInterface;

{ 2.1 command (row F08): Refactor > Extract Interface...

  Flow: the current unit is saved after asking (the engine reads the file on disk, 1.70: no silent Save All);
  `outline --in <file> --db <db> --json` lists its classes; a picker (check list, the caret's class
  pre-checked, several allowed) chooses the classes; `extract-interface --class A,B --plan --format json`
  returns the member list; the shared refactor dialog (F02) then shows the fields, Preview and Apply.
  A refused or unreadable plan is shown as text instead of the dialog. Registered in the Cmd152 table by
  the initialization section; DragLint.Plugin.Editor is not edited. The pure part (command lines, plan
  parser, field list) is DragLint.Plugin.ExtractInterfaceModel, covered by DLTester area v210f08. }

interface

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.CheckLst,
  Vcl.Dialogs,
  ToolsAPI,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.ModuleReload,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.Editor,
  DragLint.Plugin.DbResolver,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialogIde,
  DragLint.Plugin.ExtractInterfaceModel,
  DRagLint.Core.ThreadJoin;

const
  COMMAND_ID = 'extract-interface';
  { One unit outline or one plan: a run that needs longer than this is hung. }
  RUN_TIMEOUT_MS = 60000;
  { The engine's text is shown in a message box, so only its head. }
  OUTPUT_SHOW_MAX = 1200;
  PICKER_WIDTH = 360;
  PICKER_HEIGHT = 300;
  PICKER_MARGIN = 12;
  PICKER_BUTTON_W = 80;
  PICKER_BUTTON_H = 26;
  { the design resolution the PICKER_* sizes are written for }
  DESIGN_PPI = 96;

{ The caret's file and 1-based line in the top editor; False when no editor is open. }
function CaretLine(out pFileName: string; out pLine: Integer): Boolean;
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

{ Runs pCmd off the main thread and hands its output to pDone back on the main thread
  (Synchronize, not Queue: nothing stays queued if the package unloads). }
procedure RunAsync(const pCmd: string; const pDone: TProc<string>);
begin
  CreateOwnedAnonymousThread(
    procedure
    var
      Output: string;
    begin
      Output:= '';
      try
        RunCaptureStdout(pCmd, Output, RUN_TIMEOUT_MS);
      except
        on E: Exception do Output:= 'drag-lint: command failed: ' + E.ClassName + ': ' + E.Message;
      end;
      TThread.Synchronize(TThread.CurrentThread,
        procedure
        begin
          pDone(Output);
        end);
    end).Start;
end;

{ A design-time size scaled to the monitor the form is on. }
function Sc(pForm: TForm; pValue: Integer): Integer;
begin
  Result:= MulDiv(pValue, pForm.CurrentPPI, DESIGN_PPI);
end;

{ The class picker: a modal check list. Returns the checked class names; empty when cancelled or none checked. }
function PickClasses(const pRows: TArray<TEiClassRow>): TArray<string>;
var
  Form: TForm;
  List: TCheckListBox;
begin
  Result:= nil;
  Form:= TForm.CreateNew(nil);
  try
    Form.Caption:= 'drag-lint: Extract Interface -- classes';
    Form.BorderStyle:= bsDialog;
    Form.Position:= poScreenCenter;
    Form.ClientWidth:= Sc(Form, PICKER_WIDTH);
    Form.ClientHeight:= Sc(Form, PICKER_HEIGHT);
    var Hint: TLabel:= TLabel.Create(Form);  // dl:ok object-leak@fab0 -- owned: created with Owner = Form (the form frees it)
    Hint.Parent:= Form;
    Hint.SetBounds(Sc(Form, PICKER_MARGIN), Sc(Form, PICKER_MARGIN), Sc(Form, PICKER_WIDTH - 2 * PICKER_MARGIN),
      Sc(Form, PICKER_BUTTON_H));
    Hint.Caption:= 'Classes of this unit (several: one interface for the common members):';
    List:= TCheckListBox.Create(Form);  // dl:ok object-leak@c449 -- owned: created with Owner = Form (the form frees it)
    List.Parent:= Form;
    List.SetBounds(Sc(Form, PICKER_MARGIN), Sc(Form, PICKER_MARGIN + PICKER_BUTTON_H), Sc(Form, PICKER_WIDTH - 2 * PICKER_MARGIN),
      Sc(Form, PICKER_HEIGHT - 2 * PICKER_MARGIN - 2 * PICKER_BUTTON_H - PICKER_MARGIN));
    for var R: TEiClassRow in pRows do List.Checked[List.Items.Add(R.Name)]:= R.Checked;
    var Ok: TButton:= TButton.Create(Form);  // dl:ok object-leak@0703 -- owned: created with Owner = Form (the form frees it)
    Ok.Parent:= Form;
    Ok.Caption:= 'OK';
    Ok.Default:= True;
    Ok.ModalResult:= mrOk;
    Ok.SetBounds(Sc(Form, PICKER_WIDTH - 2 * PICKER_BUTTON_W - 2 * PICKER_MARGIN),
      Sc(Form, PICKER_HEIGHT - PICKER_MARGIN - PICKER_BUTTON_H), Sc(Form, PICKER_BUTTON_W), Sc(Form, PICKER_BUTTON_H));
    var Cancel: TButton:= TButton.Create(Form);  // dl:ok object-leak@c0b6 -- owned: created with Owner = Form (the form frees it)
    Cancel.Parent:= Form;
    Cancel.Caption:= 'Cancel';
    Cancel.Cancel:= True;
    Cancel.ModalResult:= mrCancel;
    Cancel.SetBounds(Sc(Form, PICKER_WIDTH - PICKER_BUTTON_W - PICKER_MARGIN),
      Sc(Form, PICKER_HEIGHT - PICKER_MARGIN - PICKER_BUTTON_H), Sc(Form, PICKER_BUTTON_W), Sc(Form, PICKER_BUTTON_H));
    if Form.ShowModal <> mrOk then Exit;
    for var I: Integer:= 0 to List.Items.Count - 1 do
      if List.Checked[I] then Result:= Result + [List.Items[I]];
  finally
    Form.Free;
  end;
end;

{ Plan done: show the dialog, or the plan's own text when it refused or could not be read. }
procedure ShowPlanDialog(const pSpec: TRefactorDialogSpec; const pClasses: TArray<string>; const pOutput: string);
begin
  var Plan: TEiPlan:= ParseEiPlan(pOutput);
  if not Plan.Valid then
  begin
    ShowMessage('drag-lint: Extract Interface: ' + Copy(Plan.ParseError, 1, OUTPUT_SHOW_MAX));
    Exit;
  end;
  if Plan.Refused then
  begin
    ShowMessage('drag-lint: Extract Interface refused (' + Plan.RefusalKind + '): ' + Plan.RefusalReason);
    Exit;
  end;
  ShowIdeRefactorDialog(BuildExtractInterfaceSpec(pSpec, pClasses, GetActiveProjectFilePath, Plan));
end;

procedure InvokeExtractInterface(Sender: TObject);
var
  FileName: string;
  Line    : Integer;
  Spec    : TRefactorDialogSpec;
  WhyNot  : string;
begin
  if not CaretLine(FileName, Line) then
  begin
    ShowMessage('drag-lint: open the unit with the class to extract an interface from first.');
    Exit;
  end;
  if not NewIdeRefactorSpec('Extract Interface', COMMAND_ID, Spec, WhyNot) then
  begin
    ShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  { the engine reads the file on disk: saved after asking, never behind the user's back (1.70) }
  if not SaveUnsavedAfterAsking([FileName], 'Extract Interface reads the unit on disk.') then
  begin
    ShowMessage('drag-lint: Extract Interface not run -- ' + ExtractFileName(FileName) + ' has unsaved changes.');
    Exit;
  end;
  RunAsync(Format('"%s" outline --in "%s" --db "%s" --json', [Spec.ExePath, FileName, ResolvePrimaryIndexDb]),
    procedure(pOutline: string)
    begin
      var Rows: TArray<TEiClassRow>:= ParseOutlineClasses(pOutline, Line);
      if Length(Rows) = 0 then
      begin
        ShowMessage('drag-lint: no class found in ' + ExtractFileName(FileName) + '.');
        Exit;
      end;
      var Classes: TArray<string>:= PickClasses(Rows);
      if Length(Classes) = 0 then Exit;
      RunAsync(EiPlanCmdLine(Spec, Classes),
        procedure(pPlan: string)
        begin
          ShowPlanDialog(Spec, Classes, pPlan);
        end);
    end);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'F08';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Extract Constant (literal at cursor)...';
  Command.Caption:= 'Extract Interface...';
  Command.Visible:= True;
  Command.Click:= InvokeExtractInterface;
  Command.Surfaces:= [csMainMenu, csEditorContext];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
