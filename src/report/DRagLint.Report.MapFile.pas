unit DRagLint.Report.MapFile;

{ drag-lint 1.56 -- lane SBOM-2: the linker .map reader behind `sbom --map`; 1.69 MAPREPORT (G-49b) adds the per-unit size\n  (ReadLinkerMapSizes) that the `map-report` verb prints.
  Reads the "Detailed map of segments" section of a Delphi linker map (DCC_MapFile=3, dcc -GD): one line per
  unit and segment,

    0001:00000000 0000B7A4 C=CODE     S=.text    G=(none)   M=System   ACBP=A9

  The unit name is the M= token; the second token is the segment length in hex. A unit is LINKED when at
  least one of its segments has a length above zero. The other map sections (segment list, publics,
  line numbers, bound resources) are not read. Pure: one file in, one list out. }

interface

uses
  System.Classes;

const
  /// <summary>The heading of the section this reader needs; a map without it is refused.</summary>
  MAP_DETAIL_HEADING = 'Detailed map of segments';

type
  /// <summary>One linked unit of a detailed linker map: its name, the bytes its segments occupy and how many
  /// segments of non-zero length it has.</summary>
  TMapUnitSize = record
    /// <summary>The unit name, as the map spells it (first spelling seen).</summary>
    UnitName: string;
    /// <summary>The sum of the lengths of all this unit's segments (code, icode, data, bss, tls).</summary>
    Bytes: Int64;
    /// <summary>How many segment lines of non-zero length the unit has.</summary>
    Segments: Integer;
  end;

  /// <summary>The units of one detailed linker map, in the order the map first names them.</summary>
  TMapUnitSizes = TArray<TMapUnitSize>;

/// <summary>Reads the linked units of a detailed linker map with their size.</summary>
/// <param name="pPath">The .map file. Read-only; the file is decoded as ANSI.</param>
/// <param name="pSizes">Receives one row per linked unit (names compared without case), in map order.
/// Empty on failure.</param>
/// <param name="pError">Empty on success; else why the map cannot be used (same texts as ReadLinkerMap).</param>
/// <returns>True when the map has a detailed section that names at least one linked unit.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// Pure: one file in, one list out. A segment of length zero adds neither bytes nor a segment count; a
/// unit with only such segments is not listed.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.MapReport.RunMapReportVerb (DRagLint.CLI.MapReport.pas), DRagLint.Report.MapFile.ReadLinkerMap (DRagLint.Report.MapFile.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Encoding.TSourceFile.ReadAllLines/2, DRagLint.Report.MapFile.UnitOfSegmentLine, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/1, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.FileExists, System.SysUtils.TEncoding.GetANSI, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.Trim/0</para>
/// <para>Returns: False; pError = ''</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 52 lines (full implementation)</para>
/// <para>Mutates: pError (out), pSizes (out)</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllLines"/>
/// <seealso cref="DRagLint.Report.MapFile.UnitOfSegmentLine"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadLinkerMapSizes(const pPath: string; out pSizes: TMapUnitSizes; out pError: string): Boolean;
/// <summary>Reads the units a detailed linker map links.</summary>
/// <param name="pPath">The .map file. Read-only; any bytes are accepted (the file is decoded as ANSI).</param>
/// <param name="pUnits">Receives the linked unit names, one per line, no duplicates, compared without case.
/// Cleared first. The caller owns it.</param>
/// <param name="pError">Empty on success; else why the map cannot be used: the file is missing, has no
/// "Detailed map of segments" section (it was linked without DCC_MapFile=3), or names no linked unit.</param>
/// <returns>True when the map has a detailed section that names at least one linked unit.</returns>
/// <remarks>
/// Not thread-safe on one pUnits. A unit whose segments are all empty is NOT listed.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Sbom.LoadMap (DRagLint.CLI.Sbom.pas)</para>
/// <para>Calls: DRagLint.Report.MapFile.ReadLinkerMapSizes, System.Classes.TStrings.Add, System.Classes.TStrings.Clear</para>
/// <para>Returns: ReadLinkerMapSizes(pPath, LSizes, pError)</para>
/// <seealso cref="DRagLint.Report.MapFile.ReadLinkerMapSizes"/>
/// <seealso cref="System.Classes.TStrings.Add"/>
/// <seealso cref="System.Classes.TStrings.Clear"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadLinkerMap(const pPath: string; const pUnits: TStrings; out pError: string): Boolean;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils, System.Generics.Collections, System.Generics.Defaults;

