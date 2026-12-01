unit uDLLookupLayer_ORM3_CLIENT;

{ ORM3 implementation of IDLLookupLayer (drag-lint 1.62, LOOKUP-ORM3-C.1; hand-written golden, the generator
  Orm3LookupClientUnit is pinned to these bytes). Wire: spec 5.4 / CONTRACTS-162 2.5, with the reload-all request of
  LOOKUP-ORM3-S.0 (TABLE=*). }

interface

uses
  System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , Data.DB
  , Winapi.Windows
  , FireDAC.Stan.Intf
  , FireDAC.Stan.Option
  , FireDAC.Stan.StorageBin
  , FireDAC.Comp.DataSet
  , FireDAC.Comp.Client
  , Pipes.Protocol
  , uPipeClientConnection
  , iLoggingServiceP
  , DLLookupLayerIntf
  ;

type
  /// <summary>The ORM3 lookup layer: one read-only TFDMemTable per lookup table, filled over the pipe from the
  /// server's lookup cache (cmdTableLoad with SRC=LOOKUP).</summary>
  /// <remarks>Main thread only. Does not own the connection. Owns every dataset it returns. An old server answers a
  /// plain sfBinary stream without a VER= prefix: the table then reloads fully on every Refresh.</remarks>
  TDLLookupLayer_ORM3_CLIENT = class(TInterfacedObject, IDLLookupLayer)
    private
      FConnection: TPipeClientConnection; // shared, not owned
      FLogger    : IABZLoggingSys       ;
      FTables    : TObjectDictionary<string, TFDMemTable>;
      FVersions  : TDictionary<string, Int64>;

      procedure Log(AType: TMessageType; const AMsg: string);
      function KeyOf(const pTable: string): string;
      function BuildLoadPayload(const pTable: string; pVersion: Int64): TBytes;
      function ParseVersionPrefix(const pPayload: TBytes; out pVersion: Int64; out pDataStart: Integer): Boolean;
      procedure LoadInto(const pTable: string; pMem: TFDMemTable; pForce: Boolean);
    protected
      /// <summary>Sends one cmdTableLoad request over the shared connection; the seam a test overrides.</summary>
      /// <param name="pPayload">The request payload.</param>
      /// <param name="pRspHdr">The response header.</param>
      /// <param name="pRspPayload">The response payload.</param>
      /// <returns>ERROR_SUCCESS, or the pipe error code.</returns>
      function Transact(const pPayload: TBytes; out pRspHdr: TPipeMessageHeader; out pRspPayload: TBytes): DWORD; virtual;
    public
      /// <summary>Creates the layer over an open pipe connection.</summary>
      /// <param name="AConnection">The shared pipe connection; not owned; must outlive the layer.</param>
      /// <param name="ALogger">Optional logger; nil = no logging.</param>
      constructor Create(AConnection: TPipeClientConnection; ALogger: IABZLoggingSys = nil);
      destructor Destroy; override;

      /// <summary>The dataset of one lookup table; loaded on the first call.</summary>
      /// <param name="pTable">Table name as the repository's DESTTABLE spells it.</param>
      /// <returns>An open read-only dataset with every row of pTable; the same instance per table.</returns>
      /// <exception cref="EDLLookupLayer">Raised when the table cannot be loaded from the server.</exception>
      function LookupTable(const pTable: string): TDataSet;
      /// <summary>Re-asks the server with the kept version and reloads only when new bytes arrive.</summary>
      /// <param name="pTable">Table name; '' = every table loaded so far; a table not loaded yet is ignored.</param>
      /// <exception cref="EDLLookupLayer">Raised when the server request fails.</exception>
      procedure Refresh(const pTable: string = '');
      /// <summary>Asks the server to rebuild every lookup table (RELOAD=ALL), then refreshes every loaded table.</summary>
            /// <exception cref="EDLLookupLayer">Raised when the server does not answer RELOADED=n (an old server).</exception>
      procedure ReloadServerLookups;
  end;

/// <summary>Reloads the lookup tables of the server and of the registered layer.</summary>
/// <exception cref="EDLLookupLayer">Raised when the registered layer is not the ORM3 one, or none is registered.</exception>
procedure DLReloadServerLookups;

