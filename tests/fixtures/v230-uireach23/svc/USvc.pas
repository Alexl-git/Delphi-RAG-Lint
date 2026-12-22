unit USvc;

interface

uses
  Vcl.SvcMgr, UThreads;

type
  TMySvc = class(TService)
  private
    FThread: TWorkThread;
  public
    procedure StartQuiet;
    procedure StartQuietChild;
    procedure StartUi;
    procedure StartUiChild;
  end;

implementation

procedure TMySvc.StartQuiet;
begin
  FThread:= TQuietThread.Create;  // QUIET constructs a thread that shows no dialog
end;

procedure TMySvc.StartQuietChild;
begin
  FThread:= TQuietChild.Create;  // QUIET its constructor only calls inherited
end;

procedure TMySvc.StartUi;
begin
  FThread:= TUiThread.Create;  // REACH ui-call-reachable-in-console-or-service
end;

procedure TMySvc.StartUiChild;
begin
  FThread:= TUiChild.Create;  // REACH ui-call-reachable-in-console-or-service
end;

end.
