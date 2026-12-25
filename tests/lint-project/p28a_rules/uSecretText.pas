unit uSecretText;

interface

const
  LN_authToken = 'authToken';
  PASSWORD_LABEL = 'Kennwort';
  APP_PASSWORD = 's3cr3t-x'; // HIT
type
  TLogin = class
    Password, Caption: string;
    PasswordChar: Char;
    procedure Reset;
  end;

implementation

procedure TLogin.Reset;
var
  PasswordText, LPassword: string;
begin
  LPassword := '&Password';
  LPassword := 'Enter your password';
  LPassword := 'Password:';
  PasswordText := 'geheim';
  Password := 'hunter2'; // HIT
  LPassword := 'hunter3'; // HIT
  Writeln(PasswordText, LPassword);
end;

end.
