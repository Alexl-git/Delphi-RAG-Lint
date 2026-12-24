unit USvcMain;

interface

uses
  Vcl.SvcMgr, UShared;

type
  TMySvc = class(TService)
    procedure ServiceExecute(Sender: TService);
  end;

  TPlainWorker = class
    procedure Work;
  end;

implementation

procedure TMySvc.ServiceExecute(Sender: TService);
begin
  AskUser;  // FIRE service method -> UShared.AskUser -> ShowMessage
end;

procedure TPlainWorker.Work;
begin
  GuiOnly;  // QUIET not a service method, and no entry point reaches it
end;

end.