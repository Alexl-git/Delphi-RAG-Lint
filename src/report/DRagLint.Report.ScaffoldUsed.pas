unit DRagLint.Report.ScaffoldUsed;

{ drag-lint 2.11: the starting text of a conversion book that names only the properties a project really uses. }

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Report.ComponentCode,
  DRagLint.Report.Components;

/// <summary>Writes the rules of one conversion for the properties that the forms and the code of a project use.</summary>
/// <param name="pStores">Open indexes; one of them holds the target class. Not owned.</param>
/// <param name="pFrom">The qualified name of the source class.</param>
/// <param name="pTo">The qualified name of the target class.</param>
/// <param name="pForms">The components of the form files.</param>
/// <param name="pCode">The code side; may be empty.</param>
/// <param name="pDepth">How deep the target class is searched for a property of another name.</param>
/// <returns>The lines behind the `#convert` line: a `#link` for a property the target has too, a `#link P <- ???` with a note where the types
/// or the parameters differ, a note with candidates or DROPPED where it has none. Nil when no index holds the target.</returns>
/// <remarks>Reads the indexes only.</remarks>
function UsedScaffoldLines(const pStores: TArray<ISymbolStore>; const pFrom, pTo: string; const pForms: TComponentForms; const pCode: TComponentCode;
  pDepth: Integer): TArray<string>;

implementation

uses
  System.SysUtils
, DRagLint.Convert.PropCache
, DRagLint.Convert.PropTree
, DRagLint.Report.ComponentFit
  ;

function LastPart(const pName: string): string;
begin
  Result:= pName.Substring(pName.LastIndexOf('.') + 1);
end;

{ The published properties of the target; a component it only refers to is not walked into. }
function TargetNodes(const pStores: TArray<ISymbolStore>; const pTo: string; pDepth: Integer): TArray<TPropNode>;
begin
  Result:= nil;
  var Options:= Default(TPropTreeOptions);
  Options.Depth:= pDepth;
  Options.ToPersistent:= True;
  Options.TreatRefsAsLeaves:= True;
  Options.SkipRuntimeHops:= True;
  for var Store in pStores do
  begin
    var Tree:= BuildPropTree(Store, pTo, Options);
    if Tree.RootType = '' then
      Continue;
    for var Node in Tree.Nodes do
      if Node.IsWritable and SameText(Node.Visibility.Trim, 'published') and not SameText(Node.MemberKind.Trim, 'field') then
        Result:= Result + [Node];
    Exit;
  end;
end;

{ Paths with the same last name and type. }
function Counterparts(const pNodes: TArray<TPropNode>; const pRow: TFitRow): TArray<string>;
begin
  Result:= nil;
  for var Node in pNodes do
    if SameText(LastPart(Node.Path), LastPart(pRow.Path)) and SameText(LastPart(Node.TypeName), LastPart(pRow.SourceType)) then
      Result:= Result + [Node.Path];
end;

function UsedScaffoldLines(const pStores: TArray<ISymbolStore>; const pFrom, pTo: string; const pForms: TComponentForms; const pCode: TComponentCode;
  pDepth: Integer): TArray<string>;
begin
  Result:= nil;
  var Fits:= CheckComponentFit(pStores, pTo, [pFrom], pForms, pCode);
  if Length(Fits) = 0 then
    Exit;
  var Fit:= Fits[0];
  Result:= [Format('#note scaffold: only what the project uses -- %d component(s) in form files, %d used properties and events', [Fit.Components, Length(Fit.Rows)])];
  var Nodes: TArray<TPropNode>:= nil;
  var Searched:= False;
  for var Row in Fit.Rows do
  begin
    var Used:= Format('used in %d component(s), %d place(s) in code', [Row.Components, Row.CodePlaces]);
    var Open:= Format('#link %s <- ???', [Row.Path]);
    case Row.Status of
      fsFits: Result:= Result + [Format('#link %0:s <- %0:s', [Row.Path])];
      fsOtherType, fsOtherEvent: Result:= Result + [Open, Format('#note CHECK %s: %s (%s)', [Row.Path, Row.Detail, Used])];
      fsOwnStream: Result:= Result + [Format('#note CHECK %s: the class writes it itself (%s)', [Row.Path, Used])];
    else
      if not Searched then
        Nodes:= TargetNodes(pStores, pTo, pDepth);
      Searched:= True;
      var Others:= if Row.SourceType = '' then nil else Counterparts(Nodes, Row);
      if Length(Others) = 1 then
        Result:= Result + [Format('#link %s <- %s', [Others[0], Row.Path])]
      else if Length(Others) > 1 then
        Result:= Result + [Format('#note CHECK %s (%s), candidates: %s', [Row.Path, Used, string.Join(', ', Others)])]
      else
        Result:= Result + [Format('#note DROPPED %s (%s; %s)', [Row.Path, if Row.Status = fsNotPublished then 'not published in T' else 'no T target', Used])];
    end;
  end;
end;

end.