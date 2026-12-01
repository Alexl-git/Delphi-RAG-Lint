program DLLookupCacheTests;

{$APPTYPE CONSOLE}

// LOOKUP-ORM3-S.1 run test of uDLLookupCache_SERVER.PAS (drag-lint 1.62 spec soundness rule 6): preload, answer,
// current client gets no bytes, invalidate -> that table's version + 1, reload-all -> every version + 1 and the
// table count, an unregistered table -> TryAnswer False, 8 concurrent readers during swaps never see a torn snapshot,
// and the cmdTableLoad wire of DLLookupAnswerTableLoad.
// Runs on a PRIVATE embedded Firebird 4 against a fixture database the test creates (no server, no user database):
//   DLLookupCacheTests.exe <folder with embedded fbclient.dll> <work folder>
// run_tests.ps1 prepares both. Exit code = number of failed checks.

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Param,
  FireDAC.Stan.Error,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.StorageBin,
  FireDAC.DatS,
  FireDAC.Phys.Intf,
  FireDAC.Phys,
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.DApt.Intf,
  FireDAC.DApt,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  FireDAC.ConsoleUI.Wait,
  iLoggingServiceP,
  uDatasetsDef in '..\..\uDatasetsDef.pas',
  uDLLookupCache_SERVER in '..\..\uDLLookupCache_SERVER.PAS';

const
  READER_COUNT = 8;
  SWAP_CYCLES = 10;
  WAIT_MS = 10000;
  POLL_MS = 5;
  SWAP_PAUSE_MS = 20;
  SWAP_ID_BASE = 100;
  FIXTURE_TABLE_COUNT = 3;
  DEFAULT_TABLE_COUNT = 16;
  LKA_ROWS = 3;
  LKA_VERSION_AFTER_RELOAD_ALL = 3;

var
  Fails : Integer = 0;
  Checks: Integer = 0;
  DbPath: string;
  Link  : TFDPhysFBDriverLink;
  Params: TStringList;
  Writer: TFDConnection;

procedure Check(pCond: Boolean; const pWhat: string);
begin
  Inc(Checks);
  if not pCond then
  begin
    Inc(Fails);
    Writeln('FAIL: ', pWhat);
  end;
end;

function Bytes(const pText: string): TBytes;
begin
  Result:= TEncoding.UTF8.GetBytes(pText);
end;

function Text(const pBytes: TBytes): string;
begin
  Result:= TEncoding.UTF8.GetString(pBytes);
end;

// Decodes an sfBinary snapshot; nil when the bytes do not load.
function Decode(const pSnap: TBytes): TFDMemTable;
var
  MS: TMemoryStream;
begin
  Result:= TFDMemTable.Create(nil);
  MS:= TMemoryStream.Create;
  try
    try
      if Length(pSnap) > 0 then MS.WriteBuffer(pSnap[0], Length(pSnap));
      MS.Position:= 0;
      Result.LoadFromStream(MS, sfBinary);
    except
      on E: Exception do
      begin
        Writeln('decode failed: ', E.Message);
        FreeAndNil(Result);
      end;
    end;
  finally
    MS.Free;
  end;
end;

procedure Exec(const pSQL: string);
begin
  Writer.StartTransaction;
  try
    Writer.ExecSQL(pSQL);
    Writer.Commit;
  except
    Writer.Rollback;
    raise;
  end;
end;

