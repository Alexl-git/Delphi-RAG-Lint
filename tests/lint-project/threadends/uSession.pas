unit uSession;

{ Taken from DRagLint.PipeMod.ModuleMain (2.14), shortened: the reader is freed only when it ended in time. }

interface

uses
  System.Classes;

type
  TReaderThread = class(TThread)
  protected
    procedure Execute; override;
  end;

  TSession = class
  private
    FThread: TReaderThread;
  public
    procedure Run;
    destructor Destroy; override;
  end;

implementation

uses
  Winapi.Windows;

const
  JOIN_MS = 5000;

procedure TReaderThread.Execute;
begin
end;

procedure TSession.Run;
begin
  FThread := TReaderThread.Create(False); // HIT
end;

destructor TSession.Destroy;
var
  VJoined: Boolean;
begin
  VJoined := True;
  if FThread <> nil then
  begin
    FThread.Terminate;
    if not FThread.Finished then
    begin
      CancelSynchronousIo(FThread.Handle);
      VJoined := WaitForSingleObject(FThread.Handle, JOIN_MS) = WAIT_OBJECT_0;
    end;
    if VJoined then
    begin
      FThread.WaitFor;
      FThread.Free;
    end;
  end;
  inherited Destroy;
end;

end.
