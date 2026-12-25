unit DRagLint.Core.PascalText;

/// <summary>Comparing pieces of Pascal source the way the compiler reads them.</summary>
/// <remarks>Pure functions, no state, thread-safe.</remarks>

interface

/// <summary>Tells whether two pieces of source are the same Pascal text.</summary>
/// <param name="pLeft">The first piece, as written in the source.</param>
/// <param name="pRight">The second piece.</param>
/// <returns>True when they differ at most in the case of names and keywords.</returns>
/// <remarks>The characters inside string literals must match with case: 'Yes' and 'yes' are different values.</remarks>
function SamePascalText(const pLeft, pRight: string): Boolean;

implementation

uses
  System.SysUtils;

function SamePascalText(const pLeft, pRight: string): Boolean;
begin
  if pLeft = pRight then Exit(True);
  if not SameText(pLeft, pRight) then Exit(False);
  var InLiteral: Boolean:= False;
  for var I: Integer:= 1 to Length(pLeft) do
  begin
    if pLeft[I] = '''' then InLiteral:= not InLiteral;
    if InLiteral and (pLeft[I] <> pRight[I]) then Exit(False);
  end;
  Result:= True;
end;

end.
