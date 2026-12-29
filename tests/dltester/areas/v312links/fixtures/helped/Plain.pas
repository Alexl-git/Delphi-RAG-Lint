unit Plain;
interface
type
  TBox = record
    A: Integer;
    procedure Show(const S: string);
    class function Make(N: Integer): TBox; static;
  end;
implementation
procedure TBox.Show(const S: string); begin Writeln(S, ' own') end;
class function TBox.Make(N: Integer): TBox; begin Writeln('make own') end;
end.
