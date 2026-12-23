unit uFxFopFree;

{ free-of-parameter: FreeParts exists to free what it is handed. }

interface

procedure FreeParts(AParts: TObject);

implementation

procedure FreeParts(AParts: TObject);
begin
  AParts.Free;
end;

end.
