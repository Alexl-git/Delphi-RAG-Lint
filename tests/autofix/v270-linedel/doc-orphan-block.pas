unit Fixture;

interface

/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: nobody</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
/// <summary>The one that stays.</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: Fixture.Run (Fixture.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure A(X: Integer);

/// <remarks>
/// A note by hand.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: nobody</para>
/// <!-- drag-lint:auto END -->
/// </remarks>

{$IFNDEF ALT}
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: nobody</para>
/// <!-- drag-lint:auto END -->

{$ENDIF}
procedure Run;

implementation

procedure A(X: Integer);
begin
  Writeln('a ', X);
end;

procedure Run;
begin
  A(1);
end;

end.
