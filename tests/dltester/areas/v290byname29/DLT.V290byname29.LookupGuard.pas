unit DLT.V290byname29.LookupGuard;

/// <summary>2.9 BYNAME29. A lint rule that asks the index of the project for a type, routine or constant by its bare name
/// gets every declaration of that name, also those of units the linted file does not use. One unrelated unit then silences the
/// rule or makes it report wrongly. This guard reads the sources of the rules and names each such lookup that does not go
/// through DRagLint.Lint.InReach.</summary>
/// <remarks>by-name-lookups.txt beside this unit lists the lookups that may stay, each with its reason. Counted per routine,
/// so an edit elsewhere in the unit changes nothing. Lookups in the index of the library are not counted: its names are not
/// written by the project. Category v290byname29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Reads src\lint and src\diagnostics; needs no engine.</summary>
  [TestFixture]
  [Category('v290byname29')]
  TDLTV290LookupGuardTest = class
  public
    /// <summary>No rule unit has a lookup by bare name that the list does not name with its number and its reason.</summary>
    [Test] procedure EveryLookupIsInReachOrListed;
    /// <summary>The guard sees a bare lookup, and none in a routine that asks InReach, in a comment or in the library.</summary>
    [Test] procedure TheGuardSeesANewLookup;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DLT.Paths;

const
  LIST_FILE = 'tests\dltester\areas\v290byname29\by-name-lookups.txt';
  HELPER_UNIT = 'DRagLint.Lint.InReach.pas';
  FOLDERS: array[0..1] of string = ('src\lint', 'src\diagnostics');
  VERDICTS: array[0..2] of string = ('harmless -- ', 'limit -- ', 'later -- ');
  SEPARATOR = ' | ';
  LIST_FIELDS = 4;
  RX_LOOKUP = '(?i)([\w\]\[).]*?)\.?\b(?:FindSymbolsByExactName|FindSymbolsByNameAnyCase|FindSymbolsByNameOfKinds|FindSymbolByExactNameAnywhere'
    + '|FindSymbolsByPrefix|FindSymbolsFuzzy|ResolveTypeNameToClass|ResolveTypeCategory|FindCallersByName)\s*\(|\bname\s*=\s*:\w|\bname\s*=\s*\?'
    + '|LOWER\((?:\w+\.)?name\)\s*=';
  RX_HELPER = '(?i)\b(?:InReach|NamedInReach|BareInReach|CategoryInReach|ClassInReach|TypesMeant)\s*\(';
  RX_ROUTINE = '(?i)^\s*(?:class\s+)?(?:procedure|function|constructor|destructor)\s+([\w.]+)';
  RX_TEXT_OR_COMMENT = '(''(?:[^''\r\n]|'''')*'')|\{[^}]*\}|//[^\r\n]*';

{ The implementation part without its comments. }
function CodeOf(const pSource: string): string;
begin
  var Start: TMatch:= TRegEx.Match(pSource, '(?im)^implementation\b');
  if not Start.Success then Exit('');
  var Parts: TStringBuilder:= TStringBuilder.Create;
  try
    var Body: string:= pSource.Substring(Start.Index - 1);
    var Done: Integer:= 0;
    for var Match: TMatch in TRegEx.Matches(Body, RX_TEXT_OR_COMMENT) do
    begin
      Parts.Append(Body, Done, Match.Index - 1 - Done);
      if Match.Value.StartsWith('''') then Parts.Append(Match.Value);
      Done:= Match.Index - 1 + Match.Length;
    end;
    Result:= Parts.ToString + Body.Substring(Done);
  finally
    Parts.Free;
  end;
end;

