unit uCred;

interface

type
  TLogin = class
    UserName: string;
    Password: string;
  end;

const
  { names of columns, one of them called like what it holds }
  COL_USER = 'UserName';
  COL_PASSWORD = 'Password'; // OK hardcoded-credential
  { this one is what the program logs in with }
  ServiceUser = 'Service';
  ServicePassword = 'ServicePassword'; // HIT hardcoded-credential

procedure Connect(ALogin: TLogin);
function ColumnText: string;

implementation

procedure Connect(ALogin: TLogin);
begin
  ALogin.UserName:= ServiceUser;
  ALogin.Password:= ServicePassword;
end;

function ColumnText: string;
begin
  Result:= COL_USER + ';' + COL_PASSWORD;
end;

end.