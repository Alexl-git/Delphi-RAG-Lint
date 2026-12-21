unit DragLint.Plugin.Cmd.SafeDelete;

{ 2.1 command (row F03): Safe Delete Symbol... in drag-lint > Refactor (flat menu, owner 2026-12-20).

  Replaces the 1.69 Editor.pas item that asked for a name, asked Yes/No and then ran DLSaveAllIfApply -- a silent
  Save All of every open module before the engine edited files on disk. This command opens the shared refactor
  dialog (RefactorDialogIde) instead: the qualified name of the identifier at the caret is pre-filled, Preview shows
  the span that would go (or the engine's refusal with the reference count), Apply runs the preview's own apply_cmd
  and refuses while a target buffer holds unsaved changes. Nothing is ever saved behind the user's back (1.70 rule).

  Registered in the 1.52 command table (DragLint.Plugin.Cmd152) by the initialization section below. }

interface

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Dialogs,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.Editor,
  DragLint.Plugin.SymbolRow,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialogIde,
  DragLint.Plugin.SafeDeleteSpec,  // dl:unit DragLint.Plugin.SafeDeleteSpec accepted -- the verb, caption and what of ONE command travel together
  DRagLint.Core.ThreadJoin;

const
  COMMAND_ID = 'safe-delete';
  { One exact-name query: longer than this is hung. }
  PREFILL_TIMEOUT_MS = 15000;

{ Runs an exact-name `query ... --json` off the main thread and hands the qualified name (the bare identifier when it
  is ambiguous or unknown) to pDone back on the main thread (Synchronize, not Queue: nothing stays queued if the
  package unloads). }
procedure PrefillThen(const pExe, pDb, pIdent: string; const pDone: TProc<string>);
begin
  if (pIdent = '') or not FileExists(pDb) then
  begin
    pDone(pIdent);
    Exit;
  end;
  CreateOwnedAnonymousThread(
    procedure
    var
      Output: string;
    begin
      Output:= '';
      try
        RunCaptureStdout(Format('"%s" query --name "%s" --exact --json --db "%s"', [pExe, pIdent, pDb]), Output,
          PREFILL_TIMEOUT_MS);
      except
        on E: Exception do Output:= '';
      end;
      var Q: string:= ParseUniqueQName(Output);
      TThread.Synchronize(TThread.CurrentThread,
        procedure
        begin
          pDone(if Q <> '' then Q else pIdent);
        end);
    end).Start;
end;

procedure InvokeSafeDelete(Sender: TObject);
var
  Spec  : TRefactorDialogSpec;
  WhyNot: string;
begin
  if not NewIdeRefactorSpec(SAFE_DELETE_WHAT, SAFE_DELETE_VERB, Spec, WhyNot) then
  begin
    ShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  PrefillThen(Spec.ExePath, Spec.FixedArgs[1], IdentifierAtCursor,
    procedure(pQName: string)
    begin
      Spec.Fields:= SafeDeleteFields(pQName);
      ShowIdeRefactorDialog(Spec);
    end);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'F03';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Move Member...';  { owner order: Rename -> Change Signature -> Create Overload -> Move Member -> Safe Delete }
  Command.Caption:= 'Safe Delete Symbol...';  { = SAFE_DELETE_CAPTION, written out: the menu-caption harvest of the guards reads literals }
  Command.Visible:= True;
  Command.Click:= InvokeSafeDelete;
  Command.Surfaces:= [csMainMenu];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
