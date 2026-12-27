// self-as-interface-in-constructor: 1
unit Main;

{ enlist of Types takes an interface, enlist of the stranger an object }

interface

uses
  Types;

type
  TView = class(TInterfacedObject, INote)
  public
    procedure AfterConstruction; override;
  end;

implementation

procedure TView.AfterConstruction;
begin
  inherited AfterConstruction;
  enlist(Self);
end;

end.
