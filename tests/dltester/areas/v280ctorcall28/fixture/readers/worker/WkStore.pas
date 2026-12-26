unit WkStore;

{ user-input-inside-transaction is silent for a routine that runs on a worker thread only. A call the index could not bind
  may be a call from the main thread, also one without parentheses. }

interface

uses
  System.Classes, Vcl.Forms, FireDAC.Comp.Client, WkMissing;

type
  TWkStore = class
  private
    FConn: TFDConnection;
  public
    function OnlyWorker: Integer;
    function AlsoUnbound: Integer;
  end;

  TWkThread = class(TThread)
  private
    FStore: TWkStore;
    FSum: Integer;
  protected
    procedure Execute; override;
  end;

function FromMain(AThing: TMissingThing): Integer;

implementation

function TWkStore.OnlyWorker: Integer;
begin
  Result:= 1;
  FConn.StartTransaction;
  Application.ProcessMessages; // SILENT
  FConn.Commit;
end;

function TWkStore.AlsoUnbound: Integer;
begin
  Result:= 1;
  FConn.StartTransaction;
  Application.ProcessMessages; // HIT
  FConn.Commit;
end;

procedure TWkThread.Execute;
begin
  FSum:= FStore.OnlyWorker + FStore.AlsoUnbound;
end;

function FromMain(AThing: TMissingThing): Integer;
begin
  Result:= AThing.AlsoUnbound;
end;

end.
