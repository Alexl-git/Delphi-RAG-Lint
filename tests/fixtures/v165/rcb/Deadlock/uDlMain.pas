unit uDlMain;

{ v165 RC-B fixture: form side of waitfor-synchronize-deadlock. A line marked FIRE must report, every other line stays silent. }

interface

uses
  System.Classes, Vcl.Forms, uDlWorker;

type
  TfrmDlMain = class(TForm)
    procedure FormDestroy(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure WaitOnly;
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

procedure TfrmDlMain.FormDestroy(Sender: TObject);
begin
  FWorker.Free; // FIRE waitfor-synchronize-deadlock
  FreeAndNil(FWorker2); // FIRE waitfor-synchronize-deadlock
  FQueued.Free;
  FSelfFree.Free;
end;

procedure TfrmDlMain.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  FWorker.Terminate;
  FWorker.WaitFor; // FIRE waitfor-synchronize-deadlock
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