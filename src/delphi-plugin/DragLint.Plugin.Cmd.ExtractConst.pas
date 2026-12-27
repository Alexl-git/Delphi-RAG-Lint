unit DragLint.Plugin.Cmd.ExtractConst;

{ 1.52 command, owned by lane XCONST: Extract the literal at the cursor into a named constant and
  replace every occurrence in the unit (ruling B4-2, PLAN D6).

  Registered in the 1.52 command table (DragLint.Plugin.Cmd152) by the initialization section
  below; DragLint.Plugin.Editor is not edited. The command asks to save the unit when it has unsaved
  changes (the engine edits the file on disk; 1.70: no silent Save All), asks the engine for the PLAN of the literal under the caret -- a preview of the
  on-demand rule extract-constant: `lint --in <file> --db <db> --enable extract-constant --fix
  --fix-rule extract-constant --fix-line <n> --col <c>` -- and opens the shared refactor dialog (2.1 F06)
  with the name field pre-filled from the engine's proposal. Preview runs the same command with
  --name <ident> --preview-json and lists every replaced occurrence as a hunk; Apply runs the preview's
  apply_cmd (--name <ident> --apply). Same engine call as the CLI, so the two produce the same bytes.
  Manual only: there is no "all literals" variant. }

interface

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Dialogs,
  ToolsAPI,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.ModuleReload,
  DragLint.Plugin.ExeResolver,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.Editor,
  DragLint.Plugin.RefactorDialogIde,
  DragLint.Plugin.ExtractConstSpec,
  DRagLint.Core.ThreadJoin,
  DragLint.Plugin.MessageLoop,
  DragLint.Plugin.ThemeHook;

const
  COMMAND_ID = 'extract-constant';
  { One literal, one unit: a plan that needs longer than this is hung. }
  PLAN_TIMEOUT_MS = 60000;
  { The engine's answer is shown in a dialog, so only its head. }
  OUTPUT_SHOW_MAX = 1200;

{ The caret's file, 1-based line and 1-based column in the top editor; False when no editor is open. }
function CaretAt(out pFileName: string; out pLine, pCol: Integer): Boolean;
var
  ESS: IOTAEditorServices;
  EV : IOTAEditView      ;
begin
  Result:= False;
  pFileName:= '';
  pLine:= 0;
  pCol:= 0;
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if (EV = nil) or (EV.Buffer = nil) then Exit;
  pFileName:= EV.Buffer.FileName;
  pLine:= EV.CursorPos.Line;
  pCol:= EV.CursorPos.Col;
  Result:= pFileName <> '';
end;

{ The engine command for the plan of the literal at the caret. }
function PlanCommandLine(const pExe, pFileName, pDb: string; pLine, pCol: Integer): string;
begin
  Result:= Format('"%s" lint --in "%s" --db "%s" --enable %s --fix --fix-rule %s --fix-line %d --col %d',
    [pExe, pFileName, pDb, COMMAND_ID, COMMAND_ID, pLine, pCol]);
end;

{ Runs pCmd off the main thread and hands its output to pDone back on the main thread
  (from the message loop: it may open a box; dropped if the package unloads). }
procedure RunThen(const pCmd: string; const pDone: TProc<string>);
begin
  CreateOwnedAnonymousThread(
    procedure
    var
      Output: string;
    begin
      Output:= '';
      try
        RunCaptureStdout(pCmd, Output, PLAN_TIMEOUT_MS);
      except
        on E: Exception do Output:= 'drag-lint: command failed: ' + E.ClassName + ': ' + E.Message;
      end;
      if Trim(Output) = '' then Output:= '(no output -- the engine produced nothing)';
      RunInMessageLoopFromThread(
        procedure
        begin
          pDone(Output);
        end);
    end).Start;
end;

procedure InvokeExtractConst(Sender: TObject);
var
  FileName: string ;
  Line    : Integer;
  Col     : Integer;
  Db      : string ;
  Exe     : string ;
begin
  if not CaretAt(FileName, Line, Col) then
  begin
    IdeShowMessage('drag-lint: put the caret on a number or string literal in an editor first.');
    Exit;
  end;
  Exe:= EngineExeOrEmpty;
  Db := ResolvePrimaryIndexDb;
  if (Exe = '') or (Db = '') then
  begin
    IdeShowMessage('drag-lint: no engine or no project index.');
    Exit;
  end;
  { the engine reads and edits the file on disk: saved after asking, never behind the user's back (1.70) }
  if not SaveUnsavedAfterAsking([FileName], 'Extract Constant reads and rewrites the unit on disk.') then
  begin
    IdeShowMessage('drag-lint: Extract Constant not run -- ' + ExtractFileName(FileName) + ' has unsaved changes.');
    Exit;
  end;
  RunThen(PlanCommandLine(Exe, FileName, Db, Line, Col),
    procedure(pPlan: string)
    begin
      var Name: string:= ExtractConstPlanName(pPlan);
      if Name = '' then
      begin
        IdeShowMessage(Copy(pPlan, 1, OUTPUT_SHOW_MAX));
        Exit;
      end;
      { Preview, Apply, the unsaved-buffer refusal and the reload belong to the shared dialog (F02) }
      ShowIdeRefactorDialog(ExtractConstDialogSpec(Exe, FileName, Db, Line, Col, Name));
    end);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'XCONST';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Extract Method (selection)... (Ctrl+Alt+M)';
  Command.Caption:= 'Extract Constant (literal at cursor)...';
  Command.Visible:= True;
  Command.Click:= InvokeExtractConst;
  Command.Surfaces:= [csMainMenu, csEditorContext];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
