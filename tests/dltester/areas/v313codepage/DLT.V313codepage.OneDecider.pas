unit DLT.V313codepage.OneDecider;

/// <summary>The guard of rule 2 of the code page design: TSourcePage (DRagLint.Core.Encoding) alone decides in which code page a source file is.</summary>
/// <remarks>What may name a page by itself, or decode bytes without their file, stands with its reason and its number of places in
/// tests\dltester\parity\source-page-exemptions.tsv. The numbers must be exact, so a new place is seen and an old entry goes.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  /// <summary>Reads every unit under src\.</summary>
  [TestFixture]
  [Category('v313codepage')]
  TDLTV313OneDeciderTest = class
  strict private
    procedure Compare(const pKind: string; pCount: TFunc<string, Integer>);
  public
    /// <summary>No unit names TEncoding.ANSI, TEncoding.Default, GetEncoding, TMBCSEncoding, GetACP, CP_ACP or 1252 outside the list.</summary>
    [Test] procedure NoOtherUnitNamesAPage;
    /// <summary>EnsureUtf8Bytes, DecodeText, EncodingOf and TTextFileFormat.Decode are given the file the bytes come from.</summary>
    [Test] procedure EveryDecodingNamesItsFile;
    /// <summary>The control: planted places are counted; comments, strings and declarations are not.</summary>
    [Test] procedure ThePatternsFindAPlantedPlace;
  end;

implementation

uses
  DLT.Paths,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Types,
  System.Generics.Collections;

const
  LIST_FILE = 'tests\dltester\parity\source-page-exemptions.tsv';
  KIND_PAGE = 'page';
  KIND_FILE = 'nofile';
  PAGE_WORDS = '(?i)\bTEncoding\.(ANSI|Default)\b|\bTEncoding\.GetEncoding\s*\(|\bTMBCSEncoding\b|\bGetACP\b|\bCP_ACP\b|\b1252\b';
  DECODERS = '(?i)(?<!function )(?<!function TSourceFile\.)(?<!function TTextFileFormat\.)\b(EnsureUtf8Bytes|DecodeText|TSourceFile\.EncodingOf|TTextFileFormat\.Decode)\(';

{ The code of a unit: comments and strings are blanks. }
function CodeOf(const pText: string): string;
const
  NO_CODE = '(?s)\{.*?\}|\(\*.*?\*\)|//[^\r\n]*|''[^''\r\n]*''';
