unit EmptyDbPassword;

// Fixture of rule empty-db-password: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure Connect(pConn: TFDConnection; const pPwd: string);
begin
  pConn.Params.Values['Password'] := '';  {FIRE}
  pConn.Params.Values['PWD'] := '';  {FIRE}
  pConn.Params.Password := '';  {FIRE}
  pConn.Params.Values['Password'] := pPwd;
  pConn.Params.Values['User_Name'] := '';
  pConn.Params.Password := pPwd;
  pConn.Params.Values['Password'] := 'x';
  pConn.Open;
end;

end.
