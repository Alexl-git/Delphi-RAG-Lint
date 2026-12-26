unit uQueryLoop;

{ query-in-loop: the except part of a loop and a rights statement are no query per row (PREC28-B). }

interface

uses
  System.Classes, FireDAC.Comp.Client;

procedure RestoreRows(AQuery: TFDQuery);
procedure CopyRows(AQuery: TFDQuery; ACount: Integer);
procedure Import(AQuery: TFDQuery; AFiles: TStrings);
procedure Revoke(AConn: TFDConnection; ANames: TStrings);
procedure Store(ATarget: TFDConnection; const ANames: TArray<string>);

implementation

uses
  System.SysUtils;

procedure RestoreRows(AQuery: TFDQuery);
begin
  AQuery.SQL.Text:= 'SELECT ID FROM STOCK';
  AQuery.Open;
end;

procedure CopyRows(AQuery: TFDQuery; ACount: Integer);
var
  I: Integer;
begin
  for I:= 1 to ACount do
    RestoreRows(AQuery); // HIT
end;

procedure Import(AQuery: TFDQuery; AFiles: TStrings);
var
  FileName: string;
begin
  for FileName in AFiles do
    try
      AFiles.LoadFromFile(FileName);
    except
      on E: Exception do
        RestoreRows(AQuery);
    end;
end;

procedure Revoke(AConn: TFDConnection; ANames: TStrings);
var
  User: string;
begin
  for User in ANames do
    AConn.ExecSQL(Format('REVOKE %s FROM USER %s', ['READER', User]));
end;

procedure Store(ATarget: TFDConnection; const ANames: TArray<string>);
var
  Name: string;
begin
  for Name in ANames do
    ATarget.ExecSQL('INSERT INTO STOCK (NAME) VALUES (:N)', [Name]); // HIT
end;

end.