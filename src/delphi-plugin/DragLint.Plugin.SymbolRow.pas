unit DragLint.Plugin.SymbolRow;

{ v158 SMALL item 4: the pure row parser of the Symbol Search panel (no VCL, no I/O).
  The panel runs `drag-lint query --name <text>` and reads one result per line. The engine prints
    <kind> <name padded to 30> <qualified name + signature>  (<file>:<line>)[tags]  [forward at line N] [place=<p>]
  The location is NOT the last field: the engine appends `[impl a-b]`, `forward at line N` and (1.56) `place=<p>`
  after it, and the header, separator and `N match(es)` lines carry no location at all.
  tests\PlugPanelTests.dpr pins the parser on lines a real engine printed. }

interface

type
  /// <summary>One parsed result row of `drag-lint query --name`.</summary>
  TSymbolRow = record
    /// <summary>Symbol kind as the engine prints it (first column).</summary>
    Kind: string;
    /// <summary>Qualified name, without the signature (third column, up to its first space).</summary>
    QName: string;
    /// <summary>Absolute path of the declaring file.</summary>
    FilePath: string;
    /// <summary>1-based declaration line; always above 0 for a parsed row.</summary>
    Line: Integer;
  end;

/// <summary>Parses one output line of `drag-lint query --name`.</summary>
/// <param name="pLine">One line, as printed (leading and trailing blanks are ignored).</param>
/// <param name="pRow">The parsed row; unspecified when the result is False.</param>
/// <returns>True when the line is a symbol row with a `(file:line)` location; False for the header,
/// the separator, notes and the `N match(es)` summary.</returns>
/// <remarks>Pure. The location is the LAST `  (file:digits)` group, wherever the suffixes
/// (`[impl a-b]`, `forward at line N`, `place=<p>`) sit after it.</remarks>
function ParseSymbolRow(const pLine: string; out pRow: TSymbolRow): Boolean;

const
  /// <summary>Shortest text that runs the substring search; shorter text stays the exact `--name`
  /// (the engine's `--name-like` scans every row below three characters and would flood the list).</summary>
  SYMBOL_LIKE_MIN_CHARS = 3;
  /// <summary>Row cap asked of the engine for a substring search; the panel ranks these and shows the first few.</summary>
  SYMBOL_LIKE_POOL = 200;

/// <summary>Builds the `query` arguments of the Symbol Search box (without exe path and --db).</summary>
/// <param name="pText">What the user typed; trimmed here.</param>
/// <returns>`query --name-like "<text>" --limit N` for 3 or more characters (part of a name, case-insensitive),
/// `query --name "<text>"` for 1 or 2 characters (exact), an empty string for blank text.</returns>
/// <remarks>Pure. 1.70 SYMSEARCH-EXACT: the box used the exact `--name` for every length.</remarks>
function BuildSymbolQueryArgs(const pText: string): string;

/// <summary>How well the simple name of a symbol matches the typed text.</summary>
/// <param name="pQName">Qualified name of a result row; only the part after the last dot is compared.</param>
/// <param name="pText">Typed text; compared case-insensitively.</param>
/// <returns>0 exact, 1 prefix, 2 substring, 3 no match.</returns>
function SymbolMatchRank(const pQName, pText: string): Integer;

/// <summary>Orders rows exact first, then prefix, then substring; rows of one rank keep the engine's order.</summary>
/// <param name="pRows">Rows to order in place.</param>
/// <param name="pText">Typed text.</param>
procedure SortSymbolRows(var pRows: TArray<TSymbolRow>; const pText: string);
implementation

uses
  System.SysUtils, System.StrUtils;

function ParseSymbolRow(const pLine: string; out pRow: TSymbolRow): Boolean;
const
  LOC_OPEN = '  (';
var
  LText    : string;
  LHead    : string;
  LInside  : string;
  LOpen    : Integer;
  LMark    : Integer;
  LClose   : Integer;
  LColon   : Integer;
  LLine    : Integer;
  LGap     : Integer;
begin
  pRow:= Default(TSymbolRow);
  Result:= False;
  LText:= Trim(pLine);
  LOpen:= Length(LText) + 1;
  while LOpen > 1 do
  begin
    LOpen:= LastDelimiter('(', Copy(LText, 1, LOpen - 1));
    if LOpen = 0 then Exit;
    LMark:= LOpen - Length(LOC_OPEN) + 1;
    if (LMark < 1) or (Copy(LText, LMark, Length(LOC_OPEN)) <> LOC_OPEN) then Continue;
    LClose:= PosEx(')', LText, LOpen);
    if LClose = 0 then Continue;
    LInside:= Copy(LText, LOpen + 1, LClose - LOpen - 1);
    LColon:= LastDelimiter(':', LInside);
    if LColon <= 1 then Continue;
    LLine:= StrToIntDef(Copy(LInside, LColon + 1, MaxInt), -1);
    if LLine < 0 then Continue;
    LHead:= Trim(Copy(LText, 1, LMark - 1));
    LGap:= Pos(' ', LHead);
    if LGap = 0 then Exit;
    pRow.Kind:= Copy(LHead, 1, LGap - 1);
    LHead:= TrimLeft(Copy(LHead, LGap + 1, MaxInt));
    LGap:= Pos(' ', LHead);
    if LGap = 0 then Exit;
    LHead:= TrimLeft(Copy(LHead, LGap + 1, MaxInt));
    LGap:= Pos(' ', LHead);
    pRow.QName:= if LGap = 0 then LHead else Copy(LHead, 1, LGap - 1);
    pRow.FilePath:= Copy(LInside, 1, LColon - 1);
    pRow.Line:= LLine;
    Exit(pRow.QName <> '');
  end;
end;

function BuildSymbolQueryArgs(const pText: string): string;
var
  LText: string;
begin
  LText:= Trim(pText);
  if LText = '' then Exit('');
  if Length(LText) >= SYMBOL_LIKE_MIN_CHARS then
    Result:= Format('query --name-like "%s" --limit %d', [LText, SYMBOL_LIKE_POOL])
  else
    Result:= Format('query --name "%s"', [LText]);
end;

function SymbolMatchRank(const pQName, pText: string): Integer;
var
  LName: string;
  LText: string;
begin
  LText:= Trim(pText);
  LName:= Copy(pQName, LastDelimiter('.', pQName) + 1, MaxInt);
  if SameText(LName, LText) then Exit(0);
  if StartsText(LText, LName) then Exit(1);
  if ContainsText(LName, LText) then Exit(2);
  Result:= 3;
end;

procedure SortSymbolRows(var pRows: TArray<TSymbolRow>; const pText: string);
var
  LOut : TArray<TSymbolRow>;
  LRank: Integer;
  I    : Integer;
  N    : Integer;
begin
  SetLength(LOut, Length(pRows));
  N:= 0;
  for LRank:= 0 to 3 do
    for I:= 0 to High(pRows) do
      if SymbolMatchRank(pRows[I].QName, pText) = LRank then
      begin
        LOut[N]:= pRows[I];
        Inc(N);
      end;
  pRows:= LOut;
end;
end.
