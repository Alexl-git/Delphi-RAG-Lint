program DLLookupLayerTests;

{$APPTYPE CONSOLE}

// LOOKUP-ORM3-C.1 run test: DLLookupLayer.pas (interface unit) and uDLLookupLayer_ORM3_CLIENT.PAS, no database and no
// pipe: the ORM3 layer's Transact seam is overridden by a fake server. Exit code = number of failed checks.

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Data.DB,
  Winapi.Windows,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Param,
  FireDAC.Stan.Error,
  FireDAC.DatS,
  FireDAC.Phys.Intf,
  FireDAC.DApt.Intf,
  FireDAC.Stan.StorageBin,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  Pipes.Protocol,
  DLLookupLayerIntf in '..\..\DLLookupLayerIntf.pas',
  uDLLookupLayer_ORM3_CLIENT in '..\..\uDLLookupLayer_ORM3_CLIENT.PAS';

type
  TFakeLayer = class(TDLLookupLayer_ORM3_CLIENT)
  public
    Requests: TStringList;
    NextCmd : TCommandID;
    NextBytes: TBytes;
    Queue   : TList<TBytes>;
    NextGLE : DWORD;
    constructor Create;
    destructor Destroy; override;
  protected
    function Transact(const pPayload: TBytes; out pRspHdr: TPipeMessageHeader; out pRspPayload: TBytes): DWORD; override;
  end;

  TOtherLayer = class(TInterfacedObject, IDLLookupLayer)
    function LookupTable(const pTable: string): TDataSet;
    procedure Refresh(const pTable: string = '');
  end;

var
  Fails: Integer = 0;
  Checks: Integer = 0;

procedure Check(pCond: Boolean; const pWhat: string);
begin
  Inc(Checks);
  if not pCond then
  begin
    Inc(Fails);
    Writeln('FAIL: ', pWhat);
  end;
end;

constructor TFakeLayer.Create;
begin
  inherited Create(nil, nil);
  Requests:= TStringList.Create;
  Queue:= TList<TBytes>.Create;
  NextCmd:= rspData;
end;

destructor TFakeLayer.Destroy;
begin
  Queue.Free;
  Requests.Free;
  inherited;
end;

function TFakeLayer.Transact(const pPayload: TBytes; out pRspHdr: TPipeMessageHeader; out pRspPayload: TBytes): DWORD;
begin
  Requests.Add(TEncoding.UTF8.GetString(pPayload));
  pRspHdr:= Default(TPipeMessageHeader);
  pRspHdr.CommandID:= UInt32(NextCmd);
  pRspPayload:= NextBytes;
  if Queue.Count > 0 then
  begin
    pRspPayload:= Queue[0];
    Queue.Delete(0);
  end;
  Result:= NextGLE;
end;

function TOtherLayer.LookupTable(const pTable: string): TDataSet;
begin
  Result:= nil;
end;

procedure TOtherLayer.Refresh(const pTable: string);
begin
end;

// A sfBinary snapshot of a two-column table with pRows rows, behind an optional VER=<n>| prefix (pVer < 0 = none).
function Snapshot(pRows: Integer; pVer: Int64): TBytes;
var
  Mem: TFDMemTable;
  BS : TBytesStream;
  Pre: TBytes;
  I  : Integer;
begin
  Mem:= TFDMemTable.Create(nil);
  BS := TBytesStream.Create;
  try
    Mem.FieldDefs.Add('ID', ftInteger);
    Mem.FieldDefs.Add('NAME', ftString, 20);
    Mem.CreateDataSet;
    for I:= 1 to pRows do
    begin
      Mem.Append;
      Mem.FieldByName('ID').AsInteger:= I;
      Mem.FieldByName('NAME').AsString:= 'N' + IntToStr(I);
      Mem.Post;
    end;
    Mem.SaveToStream(BS, sfBinary);
    Result:= Copy(BS.Bytes, 0, BS.Size);
  finally
    BS.Free;
    Mem.Free;
  end;
  if pVer >= 0 then
  begin
    Pre:= TEncoding.ASCII.GetBytes('VER=' + IntToStr(pVer) + '|');
    Result:= Pre + Result;
  end;
end;

function FileBytes(const pName: string): TBytes;
var
  FS: TFileStream;
