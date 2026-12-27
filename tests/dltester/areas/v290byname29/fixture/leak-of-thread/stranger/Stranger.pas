unit Stranger;

interface

uses
  System.Classes;

type
  TWorker = class(TThread)
  public
    constructor Create;
  end;

implementation

constructor TWorker.Create;
begin
  inherited Create(True);
  FreeOnTerminate:= True;
end;

end.
