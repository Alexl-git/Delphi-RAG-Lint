unit AcmeParse;

{ Fixture: the "vulnerable" library. ParseSafe calls Inner; ParseUnsafe is called only by AcmeUnused (a
  library unit outside the closure); Recurse calls only itself; OnLoaded is published (RTTI-reachable).
  REVFIX-161: Render (virtual), Paint (override), Destroy (destructor, reached through Free), GetSize (property
  accessor), TVec.Add (operator), Exec (implements IExec) and WMPing (message) are referenced by NO name in the
  closure, yet each is reachable by dispatch the name scan cannot see: every one must read in_triage. }

interface

type
  IExec = interface
    procedure Exec;
  end;

  TBase = class(TInterfacedObject)
  public
    procedure Paint; virtual;
  end;

  TParser = class(TBase, IExec)
  private
    function GetSize: Integer;
    procedure WMPing(var pMsg); message 1024;
  public
    destructor Destroy; override;
    procedure Load(const pText: string);
    procedure Dump;
    procedure Render; virtual;
    procedure Paint; override;
    procedure Exec;
    property Size: Integer read GetSize;
  published
    procedure OnLoaded(Sender: TObject);
  end;

  TVec = record
    X: Integer;
    class operator Add(const pA, pB: TVec): TVec;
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

procedure TBase.Paint;
begin
end;

function TParser.GetSize: Integer;
begin
  Result:= 0;
end;

procedure TParser.WMPing(var pMsg);
begin
end;

destructor TParser.Destroy;
begin
  inherited;
end;

procedure TParser.Render;
begin
end;

procedure TParser.Paint;
begin
end;

procedure TParser.Exec;
begin
end;

class operator TVec.Add(const pA, pB: TVec): TVec;
begin
  Result.X:= pA.X + pB.X;
end;

end.
