// di-impl-not-implementing: 1
unit Main;

{ TPdfPrinter of Types does not implement IPrinter; that of the stranger does. }

interface

procedure Register;

implementation

uses
  Spring.Container,
  Types;

procedure Register;
begin
  GlobalContainer.RegisterType<TPdfPrinter>.Implements<IPrinter>;
  GlobalContainer.Build;
end;

end.
