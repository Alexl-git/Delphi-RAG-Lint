unit uSrChild;

{ STORE-REQ fixture (1.69) R3: a bare write of a field INHERITED from a class of another unit
  (uSrHost.TSrKindBase.FKind). data_flows labels it dst_kind 'write' (the per-file extractor cannot
  see the ancestor's fields), `Self.FKind:=` 'field'; refs binds both writes to the field. }

interface

uses
  uSrHost;

type
  TSrKindChild = class(TSrKindBase)
  public
    procedure Setup;
  end;

implementation

procedure TSrKindChild.Setup;
begin
  FKind:= TSrKindChild;
  Self.FKind:= TSrKindChild;
end;

end.