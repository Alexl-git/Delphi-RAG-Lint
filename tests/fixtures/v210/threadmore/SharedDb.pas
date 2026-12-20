unit SharedDb;

interface

uses
  System.Classes, System.SyncObjs, System.Threading, Data.DB, FireDAC.Comp.Client, Vcl.Forms;

type
  TMainData = class(TDataModule)
    Conn: TFDConnection;
    Qry: TFDQuery;
  private
    FNote: string;
  public
    procedure Refresh;
    property Note: string read FNote write FNote;
  end;

  TLoader = class(TThread)
  private
    FOwn: TMainData;
    FLock: TCriticalSection;
    procedure Load;
    procedure LoadLocked;
    procedure Show;
  protected
    procedure Execute; override;
  end;

  { builds its own module in the global variable }
  TOwner = class(TThread)
  protected
    procedure Execute; override;
  end;

  TReader = class(TThread)
  protected
    procedure Execute; override;
  end;

var
  MainData: TMainData;
  ThreadData: TMainData;

implementation

procedure TMainData.Refresh;
begin
  MainData.Qry.Open;
  TTask.Run(
    procedure
    begin
      MainData.Qry.Open; // FIRE
    end);
end;

procedure TLoader.Execute;
begin
  var LQuery := TFDQuery.Create(nil);
  try
    LQuery.Connection := MainData.Conn; // FIRE
    LQuery.Open;
  finally
    LQuery.Free;
  end;
  Load;
  LoadLocked;
  Synchronize(Show);
  Synchronize(
    procedure
    begin
      MainData.Qry.Refresh;
    end);
end;

procedure TLoader.Load;
begin
  MainData.Qry.ExecSQL; // FIRE
  MainData.Qry.Close;
  MainData.Conn.Connected := True; // FIRE
  FOwn.Qry.Open;
  MainData.Note := 'x';
end;

procedure TLoader.LoadLocked;
begin
  FLock.Enter;
  try
    MainData.Qry.Open;
  finally
    FLock.Leave;
  end;
end;

procedure TLoader.Show;
begin
  MainData.Qry.First;
end;

procedure TOwner.Execute;
begin
  ThreadData := TMainData.Create(nil);
  ThreadData.Qry.Open;
  ThreadData.Free;
end;

procedure TReader.Execute;
begin
  var LConn := TFDConnection.Create(nil);
  LConn.Params.Assign(MainData.Conn.Params);
  LConn.ConnectionDefName := MainData.Conn.ConnectionDefName;
  if Assigned(MainData.Conn) and (MainData.Qry <> nil) and MainData.Conn.Connected then LConn.Open;
  var MainData := TMainData.Create(nil);
  MainData.Qry.Open;
  MainData.Free;
  LConn.Free;
end;

end.
