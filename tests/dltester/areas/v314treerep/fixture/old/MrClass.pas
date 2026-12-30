unit MrClass;

interface

uses
  LibA;

type
  TMine = class(TStone)
  public
    procedure Run;
  end;

  TBox = class
  public
    procedure Show;
  end;

procedure Go(pMine: TMine);

implementation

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
