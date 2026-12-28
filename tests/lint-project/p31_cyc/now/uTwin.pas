unit uTwin;

{ interface-reference-cycle: the project holds two copies of this unit; a class and its older copy are one class. }

interface

type
  IComparer = interface
    ['{5E0C3D0E-0B0C-4F0B-9C2B-3D5E0C1A2B01}']
    function Same(A, B: Integer): Boolean;
  end;

  TTree = class(TInterfacedObject, IComparer) // OK interface-reference-cycle
  private
    FComparer: IComparer;
  public
    constructor Create(const AComparer: IComparer);
    function Same(A, B: Integer): Boolean;
  end;

implementation

constructor TTree.Create(const AComparer: IComparer);
begin
  inherited Create;
  FComparer := AComparer;
end;

function TTree.Same(A, B: Integer): Boolean;
begin
  Result := FComparer.Same(A, B);
end;

end.