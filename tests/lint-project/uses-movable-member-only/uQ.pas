unit uQ;

interface

uses
  uH;

function DoQ(const S: string): string;

implementation

function DoQ(const S: string): string;
begin
  Result:= S.Twice;
end;

end.