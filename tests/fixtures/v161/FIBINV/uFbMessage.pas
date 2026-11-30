unit uFbMessage;

{ FIBINV fixture: a message text naming a FIB$ table. }

interface

procedure FailNoRow(pCode: Integer);

implementation

uses
  System.SysUtils;

procedure FailNoRow(pCode: Integer);
begin
  raise Exception.CreateFmt('FIB$ERROR_MESSAGES has no row for code %d', [pCode]);
end;

end.