procedure CreateFixture(const pFbDir, pWork: string);
begin
  DbPath:= IncludeTrailingPathDelimiter(pWork) + 'dllookup_fixture.fdb';
  if not DeleteFile(DbPath) and FileExists(DbPath) then raise EInOutError.Create('cannot delete old fixture ' + DbPath);
  Link:= TFDPhysFBDriverLink.Create(nil);
  Link.VendorLib:= IncludeTrailingPathDelimiter(pFbDir) + 'fbclient.dll';
  Params:= TStringList.Create;
  Params.Values['DriverID'] := 'FB';
  Params.Values['Database'] := DbPath;
  Params.Values['User_Name']:= 'SYSDBA';
  Params.Values['Password'] := 'masterkey';
  Params.Values['CharacterSet']:= 'UTF8';
  Writer:= TFDConnection.Create(nil);
  Writer.Params.Assign(Params);
  Writer.Params.Values['OpenMode']:= 'Create';
  Writer.LoginPrompt:= False;
  Writer.Connected:= True;
  Exec('CREATE TABLE LKA (ID INTEGER NOT NULL PRIMARY KEY, NAME VARCHAR(40), NOTE BLOB SUB_TYPE TEXT)');
  Exec('CREATE TABLE LKB (CODE VARCHAR(10) NOT NULL PRIMARY KEY, DESCR VARCHAR(40))');
  Exec('CREATE TABLE FIB$DATASETS_INFO (UPDATE_TABLE_NAME VARCHAR(63), KEY_FIELD VARCHAR(63), ' +
    'NAME_GENERATOR VARCHAR(63), SELECT_SQL BLOB SUB_TYPE TEXT, INSERT_SQL BLOB SUB_TYPE TEXT, ' +
    'UPDATE_SQL BLOB SUB_TYPE TEXT, DELETE_SQL BLOB SUB_TYPE TEXT, REFRESH_SQL BLOB SUB_TYPE TEXT)');
  Exec('CREATE TABLE FIB$FIELDS_INFO (TABLE_NAME VARCHAR(63), FIELD_NAME VARCHAR(63), FIELD_TYPE INTEGER, ' +
    'ISCALCULATED BOOLEAN, ISLOOKUP BOOLEAN)');
  Exec('INSERT INTO LKA VALUES (3, ''three'', ''note 3'')');
  Exec('INSERT INTO LKA VALUES (1, ''one'', ''note 1'')');
  Exec('INSERT INTO LKA VALUES (2, ''two'', ''note 2'')');
  Exec('INSERT INTO LKB VALUES (''B'', ''bee'')');
  Exec('INSERT INTO LKB VALUES (''A'', ''ay'')');
  // FIB$ metadata for LKA only: NOTE is a blob (261) -> the cache selects ID,NAME like the existing path.
  Exec('INSERT INTO FIB$DATASETS_INFO (UPDATE_TABLE_NAME, KEY_FIELD) VALUES (''LKA'', ''ID'')');
  Exec('INSERT INTO FIB$FIELDS_INFO VALUES (''LKA'', ''ID'', 8, FALSE, FALSE)');
  Exec('INSERT INTO FIB$FIELDS_INFO VALUES (''LKA'', ''NAME'', 37, FALSE, FALSE)');
  Exec('INSERT INTO FIB$FIELDS_INFO VALUES (''LKA'', ''NOTE'', 261, FALSE, FALSE)');
end;

function FixtureTables: TArray<TDLLookupTableDef>;
begin
  SetLength(Result, FIXTURE_TABLE_COUNT);
  Result[0].TableName:= 'lka';
  Result[0].KeyField := 'ID';
  Result[1].TableName:= 'LKB';
  Result[1].KeyField := 'CODE';
  Result[2].TableName:= 'MISSING';
  Result[2].KeyField := 'ID';
end;

function WaitVersion(pCache: TDLLookupCache_SERVER; const pTable: string; pVersion: Int64): Boolean;
var
  T0: UInt64;
begin
  T0:= TThread.GetTickCount64;
  while pCache.TableVersion(pTable) < pVersion do
  begin
    if TThread.GetTickCount64 - T0 > WAIT_MS then Exit(False);
    Sleep(POLL_MS);
  end;
  Result:= True;
end;

procedure TestDefaultTables;
var
  Names: TStringList;
begin
  Names:= TStringList.Create;
  try
    for var D in DLLookupDefaultTables do Names.Values[D.TableName]:= D.KeyField;
    Check(Names.Count = DEFAULT_TABLE_COUNT, 'default list has 16 tables, got ' + IntToStr(Names.Count));
    Check(Names.Values['MACHTYP'] = 'TYPEID', 'MACHTYP key TYPEID');
    Check(Names.Values['OPERNAME'] = 'NAME', 'OPERNAME key NAME');
    Check(Names.Values['CAUSFAIL'] = 'ID', 'CAUSFAIL key ID');
    for var Big in ['FOLDERS', 'PROCPART', 'PROCPARO', 'OPERAT', 'MSCLIST', 'INSPRSLT'] do
      Check(Names.IndexOfName(Big) < 0, Big + ' is excluded');
  finally
    Names.Free;
  end;
end;

