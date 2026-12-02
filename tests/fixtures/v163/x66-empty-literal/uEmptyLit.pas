unit uEmptyLit;

interface

type
  TQ66 = class(TObject)
  public
    function Locate(const AFields: string; const AValue: Variant; AOpts: Integer): Boolean;
    procedure Open(const ASql: string);
  end;

procedure UseEmpty(Q: TQ66);

implementation

function TQ66.Locate(const AFields: string; const AValue: Variant; AOpts: Integer): Boolean;
begin
  Result := False;
end;

procedure TQ66.Open(const ASql: string);
begin
end;

procedure UseEmpty(Q: TQ66);
begin
  Q.Locate('', 1, 0);
  Q.Open('');
  Q.Open('nonempty');
end;

end.
