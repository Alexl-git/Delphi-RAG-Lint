unit uORDERS_SERVER;

interface

uses
  uORDERS;

function SaveSql: string;

implementation

function SaveSql: string;
begin
  Result := 'UPDATE OR INSERT INTO ORDERS (ID, TITLE, QTY) VALUES (:ID, :TITLE, :QTY)';
end;

end.
