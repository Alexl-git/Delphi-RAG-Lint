unit uRegistry;

interface

uses
  Winapi.Windows, System.Classes, System.Win.Registry, System.SysUtils;

function Folder: string;

implementation

const
  KEY_NAME = '\Software\Sample';

function Folder: string;
var
  R: TRegistry;
begin
  Result := '';
  R := TRegistry.Create;
  try
    R.RootKey := HKEY_LOCAL_MACHINE;
    if R.OpenKey(KEY_NAME, False) then // HIT
      Result := R.ReadString('Folder');
  finally
    R.Free;
  end;
end;

function FolderWith: string;
begin
  Result := '';
  with TRegistry.Create do
  try
    RootKey := HKEY_CLASSES_ROOT;
    if OpenKey(KEY_NAME, False) then // HIT
      Result := ReadString('Folder');
  finally
    Free;
  end;
end;

{ the second key is one of the user }
function TwoRoots: string;
begin
  var R := TRegistry.Create();
  try
    R.RootKey := HKEY_LOCAL_MACHINE;
    if R.OpenKey(KEY_NAME, False) then // HIT
      Result := R.ReadString('Folder');
    R.CloseKey;
    R.RootKey := HKEY_CURRENT_USER;
    if R.OpenKey(KEY_NAME, False) then
      Result := R.ReadString('Folder');
  finally
    FreeAndNil(R);
  end;
end;

function UserKey: string;
var
  R: TRegistry;
begin
  R := TRegistry.Create;
  try
    if R.OpenKey(KEY_NAME, False) then
      Result := R.ReadString('Folder');
  finally
    R.Free;
  end;
end;

function ReadOnlyKey: string;
var
  R: TRegistry;
begin
  R := TRegistry.Create(KEY_READ);
  try
    R.RootKey := HKEY_LOCAL_MACHINE;
    if R.OpenKey(KEY_NAME, False) then
      Result := R.ReadString('Folder');
  finally
    R.Free;
  end;
end;

function AskedReadOnly: string;
var
  R: TRegistry;
begin
  R := TRegistry.Create;
  try
    R.RootKey := HKEY_LOCAL_MACHINE;
    if R.OpenKeyReadOnly(KEY_NAME) then
      Result := R.ReadString('Folder');
  finally
    R.Free;
  end;
end;

function OwnAccess: string;
var
  R: TRegistry;
begin
  R := TRegistry.Create;
  try
    R.Access := KEY_READ;
    R.RootKey := HKEY_LOCAL_MACHINE;
    if R.OpenKey(KEY_NAME, False) then
      Result := R.ReadString('Folder');
  finally
    R.Free;
  end;
end;

{ the root key itself opens for everybody }
function Classes(AList: TStrings): Boolean;
var
  R: TRegistry;
begin
  R := TRegistry.Create;
  try
    R.RootKey := HKEY_CLASSES_ROOT;
    Result := R.OpenKey('', False) and R.OpenKey('\', False);
    if Result then R.GetKeyNames(AList);
  finally
    R.Free;
  end;
end;

procedure Install(const AFolder: string);
var
  R: TRegistry;
begin
  R := TRegistry.Create;
  try
    R.RootKey := HKEY_LOCAL_MACHINE;
    if R.OpenKey(KEY_NAME, False) then
      R.WriteString('Folder', AFolder);
  finally
    R.Free;
  end;
end;

procedure Fill(ARegistry: TRegistry);
begin
  ARegistry.WriteString('Folder', 'x');
end;

procedure InstallElsewhere;
var
  R: TRegistry;
begin
  R := TRegistry.Create;
  try
    R.RootKey := HKEY_LOCAL_MACHINE;
    if R.OpenKey(KEY_NAME, False) then
      Fill(R);
  finally
    R.Free;
  end;
end;

end.
