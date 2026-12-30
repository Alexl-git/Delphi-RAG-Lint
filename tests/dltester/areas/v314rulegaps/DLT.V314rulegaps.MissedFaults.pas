unit DLT.V314rulegaps.MissedFaults;

/// <summary>The five rules of 2.13 about faults that no rule saw before, on the project tests\lint-project\missedfaults.</summary>
/// <remarks>A line marked // HIT must carry the rule of its unit; every other line must not. The unmarked routines are the counter-cases.
/// Category v314rulegaps.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the rules.</summary>
  [TestFixture]
  [Category('v314rulegaps')]
  TDLTV314MissedFaultsTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    function Run(const pMore: TArray<string>): string;
    procedure CheckUnit(const pRule, pUnit: string);
  public
    /// <summary>Copies and indexes the project once and runs lint-all with the rules named.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>index-check-admits-count reports a list, two arrays, an own count, a turned comparison and one condition; silent for the right bounds,
    /// an insertion, an index from 1, a text, a second test and an entry added in between.</summary>
    [Test]
    procedure IndexChecks;
    /// <summary>buffer-length-in-bytes reports Windows and RTL routines, the W form, a call inside another call and GetTextBuf; silent for Length, a
    /// division, a buffer of AnsiChar and routines that count bytes.</summary>
    [Test]
    procedure BufferLengths;
    /// <summary>move-one-element-too-many reports a count lowered afterwards, the length of the array and a stored number; silent for one less, a count
    /// lowered before, an insertion and a count that stays.</summary>
    [Test]
    procedure ShiftMoves;
    /// <summary>character-of-empty-string reports a comparison, the last character, CharInSet, case and an assignment; silent when the text was looked at or
    /// is never empty, for the start of a buffer and for an array.</summary>
    [Test]
    procedure EmptyTexts;
    /// <summary>unsigned-loop-wraps-at-zero reports a parameter, a Count and Pred; silent for a signed counter, a tested or fixed number and an end without
    /// a subtraction.</summary>
    [Test]
    procedure UnsignedLoops;
    /// <summary>The messages name the index, the count and what to write.</summary>
    [Test]
    procedure Messages;
    /// <summary>The rules find the same lines in one file without an index.</summary>
    [Test]
    procedure WithoutIndex;
    /// <summary>A lint-all without --enable reports the rules that are on and none of those that are off.</summary>
    [Test]
    procedure DefaultsOfTheRules;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA         = 'v314rulegaps';
  FIXTURE      = 'tests\lint-project\missedfaults';
  RULE_CHECK   = 'index-check-admits-count';
  RULE_BUFFER  = 'buffer-length-in-bytes';
  RULE_MOVE    = 'move-one-element-too-many';
  RULE_EMPTY   = 'character-of-empty-string';
  RULE_LOOP    = 'unsigned-loop-wraps-at-zero';
  ALL_RULES: array[0..4] of string = (RULE_CHECK, RULE_BUFFER, RULE_MOVE, RULE_EMPTY, RULE_LOOP);
  ALL_UNITS: array[0..4] of string = ('uChecks', 'uBuffers', 'uMoves', 'uEmpty', 'uLoops');
  ON_RULES : array[0..2] of string = (RULE_CHECK, RULE_BUFFER, RULE_MOVE);
  OFF_RULES: array[0..1] of string = (RULE_EMPTY, RULE_LOOP);
  MARK_HIT     = '// HIT';
  SHOWN_CHARS  = 200;
/// <summary>The findings of pRule as `unit:line`, sorted, each once; pMessages gets their messages, one per line.</summary>
function FindingLines(const pJson, pRule: string; out pMessages: string): string;
begin
  pMessages:= '';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Lines: TList<string>:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
    begin
      if F.GetValue<string>('rule', '') <> pRule then Continue;
      pMessages:= pMessages + F.GetValue<string>('message', '') + sLineBreak;
      var Line: string:= Format('%s:%.4d', [TPath.GetFileNameWithoutExtension(F.GetValue<string>('file_path', '')), F.GetValue<Integer>('start_line', 0)]);
      if not Lines.Contains(Line) then Lines.Add(Line);
    end;
    Lines.Sort;
    Result:= string.Join(' ', Lines.ToArray);
  finally
    Lines.Free;
    Doc.Free;
  end;
