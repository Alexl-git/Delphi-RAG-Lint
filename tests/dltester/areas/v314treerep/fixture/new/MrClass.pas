unit MrClass;

interface

uses
  LibA;

type
  TMine = class(TStone)
  public
    procedure Polish;
    procedure Buff; override;
    procedure Run;
  end;

  TBox = class
  public
    function Pick(pValue: Integer): Integer;
    procedure Show;
  end;

procedure Go(pMine: TMine);

implementation

procedure TMine.Polish;
begin
end;

procedure TMine.Buff;
begin
end;

function TBox.Pick(pValue: Integer): Integer;
begin
  Result:= pValue;
end;

procedure TMine.Run;
begin
  Polish; // new_member_bare
end;

procedure TBox.Show;
begin
  Pick(1); // new_member_function
end;

procedure Go(pMine: TMine);
begin
  pMine.Polish; // new_member
  pMine.Buff; // override_member
end;

end.