implementation

const
  WIRE_VER      = 'VER=';
  WIRE_RELOADED = 'RELOADED=';
  WIRE_SEP      = '|';
  WIRE_RELOAD   = 'TABLE=*|BLOBS=0|SRC=LOOKUP|RELOAD=ALL|WHERE=';
  WIRE_MAX_VER_LEN = 32; // longest VER=<n>| prefix searched for the terminating bar

procedure DLReloadServerLookups;
var
  Layer: IDLLookupLayer;
begin
  Layer:= DLLookupLayer;
  if TObject(Layer) is not TDLLookupLayer_ORM3_CLIENT then
  begin
    raise EDLLookupLayer.Create('DLReloadServerLookups: the registered lookup layer is not the ORM3 one');
  end;
  (TObject(Layer) as TDLLookupLayer_ORM3_CLIENT).ReloadServerLookups;
end;

{ TDLLookupLayer_ORM3_CLIENT }

constructor TDLLookupLayer_ORM3_CLIENT.Create(AConnection: TPipeClientConnection; ALogger: IABZLoggingSys);
begin
  inherited Create;
  FConnection:= AConnection;
  FLogger    := ALogger;
  FTables    := TObjectDictionary<string, TFDMemTable>.Create([doOwnsValues]);
  FVersions  := TDictionary<string, Int64>.Create;
end;

destructor TDLLookupLayer_ORM3_CLIENT.Destroy;
begin
  FVersions.Free;
  FTables.Free;
  inherited;
end;

procedure TDLLookupLayer_ORM3_CLIENT.Log(AType: TMessageType; const AMsg: string);
begin
  if Assigned(FLogger) then FLogger.LogMessage(AType, AMsg, 1);
end;

function TDLLookupLayer_ORM3_CLIENT.KeyOf(const pTable: string): string;
begin
  Result:= UpperCase(Trim(pTable));
end;

function TDLLookupLayer_ORM3_CLIENT.Transact(const pPayload: TBytes; out pRspHdr: TPipeMessageHeader; out pRspPayload: TBytes): DWORD;
begin
  if not (Assigned(FConnection) and FConnection.Connected) then
  begin
    pRspHdr:= Default(TPipeMessageHeader);
    pRspPayload:= nil;
    Exit(ERROR_PIPE_NOT_CONNECTED);
  end;
  Result:= FConnection.ExecuteCommand(cmdTableLoad, pPayload, pRspHdr, pRspPayload);
end;

function TDLLookupLayer_ORM3_CLIENT.BuildLoadPayload(const pTable: string; pVersion: Int64): TBytes;
begin
  Result:= TEncoding.UTF8.GetBytes('TABLE=' + pTable + '|BLOBS=0|SRC=LOOKUP|' + WIRE_VER + IntToStr(pVersion) + WIRE_SEP + 'WHERE=');
end;

// VER=<n>| at the start of the payload; False = no such prefix (an old server: the payload is the plain stream).
function TDLLookupLayer_ORM3_CLIENT.ParseVersionPrefix(const pPayload: TBytes; out pVersion: Int64; out pDataStart: Integer): Boolean;
var
  I, Limit: Integer;
  Head    : string;
begin
  Result:= False;
  pVersion:= 0;
  pDataStart:= 0;
  Limit:= Length(pPayload);
  if Limit > WIRE_MAX_VER_LEN then Limit:= WIRE_MAX_VER_LEN;
  if Limit <= Length(WIRE_VER) then Exit;
  for I:= 0 to Limit - 1 do
    if pPayload[I] = Ord(WIRE_SEP) then
    begin
      Head:= TEncoding.ASCII.GetString(pPayload, 0, I);
      if not Head.StartsWith(WIRE_VER) then Exit;
      if not TryStrToInt64(Copy(Head, Length(WIRE_VER) + 1, MaxInt), pVersion) then Exit;
      pDataStart:= I + 1;
      Exit(True);
    end;
end;

