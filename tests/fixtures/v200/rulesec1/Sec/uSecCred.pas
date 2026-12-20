unit uSecCred;

{ SEC-012: a credential value in a log, an exception text or a file. Marker = expected verdict of the line. }

interface

uses
  System.SysUtils, System.Classes, System.IOUtils, System.IniFiles, Winapi.Windows, Data.DB, FireDAC.Comp.Client, CodeSiteLogging,
  Vcl.StdCtrls, Vcl.Forms, Vcl.Dialogs;

type
  ELoginError = class(Exception);

  TLoginConfig = class
  private
    FHost: string;
    FPassword: string;
  public
    property Host: string read FHost write FHost;
    property Password: string read FPassword write FPassword;
  end;

  TFmLogin = class(TForm)
    EdPassword: TEdit;
    EdUser: TEdit;
    Q: TFDQuery;
    FApiKey: string;
    FConnText: string;
    FConfig: TLoginConfig;
    procedure Connect(const AUser, APassword: string);
    procedure Locals;
    procedure Reads(AIni: TIniFile);
    procedure Failures(const AUser, APassword: string);
    procedure Files(const AUser, APassword: string);
    procedure Clean(const AUser, APassword: string; AHasPassword: Boolean);
    procedure DoLogin(Sender: TObject);
  end;

procedure Log(const AMsg: string);
function EncryptText(const AText: string): string;
function MaskText(const AText: string): string;

implementation

const
  PASSWORD_PROMPT = 'Enter the password';

procedure Log(const AMsg: string);
begin
  OutputDebugString(PChar(AMsg));
end;

function EncryptText(const AText: string): string;
begin
  Result := AText + AText;
end;

function MaskText(const AText: string): string;
begin
  Result := Copy(AText, 1, 1) + '***';
end;

procedure TFmLogin.Connect(const AUser, APassword: string);
begin
  Log('login ' + AUser + ' ' + APassword); { cred-param-bad }
  OutputDebugString(PChar('key ' + FApiKey)); { cred-field-bad }
  OutputDebugString(PChar(FConfig.Password)); { cred-property-bad }
  CodeSite.Send('key', FApiKey); { cred-codesite-bad }
  FConnText := 'User=' + AUser + ';Password=' + APassword; { cred-built-bad }
  Log(FConnText);
end;

procedure TFmLogin.Locals;
var
  Pwd: string;
  S: string;
begin
  Pwd := InputBox('Login', PASSWORD_PROMPT, '');
  Log('login ' + Pwd); { cred-local-bad }
  Log('login ' + EdPassword.Text); { cred-control-bad }
  S := Format('user %s key %s', [EdUser.Text, FApiKey]); { cred-format-bad }
  Log(S);
end;

procedure TFmLogin.Reads(AIni: TIniFile);
begin
  Log(AIni.ReadString('db', 'Password', '')); { cred-ini-bad }
  Log(Q.FieldByName('USER_PASSWORD').AsString); { cred-dbfield-bad }
  Log(AIni.ReadString('db', 'Host', '')); { ini-host-near }
  Log(Q.FieldByName('USER_NAME').AsString); { dbfield-near }
end;

procedure TFmLogin.Failures(const AUser, APassword: string);
begin
  if AUser = '' then
    raise Exception.Create('bad password ' + APassword); { cred-exception-bad }
  if AUser = 'x' then
    raise Exception.CreateFmt('bad login %s/%s', [AUser, APassword]); { cred-exceptionfmt-bad }
  raise ELoginError.Create('bad password ' + APassword); { cred-ownexception-bad }
end;

procedure TFmLogin.Files(const AUser, APassword: string);
var
  F: TextFile;
begin
  TFile.AppendAllText('login.log', AUser + APassword); { cred-file-bad }
  Writeln(F, 'login ' + APassword); { cred-writeln-bad }
end;

procedure TFmLogin.Clean(const AUser, APassword: string; AHasPassword: Boolean);
var
  OldPassword: string;
begin
  Log('login ' + AUser); { user-near }
  Log('password given: ' + BoolToStr(AHasPassword)); { bool-near }
  Log('length ' + IntToStr(Length(APassword))); { length-near }
  Log('hash ' + EncryptText(APassword)); { encrypted-near }
  Log('masked ' + MaskText(APassword)); { masked-near }
  Log(PASSWORD_PROMPT); { const-near }
  Log('control ' + EdPassword.Name); { controlname-near }
  Log('host ' + FConfig.Host); { host-near }
  Log('user ' + EdUser.Text); { usertext-near }
  OldPassword := APassword;
  if OldPassword = '' then
    raise Exception.Create('no password for ' + AUser); { exception-near }
  ShowMessage('Welcome ' + AUser);
end;

procedure TFmLogin.DoLogin(Sender: TObject);
begin
  FConfig.Password := EdPassword.Text; { store-near }
  Connect(EdUser.Text, EdPassword.Text); { pass-near }
end;

end.
