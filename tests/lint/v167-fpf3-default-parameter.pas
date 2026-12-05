unit V167FpF3DefaultParameter;

{ FP-F3 (1.67): default-parameter reports only where a default is compiled into callers in OTHER units: a declaration
  in the interface section, outside a private / strict private section. Implementation-only and nested routines, methods
  of implementation-section classes and an implementation that repeats the declared default stay silent (MEASURE-ON:
  15 + 8 NOISE). }

interface

type
  TFoo = class
  private
    procedure Priv(X: Integer = 1);
  strict private
    procedure SPriv(X: Integer = 1);
  protected
    procedure Prot(X: Integer = 1);
  public
    constructor Create(ALogger: TObject = nil);
    procedure Plain(X: Integer);
  end;

  TRec = record
  private
    procedure RPriv(X: Integer = 1);
  public
    procedure RPub(X: Integer = 1);
  end;

procedure Pub(X: Integer = 1);

implementation

type
  TImplOnly = class
    procedure M(X: Integer = 1);
  end;

procedure TImplOnly.M(X: Integer = 1);
begin
end;

procedure Pub(X: Integer = 1);

  procedure Nested(Y: Integer = 2);
  begin
  end;

begin
  Nested;
end;

procedure Local(X: Integer = 1);
begin
end;

end.
