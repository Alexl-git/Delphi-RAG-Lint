unit DLT.T170k.Common;

/// <summary>Shared helper of the t170k twins (TESTCONVK, 1.70): a file-name membership test over a `sql --json` answer.</summary>
/// <remarks>Pure function over rows already read; touches no file, database or process. Category t170k.</remarks>

interface

uses
  DLT.TwinKit;

type
  /// <summary>Helpers of the t170k twins.</summary>
  TT170k = class
  public
    /// <summary>Whether any row of a column ends with a backslash and a file name (case-insensitive), the runners' `-like *\Leaf`.</summary>
    /// <param name="pRows">The rows.</param>
    /// <param name="pCol">The column name.</param>
    /// <param name="pLeaf">The file name.</param>
    /// <returns>True when a row matches.</returns>
    class function HasLeaf(const pRows: TTwinRows; const pCol, pLeaf: string): Boolean;
  end;

implementation

uses
  System.SysUtils;

class function TT170k.HasLeaf(const pRows: TTwinRows; const pCol, pLeaf: string): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to pRows.Count - 1 do
    if pRows.Cell(I, pCol).EndsWith('\' + pLeaf, True) then
      Exit(True);
end;

end.