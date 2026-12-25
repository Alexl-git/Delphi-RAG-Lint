unit uWorker;

interface

uses
  Classes;

type
  TWorker = class(TThread)
  private
    procedure UpdateView;
    procedure UpdateLater;
  protected
    procedure Execute; override;
  public
    destructor Destroy; override;
  end;

  { Starts itself. }
  TOwnWorker = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create(const AName: string);
  end;

  { Waits for Resume. }
  TLazyWorker = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create(const AName: string);
  end;

implementation

uses
  uLog;

destructor TWorker.Destroy;
begin
  LogLine('worker gone');
  inherited Destroy;
end;

procedure TWorker.Execute;
begin
  Synchronize(UpdateView);
  Queue(UpdateLater);
end;

procedure TWorker.UpdateView;
begin
  LogLine('view');
end;

procedure TWorker.UpdateLater;
begin
  LogLine('later');
end;

constructor TOwnWorker.Create(const AName: string);
begin
  inherited Create(False);
end;

procedure TOwnWorker.Execute;
begin
  LogLine('own');
end;

constructor TLazyWorker.Create(const AName: string);
begin
  inherited Create(True);
end;

procedure TLazyWorker.Execute;
begin
  LogLine('lazy');
end;

end.