end;

/// <summary>The marked lines of pUnit, in the form of FindingLines.</summary>
function MarkedLines(const pUnit: string): string;
begin
  Result:= '';
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].EndsWith(MARK_HIT) then Result:= Trim(Format('%s %s:%.4d', [Result, pUnit, I + 1]));
  Assert.IsTrue(Result <> '', pUnit + ' has marks');
end;

function TDLTV314MissedFaultsTest.Run(const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--library-db', 'none', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
  Result:= TDLEngine.Run(Arguments + pMore, FWork).StdOut;
end;

procedure TDLTV314MissedFaultsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
  FAll:= Run(['--enable', string.Join(',', ALL_RULES)]);
end;

procedure TDLTV314MissedFaultsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV314MissedFaultsTest.CheckUnit(const pRule, pUnit: string);
begin
  var Texts: string;
  Assert.AreEqual(MarkedLines(pUnit), FindingLines(FAll, pRule, Texts), pRule + ': lint-all');
end;

procedure TDLTV314MissedFaultsTest.IndexChecks;
begin
  // positive-control: index-check-admits-count
  CheckUnit(RULE_CHECK, 'uChecks');
end;

procedure TDLTV314MissedFaultsTest.BufferLengths;
begin
  // positive-control: buffer-length-in-bytes
  CheckUnit(RULE_BUFFER, 'uBuffers');
end;

procedure TDLTV314MissedFaultsTest.ShiftMoves;
begin
  // positive-control: move-one-element-too-many
  CheckUnit(RULE_MOVE, 'uMoves');
end;

procedure TDLTV314MissedFaultsTest.EmptyTexts;
begin
  // positive-control: character-of-empty-string
  CheckUnit(RULE_EMPTY, 'uEmpty');
end;

procedure TDLTV314MissedFaultsTest.UnsignedLoops;
begin
  // positive-control: unsigned-loop-wraps-at-zero
  CheckUnit(RULE_LOOP, 'uLoops');
end;

procedure TDLTV314MissedFaultsTest.Messages;
begin
  var Texts: string;
  FindingLines(FAll, RULE_CHECK, Texts);
  Assert.Contains(Texts, 'The check lets Index = FList.Count through, and FList[Index] in line 31 fails for it: the last index is FList.Count - 1. ' +
    'Write Index >= FList.Count');
  Assert.Contains(Texts, 'Write I < L.Count');
  FindingLines(FAll, RULE_BUFFER, Texts);
  Assert.Contains(Texts, 'GetModuleFileName counts characters, and SizeOf(Buf) is a number of bytes');
  FindingLines(FAll, RULE_MOVE, Texts);
  Assert.Contains(Texts, 'Write (FCount - Index - 1)');
  FindingLines(FAll, RULE_EMPTY, Texts);
  Assert.Contains(Texts, 'Test Path <> '''' first');
  FindingLines(FAll, RULE_LOOP, Texts);
  Assert.Contains(Texts, 'For L.Count = 0 this loop ends at -1');
end;

procedure TDLTV314MissedFaultsTest.WithoutIndex;
begin
  for var I: Integer:= 0 to High(ALL_RULES) do
  begin
    var Texts: string;
    var Found: string:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'src\' + ALL_UNITS[I] + '.pas'), '--rule', ALL_RULES[I], '--json', '--library-db', 'none',
      '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
    Assert.AreEqual(MarkedLines(ALL_UNITS[I]), FindingLines(Found, ALL_RULES[I], Texts), ALL_RULES[I]);
  end;
end;

// positive-control: the other tests see the findings of the same project with the rules named
procedure TDLTV314MissedFaultsTest.DefaultsOfTheRules;
begin
  var Texts: string;
  var Plain: string:= Run([]);
  for var R: string in OFF_RULES do Assert.AreEqual('', FindingLines(Plain, R, Texts), R);
  for var R: string in ON_RULES do Assert.AreEqual(FindingLines(FAll, R, Texts), FindingLines(Plain, R, Texts), R);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314MissedFaultsTest);

end.