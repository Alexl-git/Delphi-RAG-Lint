unit uCreateOpen;

interface

type
  TShape = class
  public
    procedure Draw; virtual; abstract;
  end;

  TTree = class
  public type
    TCursor = class
    public
      procedure Step; virtual; abstract;
    end;
  end;

function MakeShape: TShape;

implementation

function MakeShape: TShape;
begin
  Result := TShape.Create; // HIT
end;

end.
