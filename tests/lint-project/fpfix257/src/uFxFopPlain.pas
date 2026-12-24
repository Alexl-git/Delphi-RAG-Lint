unit uFxFopPlain;

{ free-of-parameter: UsePart frees a parameter it was only lent (positive control). }

interface

procedure UsePart(APart: TObject);

implementation

procedure UsePart(APart: TObject);
begin
  APart.Free;
end;

end.
