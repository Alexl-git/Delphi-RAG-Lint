unit uUser;

interface

uses
  uDup, uForma, uFormb;

type
  TAnyClass = class of TObject;

procedure Take(pC: TAnyClass);
procedure Run;

implementation

procedure Take(pC: TAnyClass);
begin
end;

procedure Run;
var
  D: TDup;
begin
  Plain;
  Take(TPick);
  D := TDup.Create;
  D.Go;
  D.Free;
end;

end.
