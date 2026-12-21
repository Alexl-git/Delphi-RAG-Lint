unit SrcSecrets;

interface

uses
  System.Classes, System.IniFiles, System.JSON;

function ReadDbPassword(AIni: TIniFile): string;
function ReadApiToken(AIni: TIniFile): string;
function ReadClientSecret(AObj: TJSONObject): string;
function ReadListPassword(AList: TStringList): string;
function ReadCaption(AIni: TIniFile): string;
function ReadPasswordChar(AIni: TIniFile): string;
function ReadByVariable(AIni: TIniFile; const AKey: string): string;
procedure WriteDbPassword(AIni: TIniFile);
procedure WriteListPassword(AList: TStringList);

implementation

function ReadDbPassword(AIni: TIniFile): string;
begin
  Result:= AIni.ReadString('Database', 'Password', ''); // FIRE
end;

function ReadApiToken(AIni: TIniFile): string;
begin
  Result:= AIni.ReadString('Auth', 'ApiToken', ''); // FIRE
end;

function ReadClientSecret(AObj: TJSONObject): string;
begin
  Result:= AObj.GetValue<string>('clientSecret'); // FIRE
end;

function ReadListPassword(AList: TStringList): string;
begin
  Result:= AList.Values['Password']; // FIRE
end;

function ReadCaption(AIni: TIniFile): string;
begin
  Result:= AIni.ReadString('UI', 'Caption', '');
end;

function ReadPasswordChar(AIni: TIniFile): string;
begin
  Result:= AIni.ReadString('UI', 'PasswordChar', '*');
end;

function ReadByVariable(AIni: TIniFile; const AKey: string): string;
begin
  Result:= AIni.ReadString('Database', AKey, '');
end;

procedure WriteDbPassword(AIni: TIniFile);
begin
  AIni.WriteString('Database', 'Password', 'x');
end;

procedure WriteListPassword(AList: TStringList);
begin
  AList.Values['Password']:= 'x';
end;

end.