begin
  FS:= TFileStream.Create(pName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then FS.ReadBuffer(Result[0], FS.Size);
  finally
    FS.Free;
  end;
end;

procedure TestInterfaceUnit;
var
  B   : TBytes;
  I   : Integer;
  Bare: Boolean;
  Text: string;
  Raised: Boolean;
  L   : IDLLookupLayer;
begin
  B:= FileBytes(ExtractFilePath(ParamStr(0)) + '..\..\..\..\..\DLLookupLayerIntf.pas');
  Bare:= False;
  for I:= 0 to High(B) do
  begin
    if B[I] > 127 then Bare:= True;
    if (B[I] = 10) and ((I = 0) or (B[I - 1] <> 13)) then Bare:= True;
  end;
  Check(not Bare, 'DLLookupLayer.pas is 7-bit ASCII with CRLF only');
  Text:= TEncoding.ASCII.GetString(B);
  Check(Text.Contains('[''{DF4E1767-DB78-4B7F-9FAD-4BEC612DCCD7}'']'), 'GUID is the contract GUID');
  Check(Text.EndsWith('end.'#13#10), 'one final CRLF after end.');
  Check(not Text.EndsWith('end.'#13#10#13#10), 'no second final CRLF');

  Raised:= False;
  try
    DLLookupLayer;
  except
    on EDLLookupLayer do Raised:= True;
  end;
  Check(Raised, 'DLLookupLayer raises EDLLookupLayer before registration');
  L:= TOtherLayer.Create;
  SetDLLookupLayer(L);
  Check(DLLookupLayer = L, 'SetDLLookupLayer registers');
  SetDLLookupLayer(nil);
  Raised:= False;
  try
    DLLookupLayer;
  except
    on EDLLookupLayer do Raised:= True;
  end;
  Check(Raised, 'SetDLLookupLayer(nil) unregisters');
end;

procedure TestOrm3Layer;
var
  F  : TFakeLayer;
  Ref: IDLLookupLayer;
  D1, D2: TDataSet;
  Raised: Boolean;
begin
  F:= TFakeLayer.Create;
  Ref:= F;
  F.NextBytes:= Snapshot(3, 1);
  D1:= F.LookupTable('CAUSFAIL');
  Check(F.Requests.Count = 1, 'first LookupTable sends one request');
  Check(F.Requests[0] = 'TABLE=CAUSFAIL|BLOBS=0|SRC=LOOKUP|VER=0|WHERE=', 'load payload: ' + F.Requests[0]);
  Check(D1.Active and (D1.RecordCount = 3), 'dataset open with 3 rows');
  D2:= F.LookupTable('causfail');
  Check(D1 = D2, 'same instance per table, case-insensitive');
  Check(F.Requests.Count = 1, 'second LookupTable sends nothing');

  F.NextBytes:= TEncoding.ASCII.GetBytes('VER=1|');
  F.Refresh('CAUSFAIL');
  Check(F.Requests[1] = 'TABLE=CAUSFAIL|BLOBS=0|SRC=LOOKUP|VER=1|WHERE=', 'refresh sends the kept version: ' + F.Requests[1]);
  Check(D1.RecordCount = 3, 'current answer keeps the rows');

  F.NextBytes:= Snapshot(2, 2);
  F.Refresh('');
  Check(F.Requests[2] = 'TABLE=CAUSFAIL|BLOBS=0|SRC=LOOKUP|VER=1|WHERE=', 'refresh-all asks every loaded table');
  Check((D1.RecordCount = 2) and D1.Active, 'new version reloads the same dataset instance');
  F.Refresh('NOTLOADED');
  Check(F.Requests.Count = 3, 'refresh of a table never loaded sends nothing');

  F.Queue.Add(TEncoding.ASCII.GetBytes('RELOADED=22|'));
  F.NextBytes:= TEncoding.ASCII.GetBytes('VER=2|');
  F.Requests.Clear;
  F.ReloadServerLookups;
  Check(F.Requests[0] = 'TABLE=*|BLOBS=0|SRC=LOOKUP|RELOAD=ALL|WHERE=', 'reload-all payload: ' + F.Requests[0]);
  Check(F.Requests.Count = 2, 'reload-all then one refresh per loaded table');
  Check(Pos('VER=2|', F.Requests[1]) > 0, 'refresh after reload-all uses the kept version');

  F.NextBytes:= Snapshot(4, -1);  // an old server: plain sfBinary, no prefix
  D1:= F.LookupTable('OLDONE');
  Check(D1.RecordCount = 4, 'old server: plain stream loads');
  F.Requests.Clear;
  F.Refresh('OLDONE');
  Check(Pos('VER=0|', F.Requests[0]) > 0, 'old server: version stays 0');

  F.NextCmd:= rspError;
  F.NextBytes:= TEncoding.UTF8.GetBytes('unknown');
  Raised:= False;
  try F.ReloadServerLookups; except on EDLLookupLayer do Raised:= True; end;
  Check(Raised, 'rspError on reload-all raises EDLLookupLayer');
  F.NextCmd:= rspData;
  F.NextGLE:= ERROR_BROKEN_PIPE;
  Raised:= False;
  try F.LookupTable('OTHER'); except on EDLLookupLayer do Raised:= True; end;
  Check(Raised, 'pipe error on first load raises EDLLookupLayer');
  F.NextGLE:= ERROR_SUCCESS;

  SetDLLookupLayer(Ref);
  F.Queue.Add(TEncoding.ASCII.GetBytes('RELOADED=1|'));
  F.NextBytes:= TEncoding.ASCII.GetBytes('VER=0|');
  F.Requests.Clear;
  DLReloadServerLookups;
  Check((F.Requests.Count >= 1) and (Pos('RELOAD=ALL', F.Requests[0]) > 0), 'DLReloadServerLookups reaches the ORM3 layer');
  SetDLLookupLayer(TOtherLayer.Create);
  Raised:= False;
  try DLReloadServerLookups; except on EDLLookupLayer do Raised:= True; end;
  Check(Raised, 'DLReloadServerLookups on a foreign layer raises EDLLookupLayer');
  SetDLLookupLayer(nil);
end;

begin
  try
    TestInterfaceUnit;
    TestOrm3Layer;
  except
    on E: Exception do
    begin
      Inc(Fails);
      Writeln('EXCEPTION: ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln(Format('DLLookupLayerTests: %d checks, %d failed', [Checks, Fails]));
  ExitCode:= Fails;
end.
