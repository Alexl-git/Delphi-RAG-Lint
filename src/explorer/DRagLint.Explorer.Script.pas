unit DRagLint.Explorer.Script;

{ drag-lint 2.0 -- Project Explorer: the script of the page, as text.

  FRAME VERSION: empty. Still to fill: the views, search, keys and the choice of editor (design section 5). }

interface

/// <summary>The script that makes the page clickable.</summary>
/// <returns>7-bit JavaScript without a script element around it and without '&lt;/script'; '' leaves the element out.</returns>
/// <remarks>It reads the JSON of the element with id 'explorer-data' (DRagLint.Explorer.Html.ExplorerJson), fetches nothing and writes
/// every text with textContent.</remarks>
function ExplorerScript: string;

implementation

function ExplorerScript: string;
begin
  Result:= '';
end;

end.
