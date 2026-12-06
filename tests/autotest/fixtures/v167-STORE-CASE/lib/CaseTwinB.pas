unit CaseTwinB;

interface

const
  twin_yes = 6;

type
  ttwinbox = class
  public
    procedure Go;
  end;

function twinrun: Integer;

implementation

procedure ttwinbox.Go;
begin
end;

function twinrun: Integer;
begin
  Result:= 2;
end;

end.
