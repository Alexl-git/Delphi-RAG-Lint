// lock-on-unsuitable-object: 1
unit Main;

{ Application is that of the form library; the stranger has a variable of the name. }

interface

uses
  Vcl.Forms;

procedure Work;

implementation

procedure Work;
begin
  TMonitor.Enter(Application);
  try
    Writeln('work');
  finally
    TMonitor.Exit(Application);
  end;
end;

end.
