unit Fixture;

{ A helper for TObject: every class has its Free. }

interface

procedure Run;

implementation

type
  TAnyHelper = class helper for TObject
    procedure Free;
  end;

  TThing = class
    Name: string;
  end;

procedure TAnyHelper.Free;
begin
  Writeln('any helper, nil: ', Self = nil);
end;

procedure KeepHelperOfTObject(A: TThing);
begin
  if Assigned(A) then A.Free;
end;

procedure KeepTObjectItself(A: TObject);
begin
  if Assigned(A) then A.Free;
end;

procedure Run;
begin
  KeepHelperOfTObject(nil);
  KeepTObjectItself(nil);
end;

end.