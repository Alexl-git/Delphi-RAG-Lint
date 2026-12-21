unit DragLint.Plugin.Cmd.CreateOverload;

{ 2.1 command (row F16): Create Overload... in drag-lint > Refactor (flat menu, owner 2026-12-20).

  Opens the shared refactor dialog (RefactorDialogIde): the qualified name of the routine at the caret is pre-filled,
  the user types the new parameter list (and, optionally, the arguments the new body passes to the original), Preview
  shows the new declaration + implementation and the `overload;` added to the original, or the engine's refusal
  (ambiguous call, override family, unproved --body-args). Apply runs the preview's own apply_cmd -- the compile-gated
  `create-overload --apply --project <active .dproj>` -- and refuses while a target buffer holds unsaved changes.
  Nothing is ever saved behind the user's back (1.70 rule).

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
  DragLint.Plugin.DbResolver,
  DragLint.Plugin.SymbolRow,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialogIde,
  DragLint.Plugin.CreateOverloadSpec,  // dl:unit DragLint.Plugin.CreateOverloadSpec accepted -- the verb, caption and fields of ONE command travel together
  DRagLint.Core.ThreadJoin;

const
  COMMAND_ID = 'create-overload';
  { One exact-name query: longer than this is hung. }
  PREFILL_TIMEOUT_MS = 15000;

{ Runs an exact-name `query ... --json` off the main thread and hands the qualified name (the bare identifier when it
  is ambiguous or unknown) to pDone back on the main thread (Synchronize, not Queue: nothing stays queued if the
  package unloads). }
procedure PrefillThen(const pExe, pDb, pIdent: string; const pDone: TProc<string>);  { same shape as Cmd.SafeDelete.PrefillThen (F03 unit): fold into one shared unit when the Refactor commands are consolidated }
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

procedure InvokeCreateOverload(Sender: TObject);
var
  Spec   : TRefactorDialogSpec;
  WhyNot : string;
  Project: string;
begin
  if not NewIdeRefactorSpec(CREATE_OVERLOAD_WHAT, CREATE_OVERLOAD_VERB, Spec, WhyNot) then
  begin
    ShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  { Apply is compile-gated and the verb never guesses the build: it needs the project the user has open }
  Project:= GetActiveProjectFilePath;
  if Project = '' then
  begin
    ShowMessage('drag-lint: ' + CREATE_OVERLOAD_WHAT + ': no active project -- open the project first.');
    Exit;
  end;
  Spec.FixedArgs:= CreateOverloadFixedArgs(Spec.FixedArgs[1], Project);
  PrefillThen(Spec.ExePath, Spec.FixedArgs[1], IdentifierAtCursor,
    procedure(pQName: string)
    begin
      Spec.Fields:= CreateOverloadFields(pQName);
      ShowIdeRefactorDialog(Spec);
    end);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'F16';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Change Signature...';  { owner order: Rename -> Change Signature -> Create Overload -> Move Member -> Safe Delete }
  Command.Caption:= 'Create Overload...';
  Command.Visible:= True;
  Command.Click:= InvokeCreateOverload;
  Command.Surfaces:= [csMainMenu, csEditorContext];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