// One request for pTable; pForce = send version 0 so the server always answers with bytes (the first load).
procedure TDLLookupLayer_ORM3_CLIENT.LoadInto(const pTable: string; pMem: TFDMemTable; pForce: Boolean);
var
  Hdr      : TPipeMessageHeader;
  Rsp      : TBytes;
  GLE      : DWORD;
  KeptVer  : Int64;
  NewVer   : Int64;
  DataStart: Integer;
  HasPrefix: Boolean;
  BS       : TBytesStream;
  Data     : TBytes;
begin
  KeptVer:= 0;
  if not pForce then FVersions.TryGetValue(KeyOf(pTable), KeptVer);
  GLE:= Transact(BuildLoadPayload(pTable, KeptVer), Hdr, Rsp);
  if GLE <> ERROR_SUCCESS then
    raise EDLLookupLayer.CreateFmt('DLLookupLayer: %s: pipe error %d - %s', [pTable, GLE, SysErrorMessage(GLE)]);
  if TCommandID(Hdr.CommandID) <> rspData then
    raise EDLLookupLayer.CreateFmt('DLLookupLayer: %s: server answered %s', [pTable, CommandIDToStr(TCommandID(Hdr.CommandID))]);

  HasPrefix:= ParseVersionPrefix(Rsp, NewVer, DataStart);
  if not HasPrefix then
  begin
    NewVer:= 0;      // an old server: no version, the whole payload is the stream
    DataStart:= 0;
  end;

  if (HasPrefix and (DataStart >= Length(Rsp)) and pMem.Active) then
  begin
    FVersions.AddOrSetValue(KeyOf(pTable), NewVer); // the client is current: keep the rows
    Exit;
  end;
  if DataStart >= Length(Rsp) then
    raise EDLLookupLayer.CreateFmt('DLLookupLayer: %s: the server sent no rows', [pTable]);

  Data:= Copy(Rsp, DataStart, Length(Rsp) - DataStart);
  BS:= TBytesStream.Create(Data);
  try
    pMem.DisableControls;
    try
      pMem.LoadFromStream(BS, sfBinary);
      pMem.CachedUpdates:= False;
    finally
      pMem.EnableControls;
    end;
  finally
    BS.Free;
  end;
  FVersions.AddOrSetValue(KeyOf(pTable), NewVer);
end;

function TDLLookupLayer_ORM3_CLIENT.LookupTable(const pTable: string): TDataSet;
var
  Mem: TFDMemTable;
begin
  if not FTables.TryGetValue(KeyOf(pTable), Mem) then
  begin
    Mem:= TFDMemTable.Create(nil);
    try
      LoadInto(pTable, Mem, True);
    except
      Mem.Free;
      raise;
    end;
    FTables.Add(KeyOf(pTable), Mem);
  end;
  Result:= Mem;
end;

procedure TDLLookupLayer_ORM3_CLIENT.Refresh(const pTable: string);
var
  Keys: TArray<string>;
  Mem : TFDMemTable;
  K   : string;
begin
  if Trim(pTable) <> '' then
  begin
    if FTables.TryGetValue(KeyOf(pTable), Mem) then LoadInto(pTable, Mem, False);
    Exit;
  end;
  Keys:= FTables.Keys.ToArray;
  for K in Keys do
    LoadInto(K, FTables[K], False);
end;

procedure TDLLookupLayer_ORM3_CLIENT.ReloadServerLookups;
var
  Hdr : TPipeMessageHeader;
  Rsp : TBytes;
  GLE : DWORD;
  Text: string;
begin
  GLE:= Transact(TEncoding.UTF8.GetBytes(WIRE_RELOAD), Hdr, Rsp);
  if GLE <> ERROR_SUCCESS then
    raise EDLLookupLayer.CreateFmt('DLLookupLayer: reload: pipe error %d - %s', [GLE, SysErrorMessage(GLE)]);
  if TCommandID(Hdr.CommandID) <> rspData then
    raise EDLLookupLayer.Create('DLLookupLayer: reload: the server does not support reload-all (old server?)');
  Text:= TEncoding.UTF8.GetString(Rsp);
  if not Text.StartsWith(WIRE_RELOADED) then
    raise EDLLookupLayer.CreateFmt('DLLookupLayer: reload: unexpected answer "%s"', [Text]);
  Refresh('');
end;

end.
