unit DragLint.Plugin.Cmd.DmSplit;

{ 2.2 command (row D10): Split Data Module... in drag-lint > Refactor.

  Opens the shared refactor dialog (RefactorDialogIde). The module is the root name of the active form editor (else the
  identifier at the caret); its plan (`datamodule split <module> --plan --json`) fills the Part picker. Preview runs
  `datamodule split <module> --part N --preview-json --project <x.dproj>` and shows the new unit, the changed files
  and hunks, or the engine's refusal as the banner; Apply runs the preview's own apply_cmd (compile gate, rollback)
  and refuses while a target buffer holds unsaved changes. Nothing is ever saved behind the user's back. A plan that
  offers no part (single-part, not-a-datamodule, unknown module) is shown as a message and opens no dialog.

  Registered in the 1.52 command table (DragLint.Plugin.Cmd152) by the initialization section below. }

interface

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Dialogs,
  ToolsAPI,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.DbResolver,
  DragLint.Plugin.Editor,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialogIde,
  DragLint.Plugin.DmSplitSpec,  // dl:unit DragLint.Plugin.DmSplitSpec accepted -- the verb, caption and fields of ONE command travel together
  DRagLint.Core.ThreadJoin,
  DragLint.Plugin.MessageLoop,
  DragLint.Plugin.ThemeHook;

const
  COMMAND_ID = 'dm-split';
  { One read-only plan over the project database: longer than this is hung. }
  PLAN_TIMEOUT_MS = 60000;

{ The root component name of the active form editor, or '' (the active file is not a form). }
function ActiveFormName: string;
var
  Services: IOTAModuleServices;
  Module  : IOTAModule;
  Designer: IOTAFormEditor;
  Root    : IOTAComponent;
  Name    : string;
begin
  Result:= '';
  if not Supports(BorlandIDEServices, IOTAModuleServices, Services) then Exit;
  Module:= Services.CurrentModule;
  if Module = nil then Exit;
  for var I: Integer:= 0 to Module.ModuleFileCount - 1 do
    if Supports(Module.ModuleFileEditors[I], IOTAFormEditor, Designer) then
    begin
      Root:= Designer.GetRootComponent;
      if (Root <> nil) and Root.GetPropValueByName('Name', Name) then Exit(Name);
    end;
end;

{ Runs the plan off the main thread and hands the read plan to pDone on the main thread (from the message loop:
  it may open a box; dropped if the package unloads). }
procedure PlanThen(const pExe, pDb, pModule: string; const pDone: TProc<TDmSplitPlanInfo>);
begin
  CreateOwnedAnonymousThread(
    procedure
    var
      Output: string;
    begin
      Output:= '';
      try
        { exit 1 (refused plan) still prints the document }
        RunCaptureStdout(Format('"%s" datamodule split "%s" --plan --json --db "%s"', [pExe, pModule, pDb]), Output,
          PLAN_TIMEOUT_MS);
      except
        on E: Exception do Output:= '';
      end;
      var Info: TDmSplitPlanInfo:= ReadSplitPlan(Output);
      RunInMessageLoopFromThread(
        procedure
        begin
          pDone(Info);
        end);
    end).Start;
end;

procedure InvokeDmSplit(Sender: TObject);
var
  Spec  : TRefactorDialogSpec;
  WhyNot: string;
begin
  if not NewIdeRefactorSpec(DM_SPLIT_WHAT, DM_SPLIT_VERB, Spec, WhyNot) then
  begin
    IdeShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  var Module: string:= ActiveFormName;
  if Module = '' then Module:= IdentifierAtCursor;
  if Module = '' then
  begin
    IdeShowMessage('drag-lint: Split Data Module: open the data module (form view) or put the caret on its name first.');
    Exit;
  end;
  var Db: string:= Spec.FixedArgs[1];
  var Project: string:= GetActiveProjectFilePath;
  PlanThen(Spec.ExePath, Db, Module,
    procedure(pInfo: TDmSplitPlanInfo)
    begin
      if Length(pInfo.Parts) = 0 then
      begin
        IdeShowMessage('drag-lint: Split Data Module: ' + (if pInfo.Refusal <> '' then pInfo.Refusal
          else 'no plan for "' + Module + '" in the project index.'));
        Exit;
      end;
      Spec.FixedArgs:= ['split'];
      Spec.Fields:= DmSplitFields(Module, DM_SPLIT_DEFAULT_THRESHOLD, pInfo.Parts);
      Spec.Compose:= DmSplitCompose(Project, Db);
      Spec.OnRefresh:= DmSplitRefresh(
        procedure(const pModule: string; const pDone: TProc<TDmSplitPlanInfo>)
        begin
          PlanThen(Spec.ExePath, Db, pModule,
            procedure(pNew: TDmSplitPlanInfo)
            begin
              pDone(pNew);
            end);
        end);
      if pInfo.Refusal <> '' then Spec.Notice:= pInfo.Refusal;
      ShowIdeRefactorDialog(Spec);
    end);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'D10';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Extract Superclass...';
  Command.Caption:= 'Split Data Module...';  { = DM_SPLIT_CAPTION, written out: the menu-caption harvest of the guards reads literals }
  Command.Visible:= True;
  Command.Click:= InvokeDmSplit;
  Command.Surfaces:= [csMainMenu];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
