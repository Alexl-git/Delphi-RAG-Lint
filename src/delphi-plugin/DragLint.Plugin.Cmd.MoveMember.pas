unit DragLint.Plugin.Cmd.MoveMember;

{ 2.1 command (row F22): Move Member... in drag-lint > Refactor.

  Opens the shared refactor dialog (RefactorDialogIde): the qualified name of the identifier at the caret is
  pre-filled, the Target unit combo lists the units of the project database, Preview shows the declaration leaving,
  the body arriving and every uses change (or the engine's refusal), Apply runs the preview's own apply_cmd (compile
  gate, backups) and refuses while a target buffer holds unsaved changes. Nothing is ever saved behind the user's back.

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
  DragLint.Plugin.MoveMemberSpec,  // dl:unit DragLint.Plugin.MoveMemberSpec accepted -- the verb, caption and fields of ONE command travel together
  DRagLint.Core.ThreadJoin;

const
  COMMAND_ID = 'move-member';
  { Two read-only queries (name, unit list): longer than this is hung. }
  QUERY_TIMEOUT_MS = 15000;

{ Runs the exact-name query and the unit-list SQL off the main thread and hands the qualified name (the bare
  identifier when ambiguous or unknown) and the unit names to pDone back on the main thread (Synchronize, not Queue:
  nothing stays queued if the package unloads). }
procedure PrefillThen(const pExe, pDb, pIdent: string; const pDone: TProc<string, TArray<string>>);
begin
  if not FileExists(pDb) then
  begin
    pDone(pIdent, []);
    Exit;
  end;
  CreateOwnedAnonymousThread(
    procedure
    var
      Output: string;
      Units : TArray<string>;
    begin
      Output:= '';
      try
        if pIdent <> '' then
          RunCaptureStdout(Format('"%s" query --name "%s" --exact --json --db "%s"', [pExe, pIdent, pDb]), Output,
            QUERY_TIMEOUT_MS);
      except
        on E: Exception do Output:= '';
      end;
      var Q: string:= ParseUniqueQName(Output);
      Output:= '';
      try
        RunCaptureStdout(Format('"%s" sql --query "%s" --json --db "%s"', [pExe, MoveMemberUnitsSql, pDb]), Output,
          QUERY_TIMEOUT_MS);
      except
        on E: Exception do Output:= '';
      end;
      if not ParseMoveMemberUnits(Output, Units) then Units:= [];
      TThread.Synchronize(TThread.CurrentThread,
        procedure
        begin
          pDone(if Q <> '' then Q else pIdent, Units);
        end);
    end).Start;
end;

procedure InvokeMoveMember(Sender: TObject);
var
  Spec  : TRefactorDialogSpec;
  WhyNot: string;
begin
  if not NewIdeRefactorSpec(MOVE_MEMBER_WHAT, MOVE_MEMBER_VERB, Spec, WhyNot) then
  begin
    ShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  PrefillThen(Spec.ExePath, Spec.FixedArgs[1], IdentifierAtCursor,
    procedure(pQName: string; pUnits: TArray<string>)
    begin
      Spec.Fields:= MoveMemberFields(pQName, pUnits);
      ShowIdeRefactorDialog(Spec);
    end);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'F22';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Create Overload...';  { owner order: Rename -> Change Signature -> Create Overload -> Move Member -> Safe Delete }
  Command.Caption:= 'Move Member...';  { = MOVE_MEMBER_CAPTION, written out: the menu-caption harvest of the guards reads literals }
  Command.Visible:= True;
  Command.Click:= InvokeMoveMember;
  Command.Surfaces:= [csMainMenu];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
