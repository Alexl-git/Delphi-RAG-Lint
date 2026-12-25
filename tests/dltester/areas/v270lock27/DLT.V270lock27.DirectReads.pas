unit DLT.V270lock27.DirectReads;

/// <summary>2.7 LOCK27 guard: a production unit under src reads a source or settings file through TSourceFile
/// (DRagLint.Core.Encoding), never with TFile.ReadAll* or LoadFromFile. Only TSourceFile waits for a file another program holds
/// and names it when it stays held.</summary>
/// <remarks>direct-reads-allowed.tsv beside this unit lists the direct reads that stay (unit, number of lines, reason): files that
/// are neither source nor settings. A new direct read fails with its line; so does a row that allows more than there is.
/// Not seen: a read through TFileStream or TStreamReader. Category v270lock27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The text of src against the list of allowed reads.</summary>
  [TestFixture]
  [Category('v270lock27')]
  TDLV270DirectReadsTest = class
  public
    /// <summary>Every unit under src has exactly the direct reads the list allows.</summary>
    [Test] procedure OnlyAllowedDirectReads;
    /// <summary>Control: the scan sees both forms and skips comments, literals and class methods called LoadFromFile.</summary>
    [Test] procedure ScanSeesADirectRead;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths;

const
  ALLOWED_LIST = 'tests\dltester\areas\v270lock27\direct-reads-allowed.tsv';
  FIELD_UNIT   = 0;
  FIELD_COUNT  = 1;
  FIELD_REASON = 2;
  FIELDS       = 3;
  MIN_UNITS    = 500; { far fewer means that the scan looked at the wrong folder }

{ pText with every comment and literal blanked, line breaks kept. }
function CodeOnly(const pText: string): string;
begin
  Result:= pText;
  UniqueString(Result);
  for var LMatch: TMatch in TRegEx.Matches(pText, '''[^''\r\n]*''|//[^\r\n]*|\{[\s\S]*?\}|\(\*[\s\S]*?\*\)') do
    for var K: Integer:= LMatch.Index to LMatch.Index + LMatch.Length - 1 do
      if not CharInSet(Result[K], [#13, #10]) then Result[K]:= ' ';
end;

{ The line numbers of the direct reads of one unit. }
function DirectReads(const pText: string): TArray<Integer>;
begin
  Result:= nil;
  if not (pText.Contains('ReadAll') or pText.Contains('LoadFromFile')) then Exit;
  var LRead: TRegEx:= TRegEx.Create('\bTFile\s*\.\s*ReadAll(Text|Lines|Bytes)\b|\.\s*LoadFromFile\b', [roIgnoreCase]);
  var LClassMethod: TRegEx:= TRegEx.Create('\bT[A-Z]\w*\s*\.\s*LoadFromFile\b');
  var LLines: TArray<string>:= CodeOnly(pText).Split([#10]);
  for var K: Integer:= 0 to High(LLines) do
    if LRead.IsMatch(LLines[K]) and not LClassMethod.IsMatch(LLines[K]) then Result:= Result + [K + 1];
end;

{ How many direct reads one line of code has. }
function Reads(const pText: string): Integer;
begin
  Result:= Length(DirectReads(pText));
end;

procedure TDLV270DirectReadsTest.OnlyAllowedDirectReads;
begin
  var LAllowed: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var LWrong: TStringList:= TStringList.Create;
  try
    for var LRow: string in TFile.ReadAllLines(TDLPaths.Repo(ALLOWED_LIST), TEncoding.ASCII) do
    begin
      if LRow.StartsWith('#') or (LRow.Trim = '') then Continue;
      var LFields: TArray<string>:= LRow.Split([#9]);
      if (Length(LFields) <> FIELDS) or (LFields[FIELD_REASON].Trim = '') then LWrong.Add('a row needs unit, number and reason: ' + LRow)
      else LAllowed.Add(LowerCase(LFields[FIELD_UNIT]), LFields[FIELD_COUNT].ToInteger);
    end;
    var LRoot: string:= TDLPaths.Repo('src') + '\';
    var LUnits: Integer:= 0;
    for var LFile: string in TDirectory.GetFiles(LRoot, '*.pas', TSearchOption.soAllDirectories) do
    begin
      if LFile.Substring(Length(LRoot)).Contains('\tests\') then Continue;
      Inc(LUnits);
      var LName: string:= LFile.Substring(Length(LRoot));
      var LReads: TArray<Integer>:= DirectReads(TFile.ReadAllText(LFile, TEncoding.ANSI));
      var LLimit: Integer:= 0;
      LAllowed.TryGetValue(LowerCase(LName), LLimit);
      LAllowed.Remove(LowerCase(LName));
      if Length(LReads) = LLimit then Continue;
      var LWhere: TArray<string>:= nil;
      for var LLine: Integer in LReads do LWhere:= LWhere + [LLine.ToString];
      LWrong.Add(Format('src\%s: %d direct reads, %d allowed; lines %s', [LName, Length(LReads), LLimit, string.Join(' ', LWhere)]));
    end;
    for var LGone: string in LAllowed.Keys do LWrong.Add('no such unit any more: ' + LGone);
    Assert.IsTrue(LUnits > MIN_UNITS, 'units scanned: ' + LUnits.ToString);
    Assert.AreEqual(0, LWrong.Count, 'a source or settings file is read with TSourceFile (DRagLint.Core.Encoding); any other kind of file ' +
      'gets a row with its reason in ' + ALLOWED_LIST + ':'#13#10 + LWrong.Text);
  finally
    LWrong.Free;
    LAllowed.Free;
  end;
end;

procedure TDLV270DirectReadsTest.ScanSeesADirectRead;
begin
  Assert.AreEqual(1, Reads('  S:= TFile.ReadAllText(P);'));
  Assert.AreEqual(1, Reads('  B:= TFile . ReadAllBytes(P);'));
  Assert.AreEqual(1, Reads('  Lines.LoadFromFile(P, TEncoding.ANSI);'));
  Assert.AreEqual(2, DirectReads('{ a'#13#10'}  S:= TFile.ReadAllLines(P);')[0], 'the line number counts the lines of a comment');
  Assert.AreEqual(0, Reads('  // S:= TFile.ReadAllText(P);'));
  Assert.AreEqual(0, Reads('  { TFile.ReadAllText(P) } S:= ''TFile.ReadAllText'';'));
  Assert.AreEqual(0, Reads('  S:= TSourceFile.ReadAllText(P);'));
  Assert.AreEqual(0, Reads('  C:= TWorkspaceConfigIO.LoadFromFile(P);'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270DirectReadsTest);

end.
