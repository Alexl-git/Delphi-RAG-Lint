unit CaseTwinA;

interface

const
  TWIN_YES = 6;

type
  TTwinBox = class
  public
    procedure Go;
  end;

function TwinRun: Integer;

implementation

procedure TTwinBox.Go;
begin
end;

function TwinRun: Integer;
begin
  Result:= 1;
end;

end.
