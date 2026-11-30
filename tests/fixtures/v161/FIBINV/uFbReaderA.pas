unit uFbReaderA;

{ FIBINV fixture: one SQL read and one SQL write of FIB$FIELDS_INFO, in two routines. }

interface

type
  TReaderA = class
  public
    function LoadSql: string;
    function SaveSql(const pTable: string): string;
  end;

implementation

uses
  System.SysUtils;

function TReaderA.LoadSql: string;
begin
  Result := 'SELECT TABLE_NAME, FIELD_NAME FROM FIB$FIELDS_INFO';
end;

function TReaderA.SaveSql(const pTable: string): string;
begin
  Result := Format('UPDATE OR INSERT INTO FIB$FIELDS_INFO (TABLE_NAME) VALUES (%s)', [pTable]);
end;

end.