unit Fixture;

interface

/// <summary>Alone on its line.</summary>
/// <param name="X">The value.</param>
/// <param name="Gone">No longer there.</param>
procedure A(X: Integer);

/// <summary>Two on a line.</summary>
/// <param name="X">The value.</param> <param name="Gone">No longer there.</param>
procedure B(X: Integer);

/// <summary>Over two lines.</summary>
/// <param name="Gone">No longer
/// there.</param>
/// <param name="X">The value.</param>
procedure C(X: Integer);

/// <summary>Over two lines, and more behind it.</summary>
/// <param name="X">The value.</param>
/// <param name="Gone">No longer
/// there.</param> <returns>Nothing.</returns>
procedure D(X: Integer);

/// <summary>Text before it.</summary>
/// <param name="X">The value.</param>
/// <remarks>Kept.</remarks> <param name="Gone">No longer there.</param>
procedure E(X: Integer);

{$IFDEF ALT}
/// <summary>The other branch.</summary>
/// <param name="Gone">There in this branch.</param>
procedure F(Gone: Integer);
{$ELSE}
/// <summary>This branch.</summary>
/// <param name="X">The value.</param>
/// <param name="Gone">No longer there.</param>
procedure F(X: Integer);
{$ENDIF}

procedure Run;

implementation

procedure A(X: Integer);
begin
  Writeln('a ', X);
end;

procedure B(X: Integer);
begin
  Writeln('b ', X);
end;

procedure C(X: Integer);
begin
  Writeln('c ', X);
end;

procedure D(X: Integer);
begin
  Writeln('d ', X);
end;

procedure E(X: Integer);
begin
  Writeln('e ', X);
end;

procedure F({$IFDEF ALT} Gone {$ELSE} X {$ENDIF}: Integer);
begin
  Writeln('f');
end;

procedure Run;
begin
  A(1);
  B(1);
  C(1);
  D(1);
  E(1);
  F(1);
end;

end.
