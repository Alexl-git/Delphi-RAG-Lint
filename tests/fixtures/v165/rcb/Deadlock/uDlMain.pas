unit uDlMain;

{ v165 RC-B fixture: form side of waitfor-synchronize-deadlock. A line marked FIRE must report, every other line stays silent. }

interface

uses
  Winapi.Windows, System.Classes, System.SyncObjs, Vcl.Forms, uDlWorker;

type
  TfrmDlMain = class(TForm)
    procedure FormDestroy(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure WaitOnly;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  private
    FWorker: TDlWorker;
    FWorker2: TDlWorker;
    FQueued: TDlQueueWorker;
    FSelfFree: TDlSelfFree;
  end;

  TDlHelper = class
  private
    FWorker: TDlWorker;
  public
    procedure Stop;
  end;

implementation

{$R *.dfm}

constructor TfrmDlMain.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  GDlLock:= TCriticalSection.Create;
  FWorker:= TDlWorker.Create(False);
  FWorker2:= TDlWorker.Create(False);
  FQueued:= TDlQueueWorker.Create(False);
  FSelfFree:= TDlSelfFree.Create;
  TDlWaiter.Create(False);
end;

destructor TfrmDlMain.Destroy;
begin
  GDlLock.Enter;
  GDlLock.Leave;
  WaitForSingleObject(FWorker.Handle, 5000);
  WaitForSingleObject(FQueued.Handle, INFINITE);
  WaitForSingleObject(FWorker.Handle, INFINITE); // FIRE waitfor-synchronize-deadlock
  inherited Destroy;
end;

procedure TfrmDlMain.FormDestroy(Sender: TObject);
begin
  FWorker.Free;
  FreeAndNil(FWorker2);
  FQueued.Free;
  FSelfFree.Free;
end;

procedure TfrmDlMain.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  FWorker.Terminate;
  FWorker.WaitFor;
end;

procedure TfrmDlMain.WaitOnly;
begin
  FWorker.WaitFor;
end;

procedure TDlHelper.Stop;
begin
  FWorker.WaitFor;
  FWorker.Free;
end;

end.