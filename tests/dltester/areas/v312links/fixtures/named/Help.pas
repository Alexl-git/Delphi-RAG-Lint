unit Help;
interface
uses Alias, Plain;
type
  TBoxHelper = record helper for TBox
    procedure Show(const S: string);
    class function Make(N: Integer): TBox; static;
  end;
implementation
procedure TBoxHelper.Show(const S: string); begin Writeln(S, ' helper') end;
class function TBoxHelper.Make(N: Integer): TBox; begin Writeln('make helper') end;
end.
