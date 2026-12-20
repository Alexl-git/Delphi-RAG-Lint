unit DLT.V171lintspeed.Parsing;

/// <summary>Parses a source the way the linter does, for the lintspeed checks.</summary>

interface

uses
  System.SysUtils,
  TreeSitter;

/// <summary>Parses UTF-8 bytes in one read, so node offsets index pSource.</summary>
/// <param name="pParser">A parser whose language is set.</param>
/// <param name="pSource">The file's bytes.</param>
/// <returns>The tree; the caller frees it.</returns>
function ParseUtf8(const pParser: TTSParser; const pSource: TBytes): TTSTree;

implementation

uses
  TreeSitterLib;

function ParseUtf8(const pParser: TTSParser; const pSource: TBytes): TTSTree;
begin
  Result:= pParser.Parse(
    function(AByteIndex: UInt32; APosition: TTSPoint; var ABytesRead: UInt32): TBytes
    begin
      Result:= Copy(pSource, Integer(AByteIndex), MaxInt);
      ABytesRead:= Length(Result);
    end, TTSInputEncoding.TSInputEncodingUTF8);
end;

end.
