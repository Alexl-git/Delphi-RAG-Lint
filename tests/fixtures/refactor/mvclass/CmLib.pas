unit CmLib;

interface

type
  TCmHelper = class
  public
    function Twice(N: Integer): Integer;
  end;

  TCmBase = class
  public
    function One: Integer;
  end;

  TCmFoo = class(TCmBase)
  private
    FHelper: TCmHelper;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Adds A and B.</summary>
    function AddUp(A, B: Integer): Integer;
  end;

implementation

function TCmHelper.Twice(N: Integer): Integer;
begin
  Result := N * 2;
end;

function TCmBase.One: Integer;
begin
  Result := 1;
end;

constructor TCmFoo.Create;
begin
  inherited Create;
  FHelper := TCmHelper.Create;
end;

destructor TCmFoo.Destroy;
begin
  FHelper.Free;
  inherited Destroy;
end;

function TCmFoo.AddUp(A, B: Integer): Integer;
begin
  Result := A + B;
end;

end.
