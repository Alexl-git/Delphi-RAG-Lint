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

end.
