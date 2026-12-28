unit uStore;

interface

uses
  System.SysUtils, System.IniFiles, Data.DB, Vcl.DBCtrls;

procedure Save(AIni: TIniFile; const AValue: string);
function IsServerFile(const AUrl: string): Boolean;
procedure Fetch(const AName: string);

implementation

type
  TFetcher = class
    class procedure Load(const AUrl, AName: string);
  end;
  TDateBox = class
  private
    FDataLink: TFieldDataLink;
    FTable: TDataSet;
    procedure Store;
    procedure Copy;
  end;

procedure Save(AIni: TIniFile; const AValue: string);
begin
  AIni.WriteString('Align', 'Token', AValue); // OK cleartext-credential-storage
  AIni.WriteString('Login', 'token_type', AValue); // OK cleartext-credential-storage
  AIni.WriteString('Login', 'access_token', AValue); // HIT cleartext-credential-storage
end;

function IsServerFile(const AUrl: string): Boolean;
begin
  Result := StrLIComp('ftp://', PChar(AUrl), 6) = 0; // OK cleartext-protocol
end;

procedure Fetch(const AName: string);
begin
  TFetcher.Load('ftp://files.example.com/list.txt', AName); // HIT cleartext-protocol
end;

class procedure TFetcher.Load(const AUrl, AName: string);
begin
  Writeln(AUrl, AName);
end;

procedure TDateBox.Store;
begin
  FDataLink.Edit; // OK dataset-edit-without-post
  FDataLink.Field.AsString := '1';
end;

procedure TDateBox.Copy;
begin
  FTable.Edit; // HIT dataset-edit-without-post
  FTable.FieldByName('Day').AsString := '1';
end;

end.
