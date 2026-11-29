unit LibCcLib;

{ Library side of run_v159_RESOLVE_purity_chain.ps1: a NON-virtual member that
  writes its own object, so a call bound to it as a bare (Self) call carries s. }

interface

type
  TLibCcList = class
  private
    FCount: Integer;
  public
    procedure Bump;
  end;

implementation

procedure TLibCcList.Bump;
begin
  FCount := FCount + 1;
end;

end.