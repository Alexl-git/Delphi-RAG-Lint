unit uSleeps;

{ sleep-in-vcl: an anonymous method runs where its caller wants (PREC28-B). }

interface

uses
  Vcl.Forms;

procedure RunAll;

implementation

uses
  System.Threading, Winapi.Windows;

procedure RunAll;
begin
  TTask.Run(
    procedure
    begin
      Sleep(500);
    end);
  Sleep(200); // HIT
end;

end.
