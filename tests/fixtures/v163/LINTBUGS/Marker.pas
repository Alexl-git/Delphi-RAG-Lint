unit Marker;

interface

type
  TOne = class
    /// <summary>Dead marker on a doc line.</summary>  // dl:ok bare-except -- REVIEWED nothing here to suppress // FIRE review-marker-unused
    procedure One;
    /// TODO tracked elsewhere  // dl:ok todo-comment -- REVIEWED the control: this one IS used
    procedure Two;
    /// <summary>Prose quoting the grammar `// dl:ok bare-except -- why` is not a marker.</summary>
    procedure Three;
  end;

implementation

procedure TOne.One;
begin
end;

procedure TOne.Two;
begin
end;

procedure TOne.Three;
begin
end;

end.
