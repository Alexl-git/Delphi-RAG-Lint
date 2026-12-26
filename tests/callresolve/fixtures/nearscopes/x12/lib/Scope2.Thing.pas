unit Scope2.Thing;

interface

type
  TThing = class
    function One: string;
  end;

  TRec = record
    function Two: string;
  end;

function Free1: string;

implementation

function TThing.One: string;
begin
  Result:= 'Scope2.Thing.TThing.One';
end;

function TRec.Two: string;
begin
  Result:= 'Scope2.Thing.TRec.Two';
end;

function Free1: string;
begin
  Result:= 'Scope2.Thing.Free1';
end;

end.