const
  CUnitToken = 'M=';
  CPublicsMarker = 'Publics by';
  CLineNumbersMarker = 'Line numbers for';
  CMinTokens = 3; // address, length, ... M=unit
  CLengthTokenIndex = 1;
  CHexPrefix = '$';

{ The unit named by one segment line and the segment length; '' when the line names no unit. }
function UnitOfSegmentLine(const pLine: string; out pLength: Int64): string;
var
  LTokens: TArray<string>;
  LToken: string;
begin
  Result:= '';
  pLength:= 0;
  LTokens:= pLine.Split([' '], TStringSplitOptions.ExcludeEmpty);
  if Length(LTokens) < CMinTokens then
    Exit;
  pLength:= StrToInt64Def(CHexPrefix + LTokens[CLengthTokenIndex], 0);
  for LToken in LTokens do
    if LToken.StartsWith(CUnitToken) then
      Exit(LToken.Substring(Length(CUnitToken)));
end;

function ReadLinkerMapSizes(const pPath: string; out pSizes: TMapUnitSizes; out pError: string): Boolean;
var
  LLines: TArray<string>;
  LLine, LUnit: string;
  LLength: Int64;
  LInDetail: Boolean;
  LIndex: TDictionary<string, Integer>;
  LAt: Integer;
begin
  pError:= '';
  pSizes:= nil;
  if not FileExists(pPath) then
  begin
    pError:= 'map file not found: ' + pPath;
    Exit(False);
  end;
  LLines:= TSourceFile.ReadAllLines(pPath, TEncoding.ANSI);
  LInDetail:= False;
  LIndex:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
  try
    for LLine in LLines do
    begin
      if not LInDetail then
      begin
        LInDetail:= LLine.Trim = MAP_DETAIL_HEADING;
        Continue;
      end;
      if LLine.Contains(CPublicsMarker) or LLine.StartsWith(CLineNumbersMarker) then
        Break;
      LUnit:= UnitOfSegmentLine(LLine, LLength);
      if (LUnit = '') or (LLength <= 0) then
        Continue;
      if not LIndex.TryGetValue(LUnit, LAt) then
      begin
        LAt:= Length(pSizes);  // dl:ok index-possibly-out-of-range@4045 -- LAt is the dictionary value or Length(pSizes) before the SetLength that adds the row, so it always indexes a row ReadLinkerMapSizes itself created
        SetLength(pSizes, LAt + 1);
        pSizes[LAt]:= Default(TMapUnitSize);
        pSizes[LAt].UnitName:= LUnit;
        LIndex.Add(LUnit, LAt);
      end;
      Inc(pSizes[LAt].Bytes, LLength);
      Inc(pSizes[LAt].Segments);
    end;
  finally
    LIndex.Free;
  end;
  if not LInDetail then
    pError:= pPath + ' is not a detailed linker map: it has no "' + MAP_DETAIL_HEADING +
      '" section (link with DCC_MapFile=3 / dcc -GD)'
  else if Length(pSizes) = 0 then
    pError:= pPath + ' names no linked unit in its "' + MAP_DETAIL_HEADING + '" section';
  Result:= pError = '';
end;

function ReadLinkerMap(const pPath: string; const pUnits: TStrings; out pError: string): Boolean;
var
  LSizes: TMapUnitSizes;
  LRow: TMapUnitSize;
begin
  pUnits.Clear;
  Result:= ReadLinkerMapSizes(pPath, LSizes, pError);
  for LRow in LSizes do
    pUnits.Add(LRow.UnitName);
end;
end.
