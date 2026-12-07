unit DLB.Glob;

/// <summary>Runner selection patterns of the battery: -Include / -Exclude splitting and PowerShell -like matching.</summary>
/// <remarks>Mirrors run_battery.ps1 SplitPatterns + MatchesAny. Under `pwsh -File`, `-Include a,b` arrives as ONE
/// string, so every argument is split on commas here; stray quotes are stripped. A pattern without * or ? is wrapped
/// *p* (substring); with one it is used as written. -like semantics: * any run, ? one char, [set] / [a-z] a class,
/// case ignored. The backtick escape of -like is not supported (no runner path contains a backtick).</remarks>

interface

/// <summary>Flattens filter arguments into patterns: splits on commas, trims blanks and stray quotes.</summary>
/// <param name="pItems">Raw arguments.</param>
/// <returns>The non-empty patterns.</returns>
function SplitPatterns(const pItems: array of string): TArray<string>;

/// <summary>PowerShell -like: does pText match pPattern (whole string, case ignored)?</summary>
/// <param name="pText">Text.</param>
/// <param name="pPattern">Wildcard pattern (* ? [set]).</param>
/// <returns>Whether it matches.</returns>
function LikeMatch(const pText, pPattern: string): Boolean;

/// <summary>True when pRel matches one of pPats.</summary>
/// <param name="pRel">Repo-relative path with forward slashes.</param>
/// <param name="pPats">Patterns.</param>
/// <returns>Whether any pattern matches.</returns>
function MatchesAny(const pRel: string; const pPats: array of string): Boolean;

implementation

uses
  System.SysUtils;

function SplitPatterns(const pItems: array of string): TArray<string>;
begin
  Result:= nil;
  for var Item: string in pItems do
    for var Piece: string in Item.Split([',']) do
    begin
      var T: string:= Piece.Trim.Trim(['''', '"']);
      if T.Trim <> '' then Result:= Result + [T];
    end;
end;

{ Matches the class starting at pPat[pP] ('[') against pC; pP moves past ']'. }
function ClassMatch(const pPat: string; var pP: Integer; pC: Char): Boolean;
begin
  Result:= False;
  Inc(pP);
  var C: Char:= UpCase(pC);
  while (pP <= Length(pPat)) and (pPat[pP] <> ']') do
  begin
    var Lo: Char:= UpCase(pPat[pP]);
    var Hi: Char:= Lo;
    if (pP + 2 <= Length(pPat)) and (pPat[pP + 1] = '-') and (pPat[pP + 2] <> ']') then
    begin
      Hi:= UpCase(pPat[pP + 2]);
      Inc(pP, 2);
    end;
    if (C >= Lo) and (C <= Hi) then Result:= True;
    Inc(pP);
  end;
  Inc(pP);
end;

function LikeAt(const pText, pPat: string; pT, pP: Integer): Boolean;
begin
  while pP <= Length(pPat) do
  begin
    var Pc: Char:= pPat[pP];
    if Pc = '*' then
    begin
      for var K: Integer:= pT to Length(pText) + 1 do
        if LikeAt(pText, pPat, K, pP + 1) then Exit(True);
      Exit(False);
    end;
    if pT > Length(pText) then Exit(False);
    if Pc = '?' then Inc(pP)
    else if Pc = '[' then
    begin
      if not ClassMatch(pPat, pP, pText[pT]) then Exit(False);
    end
    else
    begin
      if UpCase(Pc) <> UpCase(pText[pT]) then Exit(False);
      Inc(pP);
    end;
    Inc(pT);
  end;
  Result:= pT > Length(pText);
end;

function LikeMatch(const pText, pPattern: string): Boolean;
begin
  Result:= LikeAt(pText, pPattern, 1, 1);
end;

function MatchesAny(const pRel: string; const pPats: array of string): Boolean;
begin
  for var P: string in pPats do
  begin
    if P.Trim = '' then Continue;
    var G: string:= P;
    if (Pos('*', P) = 0) and (Pos('?', P) = 0) then G:= '*' + P + '*';
    if LikeMatch(pRel, G) then Exit(True);
  end;
  Result:= False;
end;

end.