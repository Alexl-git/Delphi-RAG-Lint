unit uFxQuitMarked;

{ quit-from-thread: a reviewed `dl:ok halt-in-library` ExitProcess in a watcher thread. }

interface

uses
  Winapi.Windows;

type
  TFxWatcher = class(TThread)
  protected
    procedure Execute; override;
  end;

implementation

procedure TFxWatcher.Execute;
begin
  ExitProcess(2);  // dl:ok halt-in-library -- REVIEWED: the watcher ends a hung process on purpose
end;

end.
