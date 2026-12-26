unit uCount;

interface

/// <summary>Counts upwards.</summary>
/// <remarks>
/// <code checked="true">
/// if NextNumber(1) &lt;&gt; 2 then
///   Writeln('odd &amp; wrong');
/// </code>
/// </remarks>
function NextNumber(AValue: Integer): Integer;

implementation

function NextNumber(AValue: Integer): Integer;
begin
  Result := AValue + 1;
end;

end.