procedure TestCache;
var
  Cache  : TDLLookupCache_SERVER;
  Snap   : TBytes;
  Version: Int64;
  MT     : TFDMemTable;
  Raised : Boolean;
begin
  Cache:= TDLLookupCache_SERVER.Create(nil, FixtureTables);
  try
    // before preload
    Check(not Cache.TryAnswer('LKA', 0, Snap, Version), 'no answer before preload');
    Check(Cache.TableVersion('LKA') = 0, 'registered, not loaded -> version 0');
    Check(Cache.TableVersion('NOPE') = -1, 'unregistered -> version -1');
    Raised:= False;
    try
      Cache.EnsurePreloaded(nil);
    except
      on E: EDLLookupCache do Raised:= True;
    end;
    Check(Raised, 'EnsurePreloaded without parameters raises EDLLookupCache');

    // preload
    Cache.SetConnectionParams(Params);
    Cache.Preload;
    Check(Cache.TableVersion('LKA') = 1, 'LKA preloaded at version 1');
    Check(Cache.TableVersion('lkb') = 1, 'LKB preloaded at version 1 (any case)');
    Check(Cache.TableVersion('MISSING') = 0, 'a table that fails to load stays version 0');
    Check(not Cache.TryAnswer('MISSING', 0, Snap, Version), 'a table that failed to load is not answered');

    // answer
    Check(Cache.TryAnswer('LKA', 0, Snap, Version) and (Version = 1) and (Length(Snap) > 0), 'LKA answered with bytes');
    MT:= Decode(Snap);
    try
      Check(MT <> nil, 'LKA snapshot decodes');
      if MT <> nil then
      begin
        Check(MT.RecordCount = LKA_ROWS, 'LKA 3 rows, got ' + IntToStr(MT.RecordCount));
        Check((MT.FindField('ID') <> nil) and (MT.FindField('NAME') <> nil), 'LKA has ID and NAME');
        Check(MT.FindField('NOTE') = nil, 'LKA blob column NOTE not selected (FIB$ NonBlobCols)');
        MT.First;
        Check(MT.FieldByName('ID').AsInteger = 1, 'LKA ordered by key');
      end;
    finally
      MT.Free;
    end;
    Check(Cache.TryAnswer('LKB', 0, Snap, Version), 'LKB answered');
    MT:= Decode(Snap);
    try
      Check((MT <> nil) and (MT.RecordCount = 2) and (MT.FindField('DESCR') <> nil), 'LKB 2 rows, all columns (no FIB$ row)');
      if MT <> nil then
      begin
        MT.First;
        Check(MT.FieldByName('CODE').AsString = 'A', 'LKB ordered by key CODE');
      end;
    finally
      MT.Free;
    end;

    // current client gets no bytes
    Check(Cache.TryAnswer('LKA', 1, Snap, Version) and (Version = 1) and (Length(Snap) = 0), 'current client: no bytes');
    // unregistered
    Check(not Cache.TryAnswer('NOPE', 0, Snap, Version), 'unregistered table -> False');

    // invalidate
    Exec('INSERT INTO LKA VALUES (4, ''four'', NULL)');
    Cache.Invalidate('nope');
    Cache.Invalidate('lka');
    Check(WaitVersion(Cache, 'LKA', 2), 'invalidate -> LKA version 2');
    Check(Cache.TableVersion('LKA') = 2, 'invalidate bumps by exactly one');
    Check(Cache.TableVersion('LKB') = 1, 'invalidate leaves LKB at version 1');
    Cache.TryAnswer('LKA', 1, Snap, Version);
    MT:= Decode(Snap);
    try
      Check((MT <> nil) and (MT.RecordCount = LKA_ROWS + 1), 'LKA reload sees the committed row');
    finally
      MT.Free;
    end;

    // reload-all
    Check(Cache.ReloadAll = 2, 'reload-all returns the table count (2 loadable)');
    Check(Cache.TableVersion('LKA') = LKA_VERSION_AFTER_RELOAD_ALL, 'reload-all: LKA version + 1');
    Check(Cache.TableVersion('LKB') = 2, 'reload-all: LKB version + 1');
    Check(Cache.TableVersion('MISSING') = 0, 'reload-all: a failing table stays 0');
  finally
    Cache.Free;
  end;
end;

procedure TestWire;
var
  Answer : TBytes;
  Cache  : TDLLookupCache_SERVER;
  Head   : string;
  MT     : TFDMemTable;
