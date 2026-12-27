unit Plain;
interface
type
  TThing = class
  private
    FSize: Integer;
  public
    constructor Create(ASize: TObject);
    procedure Work;
  end;
implementation
constructor TThing.Create(ASize: TObject);
begin
  FSize:= Ord(ASize = nil);
end;
procedure TThing.Work;
begin
  Inc(FSize);
end;
end.
