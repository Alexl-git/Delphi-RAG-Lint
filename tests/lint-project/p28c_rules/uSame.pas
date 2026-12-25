unit uSame;

interface

type
  TPicture = class
  public
    function Equals(pOther: TPicture): Boolean; reintroduce; overload; virtual;
  end;

  TIcon = class(TPicture)
  public
    function Equals(pOther: TPicture): Boolean; override;
  end;

  TKey = class
  public
    function Equals(pOther: TObject): Boolean; override; // HIT
  end;

implementation

function TPicture.Equals(pOther: TPicture): Boolean;
begin
  Result := pOther = Self;
end;

function TIcon.Equals(pOther: TPicture): Boolean;
begin
  Result := pOther is TIcon;
end;

function TKey.Equals(pOther: TObject): Boolean;
begin
  Result := pOther is TKey;
end;

end.
