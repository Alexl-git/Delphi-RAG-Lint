unit Blueprint4.ViewModel;

{ Synthetic fixture: the view model's delta sender, the crosses-boundary target. }

interface

type
  TBlueprint_ViewModel = class(TObject)
  private
    FSent: Integer;
  public
    procedure SendDeltaOperation(pKind: Integer);
  end;

implementation

procedure TBlueprint_ViewModel.SendDeltaOperation(pKind: Integer);
begin
  FSent:= FSent + pKind;
end;

end.
