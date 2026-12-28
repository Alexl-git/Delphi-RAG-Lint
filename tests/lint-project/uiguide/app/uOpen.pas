unit uOpen;

interface

procedure OpenAll;

implementation

uses
  uEscNone, uEscSet, uEscKey, uEscCode, uEscHidden, uNotModal, uEnterNone, uEnterButtons;

procedure OpenAll;
begin
  EscNone.ShowModal;
  EscSet.ShowModal;
  EscKey.ShowModal;
  EscCode.ShowModal;
  EscHidden.ShowModal;
  EnterNone.ShowModal;
  EnterButtons.ShowModal;
  NotModal.Show;
end;

end.
