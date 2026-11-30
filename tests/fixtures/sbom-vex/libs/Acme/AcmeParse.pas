unit AcmeParse;

{ Fixture: the "vulnerable" library. ParseSafe calls Inner; ParseUnsafe is called only by AcmeUnused (a
  library unit outside the closure); Recurse calls only itself; OnLoaded is published (RTTI-reachable). }

interface

type
  TParser = class
  public
    procedure Load(const pText: string);
    procedure Dump;
  published
    procedure OnLoaded(Sender: TObject);
  end;

procedure ParseSafe(const pText: string);
procedure ParseUnsafe(const pText: string);
procedure Recurse(pDepth: Integer);

implementation

procedure Inner(const pText: string);
begin
end;

procedure ParseSafe(const pText: string);
begin
  Inner(pText);
end;

procedure ParseUnsafe(const pText: string);
begin
end;

procedure Recurse(pDepth: Integer);
begin
  if pDepth > 0 then
    Recurse(pDepth - 1);
end;

procedure TParser.Load(const pText: string);
begin
end;

procedure TParser.Dump;
begin
end;

procedure TParser.OnLoaded(Sender: TObject);
begin
end;

end.
