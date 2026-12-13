unit FeatureGen.RegexCache;

{ One compiled TRegEx per distinct pattern + options, for the whole run.

  The class-function forms (TRegEx.IsMatch(s, p), TRegEx.Replace(s, p, r), ...) compile the pattern on every call;
  in the prose checks that run once per text of every entry they were over half of a full "check --level full"
  (lane 1.69 FGTEST-HANG: FeatureGenTests ran 796 s against a 600 s cap, 38 of 73 stack samples in
  TRegEx.Create / pcre_maketables). }

interface

uses
  System.RegularExpressions
  ;

/// <summary>The regular expression for pPattern with pOptions; created on the first call for that pair (compiled
/// on its first use), the same object on every later call, so the pattern is compiled once per run.</summary>
/// <param name="pPattern">The pattern, as for TRegEx.Create.</param>
/// <param name="pOptions">The options, as for TRegEx.Create; part of the cache key ('abc' with and without
/// roIgnoreCase are two entries).</param>
/// <returns>A TRegEx sharing the cached compiled pattern; use its instance methods (IsMatch, Match, Matches,
/// Replace, Split) with the subject text.</returns>
/// <exception cref="ERegularExpressionError">Not raised here: as with TRegEx.Create, a pattern that does not
/// compile raises on each use of the returned TRegEx (IsMatch, Match, ...), never a silent no-match.</exception>
/// <remarks>Not thread-safe: featuregen is single-threaded. The compiled object keeps the subject of its last
/// match, so do not hold a TMatch and call NextMatch on it while the same pattern is used again; Matches (an eager
/// collection), Match, IsMatch, Replace and Split are safe. The cache lives until the process ends (one entry per
/// distinct pattern a run builds).</remarks>
function CachedRegEx(const pPattern: string; pOptions: TRegExOptions = []): TRegEx;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
  ;

var
  GCache: TDictionary<string, TRegEx>;

function CachedRegEx(const pPattern: string; pOptions: TRegExOptions): TRegEx;
var
  lKey: string;
  lOpt: TRegExOption;
  lBits: Integer;
begin
  lBits := 0;
  for lOpt in pOptions do
    lBits := lBits or (1 shl Ord(lOpt));
  lKey := IntToStr(lBits) + #0 + pPattern;
  if not GCache.TryGetValue(lKey, Result) then
  begin
    Result := TRegEx.Create(pPattern, pOptions);
    GCache.Add(lKey, Result);
  end;
end;

initialization
  GCache := TDictionary<string, TRegEx>.Create;

finalization
  FreeAndNil(GCache);

end.
