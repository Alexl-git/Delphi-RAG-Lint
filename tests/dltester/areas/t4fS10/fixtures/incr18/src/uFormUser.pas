unit uFormUser;

interface

uses
  uForm;

function FormCount: Integer;

implementation

function FormCount: Integer;
begin
  Result := Form1.Count;
end;

end.