unit uFxQuitPlain;

{ quit-from-thread: the same call with no review marker (positive control). }

interface

uses
  Winapi.Windows;

type
  TFxExiter = class(TThread)
  protected
    procedure Execute; override;
  end;

implementation

procedure TFxExiter.Execute;
begin
  ExitProcess(2);  // TRIGGER-QF-EXIT
end;

end.
