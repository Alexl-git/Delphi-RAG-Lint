unit USvc;

interface

uses
  Vcl.SvcMgr, UWork;

type
  TMySvc = class(TService)
  private
    FWorker: IWorker;
    FPlain: TPlain;
    FDeep: TDeep;
  public
    procedure DoWork;
    procedure DoHello;
    procedure DoDeep;
    procedure DoDirect;
  end;

implementation

uses
  Vcl.Dialogs;

procedure TMySvc.DoWork;
begin
  FWorker.Work;  // REACH ui-call-reachable-in-console-or-service
end;

procedure TMySvc.DoHello;
begin
  FPlain.Hello;  // HOST ui-call-in-console-or-service
end;

procedure TMySvc.DoDeep;
begin
  FDeep.D1;  // REACH ui-call-reachable-in-console-or-service
end;

procedure TMySvc.DoDirect;
begin
  ShowMessage('direct');  // DIRECT ui-call-in-console-or-service
end;

end.
