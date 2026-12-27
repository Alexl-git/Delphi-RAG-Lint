unit uCred;
interface
uses System.SysUtils, System.Classes;
const
  DB_PASSWORD = 'Summer2024?'; // HIT hardcoded-credential
  ADMIN_PASSWORD = '&Xk29!pq'; // HIT hardcoded-credential
  ROOT_PASSWORD = 'correct horse battery staple'; // HIT hardcoded-credential
  CLIENT_SECRET = '3f2504e0-4f89-11d3-9a0c-0305e82c3301'; // HIT hardcoded-credential
  PASSWORD_TEXT = 'hunter2x'; // HIT hardcoded-credential
  ApiKeyParam = 'AKIA99QQ7712'; // HIT hardcoded-credential
  ServicePassword = 'Password';
  UserPassword = 'password';
  SPasswordPrompt = 'Password:'; // OK hardcoded-credential
  SPasswordCaption = '&Password'; // OK hardcoded-credential
  SPassword = 'Enter your password here'; // OK hardcoded-credential
type
  TLoginInfo = class
    Password, ApiKey, ClientSecret, PasswordText: string;
  end;
procedure Fill(L: TLoginInfo);
implementation
procedure Fill(L: TLoginInfo);
begin
  L.Password := 'Summer2024?'; // HIT hardcoded-credential
  L.Password := '&Xk29!pq'; // HIT hardcoded-credential
  L.Password := 'correct horse battery staple'; // HIT hardcoded-credential
  L.ClientSecret := '3f2504e0-4f89-11d3-9a0c-0305e82c3301'; // HIT hardcoded-credential
  L.PasswordText := 'hunter2x';
  L.Password := 'Pa55word:'; // HIT hardcoded-credential
  L.Password := 'Summer2024'; // HIT hardcoded-credential
  L.Password := 'Password:'; // OK hardcoded-credential
  L.Password := '***'; // OK hardcoded-credential
end;
end.