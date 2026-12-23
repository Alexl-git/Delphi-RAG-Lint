unit DLT.V240lspstrat24.Strata;

/// <summary>2.4 LSPSTRAT24: the lexical stratifier for the doubtful typefacts sites (hover-proxy measurement). Pure: it reads
/// the source lines of a site and names the SHAPE of the receiver, so a measurement can be restated per stratum.</summary>
/// <remarks>Replaces the heuristic scratch script of LSPS1T (cast / generic / with / plain), which counted 378 of 390 sites:
/// the sidecar keys a fact by (file, line, col), so sites that share a position collapsed into one row and 12 never reached
/// the count. Here the unit of count is the SITE (path, line, col, name), not the fact row. A site whose line or column the
/// source cannot answer, or whose name is not at its column (and is not a synthetic for-in enumerator site), is
/// ssUnknown: the test fails on it rather than counting it as 'plain' (a stratifier that cannot say "I do not know" cannot be
/// trusted). Not thread-safe; no state.</remarks>

interface

type
  /// <summary>The receiver shape of a doubtful site.</summary>
  /// <remarks>Order of precedence in ClassifySite: ssForIn, ssGeneric, ssCast, ssWith, ssExpr, ssPlain; ssUnknown only when the
  /// source cannot place the site.</remarks>
  TSiteStratum = (ssCast, ssGeneric, ssWith, ssForIn, ssExpr, ssPlain, ssUnknown);

  /// <summary>One doubtful site: where the index asks about a member name.</summary>
  TStrataSite = record
    /// <summary>Source file path.</summary>
    Path: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>1-based column of the name.</summary>
    Col : Integer;
    /// <summary>The member name the index could not type.</summary>
    Name: string;
  end;

  /// <summary>Site counts per stratum, indexed by TSiteStratum.</summary>
  TStrataCounts = array[TSiteStratum] of Integer;

/// <summary>The stratum name used in the tables and in the test messages.</summary>
function StratumName(pStratum: TSiteStratum): string;

/// <summary>Names the receiver shape of one site.</summary>
/// <param name="pLines">The source file, one entry per line.</param>
/// <param name="pLine">1-based line of the site.</param>
/// <param name="pCol">1-based column of the site's name.</param>
/// <param name="pName">The site's member name; compared case-insensitively with the text at pCol.</param>
/// <returns>ssUnknown when the line or column is outside the source, or the name is not at the column and the name is not a
/// for-in enumerator member (GetEnumerator / MoveNext / Current, which sit on the enumerated expression).</returns>
function ClassifySite(const pLines: TArray<string>; pLine, pCol: Integer; const pName: string): TSiteStratum;

/// <summary>True when every one of pTotal sites landed in a known stratum.</summary>
/// <param name="pCounts">The counts from the run.</param>
/// <param name="pTotal">The number of sites given to the run.</param>
/// <returns>False when any site is ssUnknown or the strata do not add up to pTotal (a site was dropped).</returns>
function AllSitesStratified(const pCounts: TStrataCounts; pTotal: Integer): Boolean;

implementation

uses
  System.RegularExpressions,
  System.SysUtils;

const
  STRATUM_NAMES: array[TSiteStratum] of string = ('cast', 'generic', 'with', 'for-in', 'expr', 'plain', 'unknown');
  WITH_LOOKBACK = 25;

function StratumName(pStratum: TSiteStratum): string;
begin
  Result:= STRATUM_NAMES[pStratum];
end;

function IsEnumeratorName(const pName: string): Boolean;
begin
  Result:= SameText(pName, 'GetEnumerator') or SameText(pName, 'MoveNext') or SameText(pName, 'Current');
end;

function InWithBody(const pLines: TArray<string>; pLine: Integer): Boolean;
var
  K: Integer;
begin
  Result:= False;
  K:= pLine - 1;
  while (K >= 1) and (K >= pLine - WITH_LOOKBACK) do
  begin
    if TRegEx.IsMatch(pLines[K - 1], '^\s*with\b', [roIgnoreCase]) then
      Exit(True);
    if TRegEx.IsMatch(pLines[K - 1], '^\s*(procedure|function|constructor|destructor)\b', [roIgnoreCase]) then
      Exit(False);
    Dec(K);
  end;
end;

function ClassifySite(const pLines: TArray<string>; pLine, pCol: Integer; const pName: string): TSiteStratum;
var
  Txt, Pre, Post: string;
  ForIn         : Boolean;
begin
  if (pLine < 1) or (pLine > Length(pLines)) then
    Exit(ssUnknown);
  Txt:= pLines[pLine - 1];
  if (pCol < 1) or (pCol > Length(Txt)) then
    Exit(ssUnknown);
  Pre:= Copy(Txt, 1, pCol - 1);
  Post:= Copy(Txt, pCol, MaxInt);
  ForIn:= IsEnumeratorName(pName) and TRegEx.IsMatch(Txt, '\bfor\s+(var\s+)?\w+\s+in\b', [roIgnoreCase]);
  if ForIn then
    Exit(ssForIn);
  if (pName <> '') and not Post.StartsWith(pName, True) then
    Exit(ssUnknown);
  if TRegEx.IsMatch(Post, '^\w+<[\w.,\s<>]*>') or TRegEx.IsMatch(Pre, '<[\w.,\s<>]*>\s*\.\s*$') then
    Exit(ssGeneric);
  if TRegEx.IsMatch(Pre, '(\bas\s+\w[\w.]*\)|\b(T[A-Z]|Tdx|Tcx|I[A-Z])\w*\([^()]*(\([^()]*\)[^()]*)*\))\s*\.\s*$') then
    Exit(ssCast);
  if InWithBody(pLines, pLine) then
    Exit(ssWith);
  if TRegEx.IsMatch(Pre, '[\)\]]\s*\.\s*$') then
    Exit(ssExpr);
  Result:= ssPlain;
end;

function AllSitesStratified(const pCounts: TStrataCounts; pTotal: Integer): Boolean;
var
  S    : TSiteStratum;
  Known: Integer;
begin
  Known:= 0;
  for S:= Low(TSiteStratum) to High(TSiteStratum) do
    if S <> ssUnknown then
      Inc(Known, pCounts[S]);
  Result:= (pCounts[ssUnknown] = 0) and (Known = pTotal);
end;

end.
