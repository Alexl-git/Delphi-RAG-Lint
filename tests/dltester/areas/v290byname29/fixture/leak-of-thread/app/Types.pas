unit Types;

interface

uses
  System.Classes;

type
  TWorker = class(TThread)
  protected
    procedure Execute; override;
  end;

implementation

procedure TWorker.Execute;
begin
end;

end.
