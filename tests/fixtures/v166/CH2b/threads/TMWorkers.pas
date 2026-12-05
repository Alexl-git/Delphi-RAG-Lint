unit TMWorkers;

interface

uses
  System.Classes, System.Threading, Spring.Container, TMShared;

type
  TBaseWorker = class(TThread)
  protected
    procedure Execute; override;
  end;

  TReportWorker = class(TBaseWorker)
  protected
    procedure Execute; override;
  private
    procedure Report;
  end;

  TQuietWorker = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure StartBackground;
procedure SafeStatus(const pText: string);
procedure OnMainThread;

implementation

procedure TBaseWorker.Execute;
begin
  CountUp;
  GlobalContainer.Resolve<ICache>.Put('k');
end;

procedure TReportWorker.Report;
begin
  ShowStatus('done');
end;

procedure TReportWorker.Execute;
begin
  GLastError:= '';
  CountUp;
  ShowStatus('busy');
  Synchronize(Report);
end;

procedure SafeStatus(const pText: string);
begin
  TThread.Queue(nil,
    procedure
    begin
      ShowStatus(pText);
    end);
end;

procedure TQuietWorker.Execute;
begin
  SafeStatus('quiet');
end;

procedure StartBackground;
begin
  TTask.Run(
    procedure
    begin
      GlobalContainer.Resolve<ILog>.Write('x');
    end);
  GLastError:= 'started';
end;

procedure OnMainThread;
begin
  ShowStatus('main');
  Inc(GCounter);
end;

end.
