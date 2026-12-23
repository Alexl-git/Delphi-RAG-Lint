unit uReader;

interface

procedure ReadHost;

implementation

uses
  uHost;

procedure ReadHost;
begin
  GHostCounter:= CHostAlpha + CHostBeta;
  GHostLast:= GHostCounter;
end;

end.
