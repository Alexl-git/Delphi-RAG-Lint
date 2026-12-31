unit uWorker;

{ A thread class that other units create. It frees itself. }

interface

uses
  System.Classes;

type
  TWorker = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

  TWorkerChild = class(TWorker)
  end;

  TPlainWorker = class(TThread)
  protected
    procedure Execute; override;
  end;

implementation

constructor TWorker.Create;
begin
  inherited Create(False);
  FreeOnTerminate:= True;
end;

procedure TWorker.Execute;
begin
end;

procedure TPlainWorker.Execute;
begin
end;

end.
