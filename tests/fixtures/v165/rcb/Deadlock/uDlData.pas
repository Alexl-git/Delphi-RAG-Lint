unit uDlData;

{ v165 RC-B fixture: data-module side of waitfor-synchronize-deadlock. A line marked FIRE must report, every other line stays silent. }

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
  FWorker.WaitFor; // FIRE waitfor-synchronize-deadlock
  FQueued.WaitFor;
  FWorker.Destroy; // FIRE waitfor-synchronize-deadlock
end;

end.