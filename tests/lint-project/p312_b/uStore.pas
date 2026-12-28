unit uStore;

interface

uses
  System.IniFiles, Data.DB, Vcl.DBCtrls;

procedure Save(AIni: TIniFile; const AValue: string);

implementation

type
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
