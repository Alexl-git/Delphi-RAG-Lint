unit DLT.T4fs3.Common;

/// <summary>Shared helpers of the t4fs3 twins (DTEST4F slice 3, 1.68/1.69): the runners' regex LineOf over a fixture text and a request-answer reader.</summary>
/// <remarks>Pure functions over fixture text and a scripted LSP result; no process, no file. Category t4fs3.</remarks>

interface

uses
  System.JSON,
  DLT.T4f.Common;

const
  /// <summary>The uLens fixture shared by the codeLens / executeCommand / documentSymbol twins: TThing (Thrice x3 callers, Once x1, Never x0), Driver.</summary>
  LensSrc =
    'unit uLens;'#10#10'interface'#10#10'type'#10'  TThing = class'#10'  private'#10'    FCount: Integer;'#10'  public'#10'    procedure Thrice;'#10 +
    '    procedure Once;'#10'    procedure Never;'#10'    property Count: Integer read FCount write FCount;'#10'  end;'#10#10'procedure Driver;'#10#10 +
    'implementation'#10#10'procedure TThing.Thrice;'#10'begin'#10'end;'#10#10'procedure TThing.Once;'#10'begin'#10'end;'#10#10'procedure TThing.Never;'#10'begin'#10'end;'#10#10 +
    'procedure Driver;'#10'var'#10'  T: TThing;'#10'begin'#10'  T := TThing.Create;'#10'  T.Thrice;'#10'  T.Thrice;'#10'  T.Thrice;'#10'  T.Once;'#10'end;'#10#10'end.'#10;
