// override-changes-default-param: 1
unit Main;

{ Size is 6 in Types and 5 in the stranger }

interface

uses
  Types;

type
  TView = class(TBase)
    procedure Show(ACount: Integer = Size); override;
  end;

implementation

procedure TView.Show(ACount: Integer);
begin
  Writeln(ACount);
end;

end.
