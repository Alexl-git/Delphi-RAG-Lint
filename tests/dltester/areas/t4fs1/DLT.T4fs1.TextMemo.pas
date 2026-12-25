unit DLT.T4fs1.TextMemo;

/// <summary>Remembers what a pure text function gave for a text.</summary>
/// <remarks>The version guards reduce every unit below src to its code on each run, and the comment edit test runs them over twenty times with one
/// changed file; the reduction of an unchanged text is the same text.</remarks>

interface

uses
  System.Generics.Collections;

type
  /// <summary>A function whose result depends on its text alone.</summary>
  /// <param name="pText">Its argument.</param>
  TDLTextFunction = reference to function(const pText: string): string;

  /// <summary>One function and its answers.</summary>
  /// <remarks>The whole text is the key, so a changed text is never answered from memory. Not thread-safe.</remarks>
  TDLTextMemo = class
  strict private
    FCalc: TDLTextFunction;
    FKnown: TDictionary<string, string>;
  public
    /// <summary>Creates the memory of a function.</summary>
    /// <param name="pCalc">The function; its result depends on its text alone.</param>
    constructor Create(const pCalc: TDLTextFunction);
    /// <summary>Frees the answers.</summary>
    destructor Destroy; override;
    /// <summary>The function's answer.</summary>
    /// <param name="pText">Its argument.</param>
    /// <returns>pCalc(pText), computed once per text.</returns>
    function Get(const pText: string): string;
  end;

implementation

constructor TDLTextMemo.Create(const pCalc: TDLTextFunction);
begin
  inherited Create;
  FCalc:= pCalc;
  FKnown:= TDictionary<string, string>.Create;
end;

destructor TDLTextMemo.Destroy;
begin
  FKnown.Free;
  inherited;
end;

function TDLTextMemo.Get(const pText: string): string;
begin
  if FKnown.TryGetValue(pText, Result) then Exit;
  Result:= FCalc(pText);
  FKnown.Add(pText, Result);
end;

end.