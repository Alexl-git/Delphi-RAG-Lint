unit uLockIo;

{ lock-held-over-io: a line marked HIT carries the finding, every other line none. }

interface

uses
  System.Classes, System.IOUtils, System.SyncObjs, FireDAC.Comp.Client;

type
  { The names are kept in memory and read from a file under the same lock. }
  TNames = class
  private
    FLock: TCriticalSection;
    FText: string;
    FCount: Integer;
    procedure ReadFile;
    procedure ReadThrough;
    procedure LetGoAndRead;
  public
    constructor Create;
    destructor Destroy; override;
    function Count: Integer;
    procedure Load;
    procedure LoadDirect;
    procedure LoadThrough;
    procedure LoadBefore;
    procedure LoadAfter;
    procedure LoadReleased;
    procedure LoadIfThere;
    procedure LoadLater;
    procedure LoadOrTell;
  end;

  { Every use of the lock writes the file: the lock is there for the file. }
  TLogFile = class
  private
    FLock: TCriticalSection;
  public
    procedure Add(const AText: string);
    procedure AddTwice(const AText: string);
  end;

  { The query is shared by all threads: the lock is there for the query. }
  TShared = class
  private
    FLock: TCriticalSection;
    FQuery: TFDQuery;
    FHits: Integer;
  public
    procedure Load;
    procedure Hit;
  end;

  { The rows come from a query of this routine. }
  TRows = class
  private
    FLock: TCriticalSection;
    FHits: Integer;
  public
    procedure Load;
    procedure LoadMemory;
    procedure Hit;
  end;

  { Readers do not wait for readers. }
  TReaders = class
  private
    FLock: TMultiReadExclusiveWriteSynchronizer;
    FCount: Integer;
  public
    procedure Export;
    function Count: Integer;
  end;

  { The other routine searches in a table the index knows nothing about: no proof that it works in memory. }
  TIndexed = class
  private
    FLock: TCriticalSection;
    FTable: TUnknownTable;
    procedure Seek(AKey: Integer);
  public
    procedure Load;
    procedure Find(AKey: Integer);
  end;

  { A writer waits for the reader that exports. }
  TReadersAndWriter = class
  private
    FLock: TMultiReadExclusiveWriteSynchronizer;
    FCount: Integer;
  public
    procedure Export;
    procedure SetCount(ACount: Integer);
  end;

implementation

const
  NAMES_FILE = 'names.txt';

{ ---------- TNames ---------- }

constructor TNames.Create;
begin
  FLock:= TCriticalSection.Create;
  FLock.Enter;
  FText:= TFile.ReadAllText(NAMES_FILE);
  FLock.Leave;
end;

destructor TNames.Destroy;
begin
  FLock.Enter;
  TFile.AppendAllText(NAMES_FILE, FText);
  FLock.Leave;
  FLock.Free;
  inherited Destroy;
end;

function TNames.Count: Integer;
begin
  FLock.Enter;
  try
    Result:= FCount;
  finally
    FLock.Leave;
  end;
end;

procedure TNames.ReadFile;
begin
  FText:= TFile.ReadAllText(NAMES_FILE);
end;

procedure TNames.ReadThrough;
begin
  ReadFile;
end;

procedure TNames.Load;
begin
  FLock.Enter;
  try
    ReadFile;  // HIT
  finally
    FLock.Leave;
  end;
end;

procedure TNames.LoadDirect;
begin
  FLock.Enter;
  try
    FText:= TFile.ReadAllText(NAMES_FILE);  // HIT
  finally
    FLock.Leave;
  end;
end;

procedure TNames.LoadThrough;
var
  Lines: TStringList;
begin
  FLock.Enter;
  try
    Lines:= TStringList.Create;
    Lines.LoadFromFile(NAMES_FILE);  // HIT
    Lines.Free;
  finally
    FLock.Leave;
  end;
end;

{ The file is read first. }
procedure TNames.LoadBefore;
var
  Text: string;
begin
  Text:= TFile.ReadAllText(NAMES_FILE);
  FLock.Enter;
  try
    FText:= Text;
  finally
    FLock.Leave;
  end;
end;

