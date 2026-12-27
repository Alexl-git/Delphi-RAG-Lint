unit DragLint.Plugin.Cmd.NarrowParam;

{ 2.1 command, row F10: drag-lint > Refactor > Narrow Parameter Type...  Retypes a class-typed parameter to the deepest
  ancestor that still declares every member the routine uses (engine verb narrow-param, compile-gated).

  The command asks the engine for the routine under the caret (query --exact) and for what that routine can narrow
  (narrow-param --plan --format json, only to fill the parameter combo), then shows the shared refactor dialog (F02):
  Preview = the verb's --preview-json, Apply runs the preview's apply_cmd. "All routines of the project" is the other
  scope. The pure part (fields, command lines) is DragLint.Plugin.NarrowParamModel, tested in DLTester area v210f10.
  Registered in the 1.52 command table by the initialization section; Editor.pas is not edited. }

interface

implementation

uses
  System.SysUtils,
  System.Classes,
  System.UITypes,
  Vcl.Dialogs,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.DbResolver,
  DragLint.Plugin.Editor,
  DragLint.Plugin.NarrowParamModel,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.RefactorDialogIde,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.SymbolRow,
  DragLint.Plugin.ThemeHook,
  DRagLint.Core.ThreadJoin,
  DragLint.Plugin.MessageLoop;

const
  COMMAND_ID = 'narrow-param';
  COMMAND_WHAT = 'Narrow Parameter Type';
  { One query or one routine's plan; a longer run is hung. }
  QUERY_TIMEOUT_MS = 30000;

{ Runs pCmd off the main thread and hands its output to pDone on the main thread (from the message loop: it may open a box;
  dropped if the package unloads). }
procedure RunThen(const pCmd: string; const pDone: TProc<string>);
begin
  CreateOwnedAnonymousThread(
    procedure
    var
      Output: string;
    begin
      Output:= '';
      try
        RunCaptureStdout(pCmd, Output, QUERY_TIMEOUT_MS);
      except
        on E: Exception do Output:= '';
      end;
      RunInMessageLoopFromThread(
        procedure
        begin
          pDone(Output);
        end);
    end).Start;
end;

procedure ShowNarrowDialog(const pBase: TRefactorDialogSpec; const pRoutine: string; const pParams: TArray<string>;
  pAll: Boolean; const pProject: string);
var
  Spec: TRefactorDialogSpec;
  Why : string;
begin
  if not BuildNarrowParamSpec(pBase, pRoutine, pParams, pAll, pProject, Spec, Why) then
  begin
    IdeShowMessage('drag-lint: ' + Why);
    Exit;
  end;
  ShowIdeRefactorDialog(Spec);
end;

procedure InvokeNarrowParam(Sender: TObject);
var
  Base   : TRefactorDialogSpec;
  Why    : string;
  Probe  : TRefactorDialogSpec;
begin
  if not NewIdeRefactorSpec(COMMAND_WHAT, COMMAND_ID, Base, Why) then
  begin
    IdeShowMessage('drag-lint: ' + Why);
    Exit;
  end;
  var Project: string:= GetActiveProjectFilePath;
  { no project: say so before asking anything }
  if not BuildNarrowParamSpec(Base, '', nil, True, Project, Probe, Why) then
  begin
    IdeShowMessage('drag-lint: ' + Why);
    Exit;
  end;
  var Ident: string:= IdentifierAtCursor;
  var Scope: Integer:= mrNo;
  if Ident <> '' then
    Scope:= IdeMessageDlg('Narrow the parameters of "' + Ident + '" only?'#13#10'Yes = this routine, No = every routine of the project.',
      mtConfirmation, [mbYes, mbNo, mbCancel], 0);
  if Scope = mrCancel then Exit;
  if Scope = mrNo then
  begin
    ShowNarrowDialog(Base, '', nil, True, Project);
    Exit;
  end;
  var Exe: string:= Base.ExePath;
  var Db : string:= Base.FixedArgs[High(Base.FixedArgs)];
  RunThen(Format('"%s" query --name "%s" --exact --json --db "%s"', [Exe, Ident, Db]),
    procedure(pQuery: string)
    begin
      var QName: string:= ParseUniqueQName(pQuery);
      if QName = '' then QName:= Ident;
      RunThen(NarrowPlanCmdLine(Exe, Db, Project, QName),
        procedure(pPlan: string)
        begin
          ShowNarrowDialog(Base, QName, ParseNarrowCandidates(pPlan), False, Project);
        end);
    end);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'F10';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Lazy Initialization...';  { owner order (v210f07 OWNER_ORDER): one anchor per item, a chain }
  Command.Caption:= 'Narrow Parameter Type...';  { a literal: the menu-caption harvest of the docs-sync / registry guards reads it }
  Command.Visible:= True;
  Command.Click:= InvokeNarrowParam;
  Command.Surfaces:= [csMainMenu, csEditorContext];
  Command.Needs:= cnSymbol;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
