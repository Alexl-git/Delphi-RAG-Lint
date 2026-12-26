unit Vcl.Panel9;

interface

type
  TPanel9 = class
    function Paint: string;
  end;

implementation

function TPanel9.Paint: string;
begin
  Result:= 'Vcl.Panel9.TPanel9.Paint';
end;

end.