{ The file is written afterwards. }
procedure TNames.LoadAfter;
var
  Text: string;
begin
  FLock.Enter;
  try
    Text:= FText;
  finally
    FLock.Leave;
  end;
  TFile.AppendAllText(NAMES_FILE, Text);
end;

procedure TNames.LetGoAndRead;
begin
  FLock.Leave;
  ReadThrough;
  FLock.Enter;
end;

{ The called routine gives the lock back before it reads. }
procedure TNames.LoadReleased;
begin
  FLock.Enter;
  LetGoAndRead;
  FLock.Leave;
end;

{ A plain test. }
procedure TNames.LoadIfThere;
begin
  FLock.Enter;
  try
    if TFile.Exists(NAMES_FILE) then FCount:= 1;
  finally
    FLock.Leave;
  end;
end;

{ The anonymous method runs later. }
procedure TNames.LoadLater;
begin
  FLock.Enter;
  try
    TThread.Queue(procedure begin ReadFile; end);
  finally
    FLock.Leave;
  end;
end;

{ Only after an error. }
procedure TNames.LoadOrTell;
begin
  FLock.Enter;
  try
    try
      Inc(FCount);
    except
      TFile.AppendAllText('errors.txt', FText);
    end;
  finally
    FLock.Leave;
  end;
end;

{ ---------- TLogFile ---------- }

procedure TLogFile.Add(const AText: string);
begin
  FLock.Enter;
  try
    TFile.AppendAllText('app.log', AText);
  finally
    FLock.Leave;
  end;
end;

procedure TLogFile.AddTwice(const AText: string);
begin
  FLock.Enter;
  try
    TFile.AppendAllText('app.log', AText);
    TFile.AppendAllText('app.log', AText);
  finally
    FLock.Leave;
  end;
end;

{ ---------- TShared ---------- }

procedure TShared.Load;
begin
  FLock.Enter;
  try
    FQuery.Open;
  finally
    FLock.Leave;
  end;
end;

procedure TShared.Hit;
begin
  FLock.Enter;
  try
    Inc(FHits);
  finally
    FLock.Leave;
  end;
end;

{ ---------- TRows ---------- }

procedure TRows.Load;
var
  Query: TFDQuery;
begin
  Query:= TFDQuery.Create;
  FLock.Enter;
  try
    Query.Open;  // HIT
  finally
    FLock.Leave;
  end;
  Query.Free;
end;

procedure TRows.LoadMemory;
var
  Table: TFDMemTable;
begin
  Table:= TFDMemTable.Create;
  FLock.Enter;
  try
    Table.Open;
  finally
    FLock.Leave;
  end;
  Table.Free;
end;

procedure TRows.Hit;
begin
  FLock.Enter;
  try
    Inc(FHits);
  finally
    FLock.Leave;
  end;
end;

{ ---------- TReaders ---------- }

procedure TReaders.Export;
begin
  FLock.BeginRead;
  try
    TFile.AppendAllText('count.txt', 'one');
  finally
    FLock.EndRead;
  end;
end;

function TReaders.Count: Integer;
begin
  FLock.BeginRead;
  try
    Result:= FCount;
  finally
    FLock.EndRead;
  end;
end;

{ ---------- TIndexed ---------- }

procedure TIndexed.Seek(AKey: Integer);
begin
  with FTable do
    if not FindKey([AKey]) then Exit;
end;

procedure TIndexed.Load;
begin
  FLock.Enter;
  try
    TFile.ReadAllText('index.txt');
  finally
    FLock.Leave;
  end;
end;

procedure TIndexed.Find(AKey: Integer);
begin
  FLock.Enter;
  try
    Seek(AKey);
  finally
    FLock.Leave;
  end;
end;

{ ---------- TReadersAndWriter ---------- }

procedure TReadersAndWriter.Export;
begin
  FLock.BeginRead;
  try
    TFile.AppendAllText('count.txt', 'one');  // HIT
  finally
    FLock.EndRead;
  end;
end;

procedure TReadersAndWriter.SetCount(ACount: Integer);
begin
  FLock.BeginWrite;
  try
    FCount:= ACount;
  finally
    FLock.EndWrite;
  end;
end;

end.
