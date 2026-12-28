unit DRagLint.Report.GraphPage;

/// <summary>The readable part of `graph --format html`: which unit names what of which other unit, as two tables that
/// can be searched.</summary>
/// <remarks>A picture of all links of a program is no use to a reader; a list that answers "who names this unit" is.
/// The page holds the first MAX_ROWS rows of each table and says what it leaves out; the data block of the page has
/// every link.</remarks>

interface

uses
  System.Classes,
  System.Generics.Collections,
  DRagLint.Core.OutputEncoding;

type
  /// <summary>Collects the links of the unit graph and writes the two tables.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TGraphPage = class
  strict private type
    TUnitCounts = record
      Name: string;
      Names, NamedBy, References: Integer;
    end;
  strict private
    FRows: TStringList;
    FLinkCount: Integer;
    FUnits: TDictionary<string, TUnitCounts>;
    function CountsOf(const pUnit: string): TUnitCounts;
    function SortedUnits: TArray<TUnitCounts>;
    class function LeftOutNote(pAll: Integer; const pWhich: string): string; static;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Adds one link. The order of the calls is the order of the table: the heaviest first.</summary>
    /// <param name="pFrom">The unit that names something.</param>
    /// <param name="pTo">The unit that declares it.</param>
    /// <param name="pReferences">The number of references.</param>
    /// <param name="pCertain">True when a uses clause, an ancestor, a call or a bound handler backs the link; False for a
    /// match by name alone.</param>
    procedure AddLink(const pFrom, pTo: string; pReferences: Integer; pCertain: Boolean);
    /// <summary>The style sheet, the summary, the search field and the tables; no html, head or body tag.</summary>
    /// <param name="pEmit">Receives the HTML row by row: it needs nothing from outside the page.</param>
    procedure WriteBody(const pEmit: TTextEmit);
    /// <summary>The number of links added.</summary>
    property LinkCount: Integer read FLinkCount;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.NetEncoding,
  System.Generics.Defaults;

const
  MAX_ROWS = 1000;
  STYLE =
    '<style>:root{color-scheme:light dark;--line:#d0d7de;--muted:#5b6674;--head:#f0f3f6}' +
    '@media (prefers-color-scheme:dark){:root{--line:#3a424c;--muted:#9aa6b2;--head:#1f262e}}' +
    'body{font:14px/1.45 "Segoe UI",sans-serif;margin:24px;max-width:1200px}p{color:var(--muted)}' +
    'table{border-collapse:collapse;margin:8px 0 28px}th,td{border:1px solid var(--line);padding:3px 10px;text-align:left}' +
    'th{background:var(--head);position:sticky;top:0}td.n{text-align:right;font-variant-numeric:tabular-nums}' +
    '#find{font:inherit;width:320px;max-width:100%;padding:6px 10px}tr.off{display:none}</style>';
  SCRIPT =
    '<script>(function(){var f=document.getElementById("find");f.addEventListener("input",function(){' +
    'var q=f.value.trim().toLowerCase();document.querySelectorAll("tr[data-u]").forEach(function(r){' +
    'r.className=q&&r.getAttribute("data-u").indexOf(q)<0?"off":""})})})();</script>';

constructor TGraphPage.Create;
begin
  inherited Create;
  FRows:= TStringList.Create;
  FUnits:= TDictionary<string, TUnitCounts>.Create;
end;

destructor TGraphPage.Destroy;
begin
  FUnits.Free;
  FRows.Free;
  inherited Destroy;
end;

function Html(const pText: string): string;
begin
  Result:= TNetEncoding.HTML.Encode(pText);
end;

function TGraphPage.CountsOf(const pUnit: string): TUnitCounts;
begin
  if not FUnits.TryGetValue(pUnit, Result) then
  begin
    Result:= Default(TUnitCounts);
    Result.Name:= pUnit;
  end;
end;

procedure TGraphPage.AddLink(const pFrom, pTo: string; pReferences: Integer; pCertain: Boolean);
begin
  Inc(FLinkCount);
  var Source:= CountsOf(pFrom);
  Inc(Source.Names);
  Inc(Source.References, pReferences);
  FUnits.AddOrSetValue(pFrom, Source);
  var Target:= CountsOf(pTo);
  Inc(Target.NamedBy);
  Inc(Target.References, pReferences);
  FUnits.AddOrSetValue(pTo, Target);
  if FLinkCount <= MAX_ROWS then
    FRows.Add(Format('<tr data-u="%s"><td>%s</td><td>%s</td><td class="n">%d</td><td>%s</td></tr>',
      [Html((pFrom + ' ' + pTo).ToLowerInvariant), Html(pFrom), Html(pTo), pReferences, if pCertain then 'certain' else 'by name only']));
end;

function TGraphPage.SortedUnits: TArray<TUnitCounts>;
begin
  Result:= FUnits.Values.ToArray;
  TArray.Sort<TUnitCounts>(Result, TComparer<TUnitCounts>.Construct(
    function(const A, B: TUnitCounts): Integer
    begin
      Result:= CompareValue(B.References, A.References);
      if Result = 0 then
        Result:= CompareText(A.Name, B.Name);
      if Result = 0 then
        Result:= CompareStr(A.Name, B.Name);
    end));
end;

class function TGraphPage.LeftOutNote(pAll: Integer; const pWhich: string): string;
begin
  Result:= if pAll > MAX_ROWS then
    Format('<p><b>%d of %d %s are listed, the ones with the most references.</b> The data block of this page has every link; <code>--name</code> narrows the page.</p>',
      [MAX_ROWS, pAll, pWhich]) else '';
end;

procedure TGraphPage.WriteBody(const pEmit: TTextEmit);
begin
  pEmit(STYLE + sLineBreak);
  pEmit(Format('<h1>drag-lint unit graph</h1><p>%d units, %d links. A link from A to B: the code of A names something that B declares. ' +
      '<b>certain</b>: a uses clause, an ancestor, a call or an event handler backs it. <b>by name only</b>: the names match, nothing else.</p>',
      [FUnits.Count, FLinkCount]) + sLineBreak);
  pEmit('<p><input id="find" type="search" placeholder="part of a unit name" aria-label="Show only rows with this text"></p>' + sLineBreak +
    '<h2>Units</h2>' + LeftOutNote(FUnits.Count, 'units') +
    '<table><thead><tr><th>Unit</th><th>names units</th><th>named by units</th><th>references</th></tr></thead><tbody>' + sLineBreak);
  var All:= SortedUnits;
  for var K:= 0 to Min(High(All), MAX_ROWS - 1) do
    pEmit(Format('<tr data-u="%s"><td>%s</td><td class="n">%d</td><td class="n">%d</td><td class="n">%d</td></tr>',
      [Html(All[K].Name.ToLowerInvariant), Html(All[K].Name), All[K].Names, All[K].NamedBy, All[K].References]) + sLineBreak);
  pEmit('</tbody></table>' + sLineBreak +
    '<h2>Links</h2>' + LeftOutNote(FLinkCount, 'links') +
    '<table><thead><tr><th>From</th><th>To</th><th>references</th><th>how sure</th></tr></thead><tbody>' + sLineBreak);
  for var Row in FRows do
    pEmit(Row + sLineBreak);
  pEmit('</tbody></table>' + sLineBreak + SCRIPT + sLineBreak);
end;

end.
