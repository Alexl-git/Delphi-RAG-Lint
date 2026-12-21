unit XLib;

interface

uses
  XBase, XHelp;

type
  TXRec = record
    V: Integer;
  end;

  TXFoo = class(TXBase)
  private
    FHelp: TXHelp;
  public
    constructor Create;
    destructor Destroy; override;
    function Calc(N: Integer): Integer;
  end;

implementation

constructor TXFoo.Create;
begin
  inherited Create;
  FHelp := TXHelp.Create;
end;

destructor TXFoo.Destroy;
begin
  FHelp.Free;
  inherited Destroy;
end;

function TXFoo.Calc(N: Integer): Integer;
var
  R: TXRec;
begin
  R.V := N;
  Result := R.V + 1;
end;

end.