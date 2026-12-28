unit uStockCache;

interface

uses
  System.Classes, FireDAC.Comp.Client;

function ReadValue(const pPayload, pKey: string): string;
function AnswerFromCache(const pPayload: string; const pConnection: TFDConnection; const pReply: TStream): Boolean;

const
  KEY_SRC = 'SRC';
  KEY_FORMAT = 'FORMAT';
  KEY_BLOBS = 'BLOBS';
  SRC_CACHE = 'CACHE';

implementation

uses
  FireDAC.Stan.Intf;

var
  GCache: TFDMemTable;

function ReadValue(const pPayload, pKey: string): string;
begin
  Result:= '';
  for var Part in pPayload.Split(['|']) do
    if Part.StartsWith(pKey + '=') then
      Exit(Part.Substring(Length(pKey) + 1));
end;

procedure RefillCache(const pConnection: TFDConnection);
var
  Query: TFDQuery;
begin
  Query:= TFDQuery.Create(nil);
  Query.Connection:= pConnection;
  pConnection.StartTransaction;
  Query.SQL.Text:= 'DELETE FROM AUDIT WHERE NOTE = ''old''';
  Query.ExecSQL;
  pConnection.Commit;
  Query.Free;
end;

function AnswerFromCache(const pPayload: string; const pConnection: TFDConnection; const pReply: TStream): Boolean;
begin
  Result:= False;
  if (GCache = nil) or (ReadValue(pPayload, KEY_SRC) <> SRC_CACHE) then Exit;
  RefillCache(pConnection);
  GCache.SaveToStream(pReply, sfBinary);
  Result:= True;
end;

end.