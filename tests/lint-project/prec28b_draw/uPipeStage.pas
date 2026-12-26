unit uPipeStage;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  Vcl.Forms, Winapi.Windows;

type
  IOmniQueue = interface end;

procedure Stage(const AInput: IOmniQueue);
procedure WaitABit;

implementation

{ silent: a stage of a pipeline runs in the background }
procedure Stage(const AInput: IOmniQueue);
begin
  Sleep(100);
end;

procedure WaitABit;
begin
  Sleep(100);  // HIT
end;

end.
