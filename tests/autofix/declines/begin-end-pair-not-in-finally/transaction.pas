unit transaction;

interface

implementation

uses
  FireDAC.Comp.Client;

{ Commit does not belong in a finally block: it would keep the half of the work that ran before the exception. }
procedure Store(AConnection: TFDConnection);
begin
  AConnection.StartTransaction;
  AConnection.ExecSQL('insert into T values (1)');
  AConnection.ExecSQL('insert into T values (2)');
  AConnection.Commit;
end;

end.
