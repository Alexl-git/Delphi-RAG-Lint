unit uDlData;

{ v165 RC-B fixture: data-module side of waitfor-synchronize-deadlock. All lines stay silent: TThread.WaitFor on the main thread
  serves Synchronize, and Free calls WaitFor. }

interface

uses
  System.Classes, uDlWorker;

type
  TdmDlData = class(TDataModule)
  private
    FWorker: TDlWorker;
    FQueued: TDlQueueWorker;
  public
    procedure StopAll;
  end;

implementation

procedure TdmDlData.StopAll;
begin
  FWorker.WaitFor;
  FQueued.WaitFor;
  FWorker.Destroy;
end;

end.