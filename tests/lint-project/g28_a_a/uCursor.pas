unit uCursor;

interface

uses FireDAC.Comp.Client;
procedure Show1;
procedure Show2;
implementation
procedure SetupColumns(Q: TFDQuery); begin end;
procedure Show1;
var Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.Open; // HIT dataset-open-without-close
  SetupColumns(Q);
end;
procedure Show2;
var Q, Last: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.Open; // HIT dataset-open-without-close
  Last := Q;
  Last.First;
end;

end.
