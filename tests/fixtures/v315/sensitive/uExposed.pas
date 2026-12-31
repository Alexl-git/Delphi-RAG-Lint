unit uExposed;

{ schema-sensitive-field-exposed on PATIENT of db.ddl. FULL_NAME is marked personal and DIAGNOSIS health, the others are not marked.
  A line that must report ends with "// FIRE". }

interface

uses
  System.Classes, System.JSON, Vcl.StdCtrls;

type
  TAppLog = class
    procedure Info(const AText: string);
    procedure Add(const AText: string);
  end;

procedure Logs(ALogger, ADialog: TAppLog);
procedure Files(AMemo: TMemo; AList: TListBox);
procedure Json(AObject: TJSONObject; AArray: TJSONArray);
procedure Kept;

implementation

uses
  System.SysUtils, System.IOUtils, Winapi.Windows, FireDAC.Comp.Client;

procedure TAppLog.Info(const AText: string);
begin
end;

procedure TAppLog.Add(const AText: string);
begin
end;

procedure WriteLog(const AText: string);
begin
end;

function Masked(const AText: string): string;
begin
  Result := StringOfChar('*', Length(AText));
end;

procedure Logs(ALogger, ADialog: TAppLog);
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT ID, FULL_NAME, DIAGNOSIS, WARD FROM PATIENT';
  Q.Open;
  WriteLog(Q.FieldByName('FULL_NAME').AsString); // FIRE
  WriteLog('patient ' + Q.FieldByName('DIAGNOSIS').AsString + '.'); // FIRE
  ALogger.Info(Format('%s in %s', [Q.FieldByName('FULL_NAME').AsString.Trim, Q.FieldByName('WARD').AsString])); // FIRE
  ALogger.Add(UpperCase(Q.FieldByName('FULL_NAME').DisplayText)); // FIRE
  OutputDebugString(PChar(Q.FieldByName('DIAGNOSIS').AsString)); // FIRE
  WriteLog(Q.FieldByName('WARD').AsString);
  WriteLog(Masked(Q.FieldByName('FULL_NAME').AsString));
  WriteLog(IntToStr(Q.FieldByName('FULL_NAME').AsString.Length));
  WriteLog(BoolToStr(Q.FieldByName('FULL_NAME').AsString = '', True));
  WriteLog('FULL_NAME');
  ADialog.Add(Q.FieldByName('FULL_NAME').AsString);
end;

procedure Files(AMemo: TMemo; AList: TListBox);
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM PATIENT';
  Q.Open;
  TFile.AppendAllText('p.txt', Q.FieldByName('FULL_NAME').AsString); // FIRE
  Writeln(Q.FieldByName('DIAGNOSIS').AsString); // FIRE
  AMemo.Lines.Add(Q.FieldByName('DIAGNOSIS').AsString); // FIRE
  AList.Items.AddObject(Q.FieldByName('FULL_NAME').AsString, nil); // FIRE
  AList.Items.Add(Q.FieldByName('WARD').AsString);
end;

procedure Json(AObject: TJSONObject; AArray: TJSONArray);
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM PATIENT';
  Q.Open;
  AObject.AddPair('name', Q.FieldByName('FULL_NAME').AsString); // FIRE
  AArray.AddElement(TJSONString.Create(Q.FieldByName('DIAGNOSIS').AsString)); // FIRE
  AObject.AddPair('ward', Q.FieldByName('WARD').AsString);
end;

procedure Kept;
var
  Q: TFDQuery;
  S: string;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM PATIENT';
  Q.Open;
  Q.Edit;
  Q.FieldByName('FULL_NAME').AsString := 'x';
  S := Q.FieldByName('FULL_NAME').AsString;
  if S <> '' then
    Q.Post;
end;

end.
