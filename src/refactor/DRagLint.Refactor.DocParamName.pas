unit DRagLint.Refactor.DocParamName;

/// <summary>Finds the name of a parameter in the documentation comment above a routine.</summary>

interface

uses
  System.Types;

/// <summary>The places of a parameter name in the `///` block above a heading: `param name=".."` and `paramref name=".."`.</summary>
/// <param name="ALines">The lines of the unit.</param>
/// <param name="AHeadingLine">1-based line the heading starts on.</param>
/// <param name="AName">The name of the parameter, without `&amp;`.</param>
/// <returns>One point for each place: Y is the 1-based line, X the 1-based column of the name.</returns>
/// <remarks>The block must stand directly above the heading; lines with only an attribute or a
/// `{$REGION}` / `{$ENDREGION}` may stand between them. The name is found
/// without regard to case, as the compiler reads it.</remarks>
function DocParamPlaces(const ALines: TArray<string>; AHeadingLine: Integer; const AName: string): TArray<TPoint>;

implementation

uses
  System.SysUtils,
  System.Math,
  System.RegularExpressions,
  DRagLint.Core.DelphiName;

const
  BETWEEN_RE = '^\s*(\[.*\]|\{\$(END)?REGION\b[^}]*\})\s*$';

function DocParamPlaces(const ALines: TArray<string>; AHeadingLine: Integer; const AName: string): TArray<TPoint>;
begin
  Result:= nil;
  var L: Integer:= AHeadingLine - 1;
  while InRange(L, 1, Length(ALines)) and TNameRegEx.IsMatch(ALines[L - 1], BETWEEN_RE, [roIgnoreCase]) do Dec(L);
  while InRange(L, 1, Length(ALines)) and ALines[L - 1].TrimLeft.StartsWith('///') do
  begin
    for var Hit: TMatch in TNameRegEx.Matches(ALines[L - 1], '<param(?:ref)?\s+name\s*=\s*["'']\s*(' + TNameRegEx.Escape(AName) + ')\s*["'']', [roIgnoreCase]) do
      Result:= Result + [TPoint.Create(Hit.Groups[1].Index, L)];
    Dec(L);
  end;
end;

end.
