unit UseCopy;

interface

uses
  Lib.Cond;

type
  TRow = class
    procedure Show;
  end;
  TRows = TCondList<TRow>;

procedure Go(ARows: TRows; AOther: TCondList<TRow>);

implementation

procedure TRow.Show;
begin
end;

procedure Go(ARows: TRows; AOther: TCondList<TRow>);
begin
  ARows.Free;
  AOther.Free;
  ARows.Add(nil);
end;

end.
