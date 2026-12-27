unit DragLint.Plugin.Cmd.MoveMember;

{ 2.1 command (row F22): Move Member... in drag-lint > Refactor.

  Opens the shared refactor dialog (RefactorDialogIde): the qualified name of the identifier at the caret is
  pre-filled, a Move combo picks 'to unit' (Target unit combo = the units of the project database) or 'to class'
  (Target class combo = ancestors of the member's class and the class types of its fields, plus an optional Via field;
  --to-class / --via), Preview shows the declaration leaving,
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
  DRagLint.Core.ThreadJoin,
  DragLint.Plugin.MessageLoop,
  DragLint.Plugin.ThemeHook;

const
  COMMAND_ID = 'move-member';
  { Two read-only queries (name, unit list): longer than this is hung. }
  QUERY_TIMEOUT_MS = 15000;

{ Runs the exact-name query, the unit-list SQL and the class-list SQL off the main thread and hands the qualified name
  (the bare identifier when ambiguous or unknown), the unit names and the candidate target classes to pDone back on the main thread (from the message loop:
  it may open a box; dropped if the package unloads). }
procedure PrefillThen(const pExe, pDb, pIdent: string; const pDone: TProc<string, TArray<string>, TArray<string>>);
begin
  if not FileExists(pDb) then
  begin
    pDone(pIdent, [], []);
    Exit;
  end;
  CreateOwnedAnonymousThread(
    procedure
    var
      Output: string;
      Units : TArray<string>;
      Classes: TArray<string>;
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
      var ClassesSql: string:= MoveMemberClassesSql(if Q <> '' then Q else pIdent);
      Output:= '';
      if ClassesSql <> '' then
        try
          RunCaptureStdout(Format('"%s" sql --query "%s" --json --db "%s"', [pExe, ClassesSql, pDb]), Output,
            QUERY_TIMEOUT_MS);
        except
          on E: Exception do Output:= '';
        end;
      if not ParseMoveMemberClasses(Output, Classes) then Classes:= [];
      RunInMessageLoopFromThread(
        procedure
        begin
          pDone(if Q <> '' then Q else pIdent, Units, Classes);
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
    IdeShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  PrefillThen(Spec.ExePath, Spec.FixedArgs[1], IdentifierAtCursor,
    procedure(pQName: string; pUnits, pClasses: TArray<string>)
    begin
      Spec.Fields:= MoveMemberFields(pQName, pUnits, pClasses);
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