begin
  var Code: TStringBuilder:= TStringBuilder.Create(Length(pText));
  try
    var Next: Integer:= 1;
    for var Found: TMatch in TRegEx.Matches(pText, NO_CODE) do
    begin
      Code.Append(pText, Next - 1, Found.Index - Next);
      Code.Append(if Found.Value.StartsWith('''') then '''''' else ' ');
      Next:= Found.Index + Found.Length;
    end;
    Code.Append(pText, Next - 1, Length(pText) - Next + 1);
    Result:= Code.ToString;
  finally
    Code.Free;
  end;
end;

function PagesNamed(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(CodeOf(pText), PAGE_WORDS).Count;
end;

{ The arguments of the call whose bracket stands at pOpen. }
function ArgumentsAt(const pCode: string; pOpen: Integer): Integer;
begin
  Result:= 1;
  var Depth: Integer:= 0;
  for var I: Integer:= pOpen to Length(pCode) do
    case pCode[I] of
      '(', '[': Inc(Depth);
      ')', ']':
        begin
          Dec(Depth);
          if Depth = 0 then Exit;
        end;
      ',': if Depth = 1 then Inc(Result);
    end;
end;

function CallsWithoutFile(const pText: string): Integer;
const
  BYTES_AND_FILE = 2;
  BYTES_OUT_AND_FILE = 3;
begin
  Result:= 0;
  var Code: string:= CodeOf(pText);
  for var M: TMatch in TRegEx.Matches(Code, DECODERS) do
  begin
    var Wanted: Integer:= if M.Groups[1].Value.Contains('.') then BYTES_OUT_AND_FILE else BYTES_AND_FILE;
    if ArgumentsAt(Code, M.Index + M.Length - 1) < Wanted then Inc(Result);
  end;
end;

{ The entries of one kind: the path below src\ -> how many places. }
function Exempt(const pKind: string): TDictionary<string, Integer>;
const
  COLUMNS = 4; { kind, path, count, reason }
begin
  Result:= TDictionary<string, Integer>.Create;
  for var Line: string in TFile.ReadAllLines(TDLPaths.Repo(LIST_FILE)) do
  begin
    if Line.StartsWith('#') or (Line.Trim = '') then Continue;
    var Cells: TArray<string>:= Line.Split([#9]);
    Assert.AreEqual<Integer>(COLUMNS, Length(Cells), Line);
    Assert.IsTrue(Cells[3].Trim <> '', 'no reason: ' + Line);
    if Cells[0] = pKind then Result.Add(Cells[1].ToLower, Cells[2].ToInteger);
  end;
end;

procedure TDLTV313OneDeciderTest.Compare(const pKind: string; pCount: TFunc<string, Integer>);
const
  FILES_AT_LEAST = 1000;
begin
  var Root: string:= TDLPaths.Repo('src') + '\';
  var Listed: TDictionary<string, Integer>:= Exempt(pKind);
  try
    var Wrong: string:= '';
    var Files: TStringDynArray:= TDirectory.GetFiles(Root, '*.pas', TSearchOption.soAllDirectories);
    Assert.IsTrue(Length(Files) > FILES_AT_LEAST, 'units under src: ' + Length(Files).ToString);
    for var F: string in Files do
    begin
      var Name: string:= F.Substring(Root.Length).ToLower;
      var Found: Integer:= pCount(TFile.ReadAllText(F));
      var Allowed: Integer:= 0;
      if Listed.TryGetValue(Name, Allowed) then Listed.Remove(Name);
      if Found <> Allowed then Wrong:= Wrong + Format('%s: %d place(s), %d in the list'#10, [Name, Found, Allowed]);
    end;
    for var Name: string in Listed.Keys do Wrong:= Wrong + Name + ': in the list, not in src'#10;
    Assert.AreEqual('', Wrong, 'ask TSourcePage (DRagLint.Core.Encoding) for the page of a source file; ' + LIST_FILE + ' lists what is none');
  finally
    Listed.Free;
  end;
end;

procedure TDLTV313OneDeciderTest.NoOtherUnitNamesAPage;
begin
  Compare(KIND_PAGE, function(pText: string): Integer begin Result:= PagesNamed(pText); end);
end;

procedure TDLTV313OneDeciderTest.EveryDecodingNamesItsFile;
begin
  Compare(KIND_FILE, function(pText: string): Integer begin Result:= CallsWithoutFile(pText); end);
end;

procedure TDLTV313OneDeciderTest.ThePatternsFindAPlantedPlace;
begin
  Assert.AreEqual(1, PagesNamed('S:= TEncoding.ANSI.GetString(B);'));
  Assert.AreEqual(1, PagesNamed('Enc:= TEncoding.GetEncoding(Page);'));
  Assert.AreEqual(2, PagesNamed('Enc:= TMBCSEncoding.Create(1252);'));
  Assert.AreEqual(0, PagesNamed('{ TEncoding.ANSI } S:= ''TEncoding.ANSI''; // GetACP'#13#10'(* 1252 *) TEncoding.UTF8;'));
  Assert.AreEqual(1, CallsWithoutFile('S:= EnsureUtf8Bytes(TFile.ReadAllBytes(P, Q));'));
  Assert.AreEqual(1, CallsWithoutFile('F:= TTextFileFormat.Decode(B, Text);'));
  Assert.AreEqual(0, CallsWithoutFile('S:= EnsureUtf8Bytes(TFile.ReadAllBytes(P), P); F:= TTextFileFormat.Decode(B, Text, P);'));
  Assert.AreEqual(0, CallsWithoutFile('class function TSourceFile.DecodeText(const pBytes: TBytes): string;'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313OneDeciderTest);

end.
