unit Reg;

{ Spring4D registrations in the shape of CLIENT's uClientContainer: the shipped rule di-impl-not-implementing covers the typed-rules
  candidate R10 (no DelphiLSP fact needed: the index types the generic chain). A line ending `// FIRE <rule>` must report it. }

interface

type
  IGreeter = interface
    ['{11111111-2222-3333-4444-555555555555}']
    procedure Greet;
  end;

  TGreeter = class(TInterfacedObject, IGreeter)
  public
    procedure Greet;
  end;

  TLoner = class(TObject)
  end;

procedure RegisterAll;

implementation

procedure TGreeter.Greet;
begin
end;

procedure RegisterAll;
begin
  GlobalContainer.RegisterType<TGreeter>.Implements<IGreeter>.AsSingleton;
  GlobalContainer.RegisterType<TLoner>.Implements<IGreeter>.AsSingleton; // FIRE di-impl-not-implementing
end;

end.