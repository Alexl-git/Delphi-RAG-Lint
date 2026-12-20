unit ThreadVarOther;

{ gives the interface threadvar of ThreadVarInit its value on every thread that starts here: that unit's finding would be wrong }

interface

uses
  System.Classes, ThreadVarInit;

type
  TJob = class(TThread)
  protected
    procedure Execute; override;
  end;

implementation

procedure TJob.Execute;
begin
  GShared := 3;
end;

end.
