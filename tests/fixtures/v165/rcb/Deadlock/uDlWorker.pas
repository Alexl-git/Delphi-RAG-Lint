unit uDlWorker;

{ v165 RC-B fixture: worker threads for waitfor-synchronize-deadlock. }

interface

uses
  System.Classes;

type
  TDlWorker = class(TThread)
  private
    FStep: Integer;
    procedure UpdateUI;
    procedure DoStep;
  protected
    procedure Execute; override;
  end;

  TDlQueueWorker = class(TThread)
  private
    FStep: Integer;
    procedure UpdateUI;
  protected
    procedure Execute; override;
  end;

  TDlSelfFree = class(TThread)
  private
    FStep: Integer;
    procedure UpdateUI;
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

implementation

procedure TDlWorker.UpdateUI;
begin
  FStep:= 0;
end;

procedure TDlWorker.DoStep;
begin
  Inc(FStep);
  Synchronize(UpdateUI);
end;

procedure TDlWorker.Execute;
begin
  while not Terminated do
    DoStep;
end;

procedure TDlQueueWorker.UpdateUI;
begin
  FStep:= 0;
end;

procedure TDlQueueWorker.Execute;
begin
  while not Terminated do
    Queue(UpdateUI);
end;

constructor TDlSelfFree.Create;
begin
  inherited Create(True);
  FreeOnTerminate:= True;
end;

procedure TDlSelfFree.UpdateUI;
begin
  FStep:= 0;
end;

procedure TDlSelfFree.Execute;
begin
  Synchronize(UpdateUI);
end;

end.