unit DragLint.Plugin.Cmd.ExtractSuperclass;

{ 2.1 command (row F19): Extract Superclass... in drag-lint > Refactor (and the editor context menu).

  Opens the shared refactor dialog (RefactorDialogIde): the class at the caret is pre-filled, the base class name is
  suggested (TFoo gives TFooBase), the Members check list holds the fields, methods and properties of that class from the
  project database. Preview shows the new base, the moved members and the changed class head (or the engine's refusal);
  Apply runs the preview's own apply_cmd (compile gate, backups) and refuses while the target buffer holds unsaved
  changes. Nothing is ever saved behind the user's back.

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
  DragLint.Plugin.ExtractSuperclassSpec,  // dl:unit DragLint.Plugin.ExtractSuperclassSpec accepted -- the verb, caption and fields of ONE command travel together
  DRagLint.Core.ThreadJoin,
  DragLint.Plugin.MessageLoop,
  DragLint.Plugin.ThemeHook;

const
  COMMAND_ID = 'extract-superclass';
  { Two read-only queries (name, member list): longer than this is hung. }
  QUERY_TIMEOUT_MS = 15000;

{ Runs the exact-name query and the member-list SQL off the main thread and hands the class reference (the bare
  identifier when ambiguous or unknown) and its members to pDone back on the main thread (from the message loop:
  it may open a box; dropped if the package unloads). }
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
      Output : string;
      Members: TArray<string>;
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
      var Cls: string:= if Q <> '' then Q else pIdent;
      var Sql: string:= ClassMembersSql(Cls);
      Output:= '';
      try
        if Sql <> '' then
          RunCaptureStdout(Format('"%s" sql --query "%s" --json --db "%s"', [pExe, Sql, pDb]), Output, QUERY_TIMEOUT_MS);
      except
        on E: Exception do Output:= '';
      end;
      if not ParseClassMembers(Output, Members) then Members:= [];
      RunInMessageLoopFromThread(
        procedure
        begin
          pDone(Cls, Members);
        end);
    end).Start;
end;

procedure InvokeExtractSuperclass(Sender: TObject);
var
  Spec  : TRefactorDialogSpec;
  WhyNot: string;
begin
  if not NewIdeRefactorSpec(EXTRACT_SUPERCLASS_WHAT, EXTRACT_SUPERCLASS_VERB, Spec, WhyNot) then
  begin
    IdeShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  PrefillThen(Spec.ExePath, Spec.FixedArgs[1], IdentifierAtCursor,
    procedure(pClass: string; pMembers: TArray<string>)
    begin
      Spec.Fields:= ExtractSuperclassFields(pClass, DefaultBaseName(pClass), pMembers);
      ShowIdeRefactorDialog(Spec);
    end);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'F19';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Extract Interface...';
  Command.Caption:= 'Extract Superclass...';  { = EXTRACT_SUPERCLASS_CAPTION, written out: the menu-caption harvest of the guards reads literals }
  Command.Visible:= True;
  Command.Click:= InvokeExtractSuperclass;
  Command.Surfaces:= [csMainMenu, csEditorContext];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
