unit Blueprint4;

{ Synthetic fixture for run_compare_real / DLT.Cfx25.CompareReal: one form field read by two
  methods and written by one, so who-reads has a known, small answer.
  AFTER state of the frozen pair: Rebuild no longer reads FNoRecursion, the new Toggle does. }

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
    procedure Toggle;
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
  Refresh;
end;

procedure TfrmBlueprint4.Guard(pOn: Boolean);
begin
  FNoRecursion:= pOn;
end;

procedure TfrmBlueprint4.Toggle;
begin
  Guard(not FNoRecursion);
end;

end.
