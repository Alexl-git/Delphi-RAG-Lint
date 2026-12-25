unit DLT.V270lock27.DirectReads;

/// <summary>2.7 LOCK27 guard: a production unit under src reads a source or settings file through TSourceFile
/// (DRagLint.Core.Encoding), never with TFile.ReadAll* or LoadFromFile. Only TSourceFile waits for a file another program holds
/// and names it when it stays held.</summary>
/// <remarks>direct-reads-allowed.tsv beside this unit lists the direct reads that stay (unit, number of lines, reason): files that
/// are neither source nor settings. A new direct read fails with its line; so does a row that allows more than there is.
/// 2.8 LOCK28: stream-opens-allowed.tsv does the same for every TFileStream and TStreamReader that is not opened with fmCreate only.
/// Category v270lock27.</remarks>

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
    /// <summary>Every unit under src has exactly the streams the second list allows.</summary>
    [Test] procedure OnlyAllowedStreams;
    /// <summary>Control: the scan sees a stream whose mode is a variable or on the next line, and skips one that only creates.</summary>
    [Test] procedure ScanSeesAStream;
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
  STREAM_LIST  = 'tests\dltester\areas\v270lock27\stream-opens-allowed.tsv';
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

{ The line numbers of the streams one unit opens on a file that is there. }
function StreamOpens(const pText: string): TArray<Integer>;
begin
  Result:= nil;
  if not (pText.Contains('FileStream') or pText.Contains('StreamReader')) then Exit;
  var LCode: string:= CodeOnly(pText);
  for var LMatch: TMatch in TRegEx.Matches(LCode, '\b(T(Buffered)?FileStream|TStreamReader)\s*\.\s*Create\s*\([^;]*', [roIgnoreCase]) do
    if not LMatch.Value.Contains('fmCreate') or LMatch.Value.Contains('fmOpen') then
      Result:= Result + [LCode.Substring(0, LMatch.Index - 1).CountChar(#10) + 1];
end;

type
  TScan = reference to function(const pText: string): TArray<Integer>;

{ Compares pScan of every unit under src with a list of unit, number, reason; fails with every difference. }
procedure CheckAgainst(const pList: string; const pScan: TScan);
begin
  var LAllowed: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var LWrong: TStringList:= TStringList.Create;
  try
    for var LRow: string in TFile.ReadAllLines(TDLPaths.Repo(pList), TEncoding.ASCII) do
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
      var LReads: TArray<Integer>:= pScan(TFile.ReadAllText(LFile, TEncoding.ANSI));
      var LLimit: Integer:= 0;
      LAllowed.TryGetValue(LowerCase(LName), LLimit);
      LAllowed.Remove(LowerCase(LName));
      if Length(LReads) = LLimit then Continue;
      var LWhere: TArray<string>:= nil;
      for var LLine: Integer in LReads do LWhere:= LWhere + [LLine.ToString];
      LWrong.Add(Format('src\%s: %d found, %d allowed; lines %s', [LName, Length(LReads), LLimit, string.Join(' ', LWhere)]));
    end;
    for var LGone: string in LAllowed.Keys do LWrong.Add('no such unit any more: ' + LGone);
    Assert.IsTrue(LUnits > MIN_UNITS, 'units scanned: ' + LUnits.ToString);
    Assert.AreEqual(0, LWrong.Count, 'a source or settings file is read with TSourceFile (DRagLint.Core.Encoding); any other kind of file ' +
      'gets a row with its reason in ' + pList + ':'#13#10 + LWrong.Text);
  finally
    LWrong.Free;
    LAllowed.Free;
  end;
end;

procedure TDLV270DirectReadsTest.OnlyAllowedDirectReads;
begin
  CheckAgainst(ALLOWED_LIST, DirectReads);
end;

procedure TDLV270DirectReadsTest.OnlyAllowedStreams;
begin
  CheckAgainst(STREAM_LIST, StreamOpens);
end;

procedure TDLV270DirectReadsTest.ScanSeesAStream;
begin
  Assert.AreEqual(1, Integer(Length(StreamOpens('S:= TFileStream.Create(P, fmOpenRead or fmShareDenyNone);'))));
  Assert.AreEqual(1, Integer(Length(StreamOpens('S:= TFileStream.Create(P, LMode);'))), 'the mode is a variable');
  Assert.AreEqual(1, Integer(Length(StreamOpens('S:= TBufferedFileStream.Create(P,'#13#10'  fmOpenRead);'))), 'the mode is on the next line');
  Assert.AreEqual(1, Integer(Length(StreamOpens('R:= TStreamReader.Create(P, TEncoding.ANSI);'))));
  Assert.AreEqual(1, Integer(Length(StreamOpens('S:= TFileStream.Create(P, if B then fmOpenWrite else fmCreate);'))));
  Assert.AreEqual(0, Integer(Length(StreamOpens('S:= TFileStream.Create(P, fmCreate);'))), 'only creates');
  Assert.AreEqual(0, Integer(Length(StreamOpens('{ TFileStream.Create(P, fmOpenRead) }'))), 'a comment');
  Assert.AreEqual(3, StreamOpens('a;'#10'b;'#10'S:= TFileStream.Create(P, M);')[0], 'the line');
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
