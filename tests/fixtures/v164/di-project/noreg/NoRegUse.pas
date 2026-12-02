unit NoRegUse;

interface

type
  INoRegSvc = interface
  end;

procedure UseIt;

implementation

procedure UseIt;
var
  X: IInterface;
begin
  X := GlobalContainer.Resolve<INoRegSvc>;
end;

end.