{ Adds 'unit | routine' with the number of its lookups that no helper of InReach judges. }
procedure CountLookups(const pUnit, pSource: string; const pOpen: TDictionary<string, Integer>);
begin
  var Found: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Judged: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    var Key: string:= pUnit + SEPARATOR;
    for var Line: string in CodeOf(pSource).Split([#13#10]) do
    begin
      var Head: TMatch:= TRegEx.Match(Line, RX_ROUTINE);
      if Head.Success then Key:= pUnit + SEPARATOR + Head.Groups[1].Value;
      var Count: Integer;
      for var Match: TMatch in TRegEx.Matches(Line, RX_LOOKUP) do
        if (Match.Groups.Count < 2) or not ContainsText(Match.Groups[1].Value, 'Lib') then
        begin
          Found.TryGetValue(Key, Count);
          Found.AddOrSetValue(Key, Count + 1);
        end;
      Judged.TryGetValue(Key, Count);
      Judged.AddOrSetValue(Key, Count + TRegEx.Matches(Line, RX_HELPER).Count);
    end;
    for var Pair: TPair<string, Integer> in Found do
      if Pair.Value > Judged[Pair.Key] then pOpen.AddOrSetValue(Pair.Key, Pair.Value - Judged[Pair.Key]);
  finally
    Judged.Free;
    Found.Free;
  end;
end;

procedure TDLTV290LookupGuardTest.EveryLookupIsInReachOrListed;
begin
  var Open: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Faults: TStringList:= TStringList.Create;
  try
    for var Folder: string in FOLDERS do
      for var FileName: string in TDirectory.GetFiles(TPath.Combine(TDLPaths.RepoRoot, Folder), '*.pas', TSearchOption.soAllDirectories) do
        if not SameText(ExtractFileName(FileName), HELPER_UNIT) then
          CountLookups(ChangeFileExt(ExtractFileName(FileName), '').Replace('DRagLint.', ''), TFile.ReadAllText(FileName), Open);
    Assert.IsTrue(Open.Count > 0, 'no lookup found at all: the guard reads nothing');
    for var Line: string in TFile.ReadAllLines(TPath.Combine(TDLPaths.RepoRoot, LIST_FILE)) do
    begin
      if Line.StartsWith('#') or (Trim(Line) = '') then Continue;
      var Fields: TArray<string>:= Line.Split([SEPARATOR]);
      var Reasoned: Boolean:= False;
      if Length(Fields) = LIST_FIELDS then
        for var Verdict: string in VERDICTS do Reasoned:= Reasoned or Fields[LIST_FIELDS - 1].StartsWith(Verdict);
      if not Reasoned then
      begin
        Faults.Add('not "unit | routine | number | harmless, limit or later -- reason": ' + Line);
        Continue;
      end;
      var Key: string:= Fields[0] + SEPARATOR + Fields[1];
      var Count: Integer:= 0;
      Open.TryGetValue(Key, Count);
      if Count < StrToInt(Fields[2]) then Faults.Add(Format('%s: the list says %s, the source has %d: correct the list', [Key, Fields[2], Count]));
      if Count > StrToInt(Fields[2]) then Continue;
      Open.Remove(Key);
    end;
    for var Pair: TPair<string, Integer> in Open do
      Faults.Add(Format('%s: %d lookup(s) by bare name. Ask DRagLint.Lint.InReach which of the answers the file can see, or list them with a reason in %s',
        [Pair.Key, Pair.Value, LIST_FILE]));
    Faults.Sort;
    Assert.AreEqual('', Faults.Text);
  finally
    Faults.Free;
    Open.Free;
  end;
end;

procedure TDLTV290LookupGuardTest.TheGuardSeesANewLookup;
const
  SOURCE = 'unit X;'#13#10'interface'#13#10'implementation'#13#10
    + 'procedure TRun.Bare;'#13#10'begin'#13#10'  A:= FStore.FindSymbolsByExactName(N);'#13#10'end;'#13#10
    + 'procedure Judged;'#13#10'begin'#13#10'  A:= InReach(FStore, F, FStore.FindSymbolsByExactName(N));'#13#10'end;'#13#10
    + 'procedure Comment;'#13#10'begin'#13#10'  { FStore.FindSymbolsByExactName(N) }'#13#10'end;'#13#10
    + 'procedure Library;'#13#10'begin'#13#10'  A:= FLib.FindSymbolsByExactName(N);'#13#10'end;'#13#10
    + 'procedure Query;'#13#10'begin'#13#10'  Q.SQL.Text:= ''SELECT id FROM symbols WHERE name = :n'';'#13#10'end;'#13#10'end.';
begin
  var Open: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    CountLookups('X', SOURCE, Open);
    Assert.AreEqual<Integer>(2, Open.Count);
    Assert.IsTrue(Open.ContainsKey('X | TRun.Bare'), 'a lookup through the store');
    Assert.IsTrue(Open.ContainsKey('X | Query'), 'a lookup in SQL');
  finally
    Open.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290LookupGuardTest);

end.
