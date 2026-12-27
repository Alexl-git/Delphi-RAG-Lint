unit uPriv;

interface

uses
  System.Classes;

type
  TThing = class(TInterfacedObject, IInterface)
  private
    procedure Orphan; // HIT unused-private-member
  end;

  TData = class
  private
    FHidden: Integer; // HIT unused-private-member
  public
    Count: Integer;
  end;

procedure Show(AItem: TObject);

implementation

procedure TThing.Orphan;
begin
  Writeln('never');
end;

procedure Show(AItem: TObject);
begin
  Writeln(TData(AItem).Count);
  AItem := TData.Create;
  AItem.Free;
end;

end.
