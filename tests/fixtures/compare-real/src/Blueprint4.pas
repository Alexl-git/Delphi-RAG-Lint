unit Blueprint4;

{ Synthetic fixture for run_compare_real / DLT.Cfx25.CompareReal: one form field read by two
  methods and written by one, so who-reads has a known, small answer. }

interface

uses
  Blueprint4.ViewModel;

type
  TfrmBlueprint4 = class(TObject)
  private
    FNoRecursion: Boolean;
    FViewModel: TBlueprint_ViewModel;
  public
    procedure Refresh;
    procedure Rebuild;
    procedure Guard(pOn: Boolean);
  end;

implementation

procedure TfrmBlueprint4.Refresh;
begin
  if FNoRecursion then
    Exit;
  FViewModel.SendDeltaOperation(1);
end;

procedure TfrmBlueprint4.Rebuild;
begin
  if not FNoRecursion then
    Refresh;
end;

procedure TfrmBlueprint4.Guard(pOn: Boolean);
begin
  FNoRecursion:= pOn;
end;

end.
