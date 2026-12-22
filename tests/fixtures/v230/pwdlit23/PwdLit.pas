unit PwdLit;

interface

procedure Probe;

implementation

uses
  System.SysUtils;

type
  TEd = class
    Text: string;
    PasswordChar: string;
  end;

var
  edPassword: TEd;
  edUser: TEd;
  FPin: string;
  Spin: string;
  Mapping: string;
  Hash: string;
  gSecret: string;

function MD5(const pS: string): string;
begin
  Result:= pS;
end;

procedure Probe;
begin
  if edPassword.Text = 'admin123' then // FIRE
    Exit;
  if FPin <> '1234' then // FIRE
    Exit;
  if 'letmein' = gSecret then // FIRE
    Exit;
  if SameText(edPassword.Text, 'hunter2') then // FIRE
    Exit;
  if SameStr('s3cret', gSecret) then // FIRE
    Exit;
  if edPassword.Text = '' then
    Exit;
  if MD5(edPassword.Text) = 'abc' then
    Exit;
  if edPassword.Text = Hash then
    Exit;
  if edUser.Text = 'admin' then
    Exit;
  if edPassword.PasswordChar = '*' then
    Exit;
  if Spin = 'x' then
    Exit;
  if Mapping = 'x' then
    Exit;
  if SameText(edUser.Text, 'admin') then
    Exit;
  if SameText(edPassword.Text, '') then
    Exit;
end;

end.
