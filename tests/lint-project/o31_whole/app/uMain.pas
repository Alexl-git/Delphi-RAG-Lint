unit uMain;

interface

uses
  uFormO, uCodes,
  uGoneUnit; // HIT used-unit-not-resolvable

procedure FillForm;
procedure ClearForm;
procedure Forgotten; // HIT unused-public-symbol

implementation

procedure FillForm;
begin
  FormO.edName.Text := 'a'; // HIT foreign-form-control-access :3 controls of the form are used here: edName, edTown, lbNote.
  FormO.edTown.Text := 'b'; // OK foreign-form-control-access
end;

procedure ClearForm;
begin
  FormO.edName.Text := ''; // OK foreign-form-control-access
  FormO.lbNote.Caption := ''; // OK foreign-form-control-access
  if CODE_USED > 1 then FillForm;
end;

procedure Forgotten;
begin
  ClearForm;
end;

end.