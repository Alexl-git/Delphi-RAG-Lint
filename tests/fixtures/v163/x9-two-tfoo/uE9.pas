unit uE9;

interface

type
  TBar = class(TObject)
  end;

procedure DoOne(const X: TBar); overload;
procedure DoOne(const X: Integer); overload;
procedure CallOne;
procedure CallUntyped(const P);

implementation

procedure DoOne(const X: TBar);
begin
end;

procedure DoOne(const X: Integer);
begin
end;

procedure CallOne;
var
  B: TBar;
begin
  B := nil;
  DoOne(B);
end;

procedure CallUntyped(const P);
begin
  DoOne(TBar(P));
end;

end.