begin
  Check(not DLLookupAnswerTableLoad(Bytes('TABLE=LKA|BLOBS=0|SRC=LOOKUP|VER=0|WHERE='), Params, Answer),
    'no server cache -> existing path');
  Cache:= TDLLookupCache_SERVER.Create(nil, FixtureTables);
  SetDLLookupCacheServer(Cache);
  try
    // the first lookup request preloads with the session's parameters
    Check(DLLookupAnswerTableLoad(Bytes('TABLE=LKA|BLOBS=0|SRC=LOOKUP|VER=0|WHERE='), Params, Answer),
      'lookup request answered');
    Head:= 'VER=1|';
    Check(Text(Copy(Answer, 0, Length(Head))) = Head, 'answer starts VER=1|');
    MT:= Decode(Copy(Answer, Length(Head), MaxInt));
    try
      Check((MT <> nil) and (MT.RecordCount = LKA_ROWS + 1), 'answer bytes after VER= decode');
    finally
      MT.Free;
    end;
    Check(DLLookupAnswerTableLoad(Bytes('TABLE=LKA|BLOBS=0|SRC=LOOKUP|VER=1|WHERE='), Params, Answer)
      and (Text(Answer) = 'VER=1|'), 'current client: VER=1| and no bytes');
    Check(not DLLookupAnswerTableLoad(Bytes('TABLE=LKA|BLOBS=0|WHERE='), Params, Answer), 'no SRC -> existing path');
    Check(not DLLookupAnswerTableLoad(Bytes('TABLE=LKA|BLOBS=0|SRC=LOOKUP|VER=0|WHERE=ID = 1'), Params, Answer),
      'where clause -> existing path');
    Check(not DLLookupAnswerTableLoad(Bytes('TABLE=LKA|BLOBS=1|SRC=LOOKUP|VER=0|WHERE='), Params, Answer),
      'BLOBS=1 -> existing path');
    Check(not DLLookupAnswerTableLoad(Bytes('TABLE=NOPE|BLOBS=0|SRC=LOOKUP|VER=0|WHERE='), Params, Answer),
      'unregistered table -> existing path');
    Check(not DLLookupAnswerTableLoad(Bytes('TABLE=MISSING|BLOBS=0|SRC=LOOKUP|VER=0|WHERE='), Params, Answer),
      'table that failed to load -> existing path');
    Check(DLLookupAnswerTableLoad(Bytes('TABLE=*|BLOBS=0|SRC=LOOKUP|RELOAD=ALL|WHERE='), Params, Answer)
      and (Text(Answer) = 'RELOADED=2|'), 'reload-all answers RELOADED=2|, got ' + Text(Answer));
    Check(Cache.TableVersion('LKA') = 2, 'reload-all over the wire bumps LKA');
    Check(DLLookupPayloadValue(Bytes('TABLE=X|SRC=LOOKUP|WHERE='), 'SRC') = 'LOOKUP', 'payload value');
    Check(DLLookupPayloadValue(Bytes('TABLE=X|WHERE='), 'SRC') = '', 'absent key -> empty');
  finally
    SetDLLookupCacheServer(nil);
  end;
  Check(DLLookupCacheServer = nil, 'SetDLLookupCacheServer(nil) clears the cache');
end;

type
  TReader = class(TThread)
  private
    FCache: TDLLookupCache_SERVER;
    FSeen : TDictionary<Int64, Integer>;   // version -> row count, shared, under FGuard
    FGuard: TCriticalSection;
    FBase : Int64;
    FRows0: Integer;
    FTorn : Integer;
    FReads: Integer;
    procedure ReadLoop;
  protected
    procedure Execute; override;
  public
    constructor Create(pCache: TDLLookupCache_SERVER; pSeen: TDictionary<Int64, Integer>; pGuard: TCriticalSection;
      pBase: Int64; pRows0: Integer);
    property Torn: Integer read FTorn;
    property Reads: Integer read FReads;
  end;

constructor TReader.Create(pCache: TDLLookupCache_SERVER; pSeen: TDictionary<Int64, Integer>; pGuard: TCriticalSection;
  pBase: Int64; pRows0: Integer);
begin
  FCache:= pCache;
  FSeen := pSeen;
  FGuard:= pGuard;
  FBase := pBase;
  FRows0:= pRows0;
  inherited Create(False);