type
  /// <summary>Static helpers shared by the t4fs3 twins.</summary>
  TT4s3 = class
  public
    /// <summary>The runners' LineOf: 0-based index of the first line at or after pFrom that matches the regex pPattern; -1 when none.</summary>
    /// <param name="pText">The fixture text (CRLF or LF).</param>
    /// <param name="pPattern">A .NET-style regular expression applied to each line.</param>
    /// <param name="pFrom">First 0-based line to look at.</param>
    /// <returns>The 0-based line, -1 when absent.</returns>
    class function LineRx(const pText, pPattern: string; pFrom: Integer = 0): Integer;  // dl:ok default-parameter@cc9c -- REVIEWED 2026-12-08 DTEST4F: test helper mirroring the runners' LineOf default; no shipped caller to recompile
    /// <summary>The number of lines of pText.</summary>
    /// <param name="pText">The fixture text.</param>
    /// <returns>The line count (ReadAllLines semantics: a trailing newline adds no line).</returns>
    class function LineCount(const pText: string): Integer;
    /// <summary>The error text of request pId, or '' when it has none.</summary>
    /// <param name="pR">The session result.</param>
    /// <param name="pId">The request id.</param>
    /// <returns>The error JSON or ''.</returns>
    class function ErrText(pR: TT4fRpcResult; pId: Integer): string;
    /// <summary>The documentSymbol / foldingRange style helper: the elements of a JSON array value as a list (empty when it is not an array).</summary>
    /// <param name="pV">The value (may be nil).</param>
    /// <returns>The elements (owned by pV).</returns>
    class function Elems(pV: TJSONValue): TArray<TJSONValue>;
    /// <summary>A member by dotted path, nil-safe.</summary>
    /// <param name="pV">The value (may be nil).</param>
    /// <param name="pPath">The member path (dots).</param>
    /// <returns>The member, nil when pV is nil or the path is absent.</returns>
    class function Path(pV: TJSONValue; const pPath: string): TJSONValue;
    /// <summary>The first object of pItems whose "name" is pName.</summary>
    /// <param name="pItems">Symbol objects.</param>
    /// <param name="pName">The symbol name.</param>
    /// <returns>The object, nil when none.</returns>
    class function SymFind(const pItems: TArray<TJSONValue>; const pName: string): TJSONValue;
    /// <summary>One string member of every item, joined by ','.</summary>
    /// <param name="pItems">Symbol objects.</param>
    /// <param name="pKey">The member (dotted path allowed).</param>
    /// <returns>The joined text.</returns>
    class function Join(const pItems: TArray<TJSONValue>; const pKey: string): string;
    /// <summary>The names of every symbol whose range does not contain its selectionRange, at every depth.</summary>
    /// <param name="pItems">Symbol objects.</param>
    /// <returns>The offending names joined by ','.</returns>
    class function ContainmentBad(const pItems: TArray<TJSONValue>): string;
    /// <summary>The names of every symbol at every depth, joined by ','.</summary>
    /// <param name="pItems">Symbol objects.</param>
    /// <returns>The names.</returns>
    class function AllNames(const pItems: TArray<TJSONValue>): string;
    /// <summary>A VS Code style file URI: lower-case drive letter, the colon percent-encoded (file:///c%3A/...).</summary>
    /// <param name="pPath">An absolute Windows path.</param>
    /// <returns>The URI.</returns>
    class function VsCodeUri(const pPath: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T4fs1.Common;

class function TT4s3.LineRx(const pText, pPattern: string; pFrom: Integer): Integer;
begin
  var Ls: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= pFrom to LineCount(pText) - 1 do
    if TRegEx.IsMatch(Ls[I], pPattern) then
      Exit(I);
  Result:= -1;
end;

class function TT4s3.LineCount(const pText: string): Integer;
begin
  Result:= Length(pText.Replace(#13#10, #10).Split([#10]));
  if pText.EndsWith(#10) then
    Dec(Result);
end;

class function TT4s3.ErrText(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= (if pR.ErrorOf(pId) = nil then '' else pR.ErrorOf(pId).ToString);
end;

class function TT4s3.Elems(pV: TJSONValue): TArray<TJSONValue>;
begin
  Result:= nil;
  if pV is TJSONArray then
    for var E: TJSONValue in TJSONArray(pV) do
      Result:= Result + [E];
end;

class function TT4s3.Path(pV: TJSONValue; const pPath: string): TJSONValue;
begin
  Result:= (if pV = nil then nil else pV.FindValue(pPath));
end;

class function TT4s3.SymFind(const pItems: TArray<TJSONValue>; const pName: string): TJSONValue;
begin
  for var V: TJSONValue in pItems do
    if TT4s1.Str(V, 'name') = pName then
      Exit(V);
  Result:= nil;
end;

class function TT4s3.Join(const pItems: TArray<TJSONValue>; const pKey: string): string;
begin
  Result:= '';
  for var V: TJSONValue in pItems do
    Result:= Result + (if Result = '' then '' else ',') + TT4s1.Str(V, pKey);
end;

class function TT4s3.ContainmentBad(const pItems: TArray<TJSONValue>): string;
begin
  Result:= '';
  for var V: TJSONValue in pItems do
  begin
    var Sl: Integer:= StrToIntDef(TT4s1.Str(V, 'range.start.line'), -1);
    var Sc: Integer:= StrToIntDef(TT4s1.Str(V, 'range.start.character'), -1);
    var Nl: Integer:= StrToIntDef(TT4s1.Str(V, 'selectionRange.start.line'), -1);
    var Nc: Integer:= StrToIntDef(TT4s1.Str(V, 'selectionRange.start.character'), -1);
    var Ml: Integer:= StrToIntDef(TT4s1.Str(V, 'selectionRange.end.line'), -1);
    var Mc: Integer:= StrToIntDef(TT4s1.Str(V, 'selectionRange.end.character'), -1);
    var El: Integer:= StrToIntDef(TT4s1.Str(V, 'range.end.line'), -1);
    var Ec: Integer:= StrToIntDef(TT4s1.Str(V, 'range.end.character'), -1);
    var Before1: Boolean:= (Sl < Nl) or ((Sl = Nl) and (Sc <= Nc));
    var Before2: Boolean:= (Ml < El) or ((Ml = El) and (Mc <= Ec));
    var Sub: string:= ContainmentBad(Elems(V.FindValue('children')));
    if not (Before1 and Before2) then
      Result:= Result + (if Result = '' then '' else ',') + TT4s1.Str(V, 'name');
    if Sub <> '' then
      Result:= Result + (if Result = '' then '' else ',') + Sub;
  end;
end;

class function TT4s3.AllNames(const pItems: TArray<TJSONValue>): string;
begin
  Result:= '';
  for var V: TJSONValue in pItems do
  begin
    Result:= Result + (if Result = '' then '' else ',') + TT4s1.Str(V, 'name');
    var Sub: string:= AllNames(Elems(V.FindValue('children')));
    if Sub <> '' then
      Result:= Result + ',' + Sub;
  end;
end;

class function TT4s3.VsCodeUri(const pPath: string): string;
begin
  var P: string:= pPath.Replace('\', '/');
  Result:= 'file:///' + P.Substring(0, 1).ToLower + '%3A' + P.Substring(2);
end;
end.
