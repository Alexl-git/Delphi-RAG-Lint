unit NLib;

interface

type
  EBoom = class
  public
    class procedure RaiseOuter(ABoom: EBoom); static; noreturn;
    class procedure FailPlain; static;
    procedure FailVirtual; virtual;
    class procedure Note; static;
  end;

implementation

class procedure EBoom.RaiseOuter(ABoom: EBoom);
begin
  raise ABoom;
end;

class procedure EBoom.FailPlain;
begin
  raise EBoom.Create;
end;

procedure EBoom.FailVirtual;
begin
  raise EBoom.Create;
end;

class procedure EBoom.Note;
begin
end;

end.