end;

procedure TReader.Execute;
begin
  try
    ReadLoop;
  except
    on E: Exception do
    begin
      Writeln('reader failed: ', E.Message);
      Inc(FTorn);
    end;
  end;
end;

procedure TReader.ReadLoop;
var
  Snap   : TBytes;
  Version: Int64;
  MT     : TFDMemTable;
begin
  while not Terminated do
  begin
    if not FCache.TryAnswer('LKA', -1, Snap, Version) then
    begin
      Inc(FTorn);
      Continue;
    end;
    Inc(FReads);
    MT:= Decode(Snap);
    try
      // every version v carries exactly FRows0 + (v - FBase) rows: one insert per invalidate
      if (MT = nil) or (MT.RecordCount <> FRows0 + (Version - FBase)) then Inc(FTorn);
    finally
      MT.Free;
    end;
    FGuard.Enter;
    try
      FSeen.AddOrSetValue(Version, 1);
    finally
      FGuard.Leave;
    end;
  end;
end;

procedure TestConcurrentReaders;
var
  Cache  : TDLLookupCache_SERVER;
  Readers: TArray<TReader>;
  Seen   : TDictionary<Int64, Integer>;
  Guard  : TCriticalSection;
  Base   : Int64;
  Rows0  : Integer;
  Snap   : TBytes;
  MT     : TFDMemTable;
  TornSum: Integer;
  ReadSum: Integer;
begin
  Cache:= TDLLookupCache_SERVER.Create(nil, FixtureTables);
  Seen := TDictionary<Int64, Integer>.Create;
  Guard:= TCriticalSection.Create;
  try
    Cache.SetConnectionParams(Params);
    Cache.Preload;
    Cache.TryAnswer('LKA', -1, Snap, Base);
    MT:= Decode(Snap);
    try
      Rows0:= if MT = nil then -1 else MT.RecordCount;
    finally
      MT.Free;
    end;
    SetLength(Readers, READER_COUNT);
    for var I:= 0 to READER_COUNT - 1 do Readers[I]:= TReader.Create(Cache, Seen, Guard, Base, Rows0);
    try
      for var C:= 1 to SWAP_CYCLES do
      begin
        Exec(Format('INSERT INTO LKA VALUES (%d, ''r%d'', NULL)', [SWAP_ID_BASE + C, C]));
        Cache.Invalidate('LKA');
        Check(WaitVersion(Cache, 'LKA', Base + C), 'swap cycle ' + IntToStr(C) + ' reached its version');
        Sleep(SWAP_PAUSE_MS);
      end;
    finally
      for var I:= 0 to READER_COUNT - 1 do Readers[I].Terminate;
      TornSum:= 0;
      ReadSum:= 0;
      for var I:= 0 to READER_COUNT - 1 do
      begin
        Readers[I].WaitFor;
        Inc(TornSum, Readers[I].Torn);
        Inc(ReadSum, Readers[I].Reads);
        Readers[I].Free;
      end;
    end;
    Check(TornSum = 0, '8 readers: no torn snapshot, got ' + IntToStr(TornSum));
    Check(ReadSum > SWAP_CYCLES, '8 readers did read (' + IntToStr(ReadSum) + ')');
    Check(Seen.Count > 1, 'readers saw more than one version (' + IntToStr(Seen.Count) + ')');
    Check(Cache.TableVersion('LKA') = Base + SWAP_CYCLES, 'one version per invalidate');
  finally
    Guard.Free;
    Seen.Free;
    Cache.Free;
  end;
end;

begin
  try
    if ParamCount < 2 then
    begin
      Writeln('usage: DLLookupCacheTests <embedded fbclient folder> <work folder>');
      ExitCode:= 1;
      Exit;
    end;
    CreateFixture(ParamStr(1), ParamStr(2));
    try
      TestDefaultTables;
      TestCache;
      TestWire;
      TestConcurrentReaders;
    finally
      Writer.Free;
      Params.Free;
      Link.Free;
    end;
  except
    on E: Exception do
    begin
      Inc(Fails);
      Writeln('FAIL: unexpected ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln(Format('DLLookupCacheTests: %d checks, %d failed -> %s', [Checks, Fails, if Fails = 0 then 'PASS' else 'FAIL']));
  ExitCode:= Fails;
end.
