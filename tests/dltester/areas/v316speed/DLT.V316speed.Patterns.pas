unit DLT.V316speed.Patterns;

/// <summary>The class functions of TNameRegEx keep their compiled patterns: same answers as TRegEx, one compilation for many calls,
/// and no two searches with one compiled pattern at a time.</summary>
/// <remarks>New contract, no PowerShell twin. Category v316speed.</remarks>

interface

uses
  System.RegularExpressions,
  DUnitX.TestFramework;

type
  /// <summary>The kept patterns against TRegEx.</summary>
  [TestFixture]
  [Category('v316speed')]
  TDLTV316speedPatternsTest = class
  strict private
    function Bracketed(const pMatch: TMatch): string;
  public
    /// <summary>A hundred searches with one pattern compile it once; the same pattern with other options is another one.</summary>
    [Test] procedure OnePatternIsCompiledOnce;
    /// <summary>IsMatch, Match, Matches, Replace and Split answer as TRegEx does, call after call.</summary>
    [Test] procedure SameAnswersAsTRegEx;
    /// <summary>A match that was found goes on with NextMatch although the same pattern is searched meanwhile.</summary>
    [Test] procedure NextMatchIsNotDisturbed;
    /// <summary>The routine that makes the new text of a replacement searches with the same pattern.</summary>
    [Test] procedure EvaluatorSearchesToo;
    /// <summary>A named group of a kept collection is found after other searches.</summary>
    [Test] procedure NamedGroupsStay;
    /// <summary>A text that is no pattern raises each time and blocks nothing.</summary>
    [Test] procedure BadPatternRaisesEachTime;
    /// <summary>Eight threads search with the same patterns.</summary>
    [Test] procedure ThreadsDoNotMeet;
    /// <summary>More patterns than are kept: the answers stay right.</summary>
    [Test] procedure ManyPatterns;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressionsCore,
  System.Threading,
  DRagLint.Core.DelphiName;

const
  WORD_NUMBER = '\b([A-Z]\w*)\s*:=\s*(\d+)';
  SAMPLE      = 'Alpha:= 1; Beta := 22; gamma:= 333; ' + #$00C4 + 'nderung:= 4; Delta:= x';
  PLAIN       = 'Alpha:= 1; Beta := 22; gamma:= 333; Delta:= x';

{ All matches with their groups in one text. }
function Said(const pMatches: TMatchCollection): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    for var M: TMatch in pMatches do
      for var I: Integer:= 0 to M.Groups.Count - 1 do Text.AppendFormat('%d/%d=%s|', [M.Index, M.Groups[I].Index, M.Groups[I].Value]);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

procedure TDLTV316speedPatternsTest.OnePatternIsCompiledOnce;
const
  PATTERN = 'speed316\s+once\b';
begin
  var Before: Integer:= KeptPatternsCompiled;
  for var I: Integer:= 1 to 100 do Assert.AreEqual(Odd(I), TNameRegEx.IsMatch(if Odd(I) then 'a speed316  once' else 'nothing', PATTERN));
  Assert.AreEqual(Before + 1, KeptPatternsCompiled, 'compiled once');
  for var I: Integer:= 1 to 100 do Assert.IsTrue(TNameRegEx.IsMatch('SPEED316 ONCE', PATTERN, [roIgnoreCase]));
  Assert.IsFalse(TNameRegEx.IsMatch('SPEED316 ONCE', PATTERN), 'the options belong to the kept pattern');
  Assert.AreEqual(Before + 2, KeptPatternsCompiled, 'once more for other options');
  for var I: Integer:= 1 to 10 do
  begin
    var Own: TNameRegEx:= TNameRegEx.Create(PATTERN);
    Assert.IsTrue(Own.IsMatch('speed316 once'));
  end;
  Assert.AreEqual(Before + 2, KeptPatternsCompiled, 'an instance for one search takes the kept pattern');
end;

procedure TDLTV316speedPatternsTest.SameAnswersAsTRegEx;
begin
  var Long: string:= StringOfChar(' ', 5000) + PLAIN;
  for var Text: string in [PLAIN, 'no such thing', '', Long] do
  begin
    var Parts: string:= string.Join('~', TRegEx.Split(Text, ';\s*')); // dl:ok regex-created-in-loop@e232 -- the class function of the RTL is what the answer is compared with; four texts
    for var Round: Integer:= 1 to 40 do
    begin
      Assert.AreEqual(TRegEx.IsMatch(Text, WORD_NUMBER), TNameRegEx.IsMatch(Text, WORD_NUMBER));
      Assert.AreEqual(Said(TRegEx.Matches(Text, WORD_NUMBER)), Said(TNameRegEx.Matches(Text, WORD_NUMBER)));
      var Expected: TMatch:= TRegEx.Match(Text, WORD_NUMBER, [roIgnoreCase]);
      var Got: TMatch:= TNameRegEx.Match(Text, WORD_NUMBER, [roIgnoreCase]);
      Assert.AreEqual(Expected.Success, Got.Success);
      Assert.AreEqual(Expected.Index, Got.Index);
      Assert.AreEqual(Expected.Value, Got.Value);
      Assert.AreEqual(Expected.Groups.Count, Got.Groups.Count);
      Assert.AreEqual(TRegEx.Replace(Text, WORD_NUMBER, '$2=$1'), TNameRegEx.Replace(Text, WORD_NUMBER, '$2=$1'));
      Assert.AreEqual(Parts, string.Join('~', TNameRegEx.Split(Text, ';\s*')));
    end;
  end;
  Assert.AreEqual(2, TNameRegEx.Matches(SAMPLE, WORD_NUMBER).Count, 'Alpha and Beta');
  var Kept: TNameRegEx:= TNameRegEx.Create(WORD_NUMBER);
  var InPlain: string:= Said(TRegEx.Matches(PLAIN, WORD_NUMBER));
  for var Round: Integer:= 1 to 40 do { over the change from the kept pattern to one of its own }
  begin
    Assert.AreEqual(InPlain, Said(Kept.Matches(PLAIN)), Format('search %d', [Round]));
    Assert.IsFalse(Kept.IsMatch('none'));
  end;
end;

procedure TDLTV316speedPatternsTest.NextMatchIsNotDisturbed;
begin
  var Names: TArray<string>:= nil;
  var M: TMatch:= TNameRegEx.Match(PLAIN, WORD_NUMBER, [roIgnoreCase]);
  while M.Success do
  begin
    Names:= Names + [M.Groups[1].Value];
    Assert.IsTrue(TNameRegEx.IsMatch('zzz:= 9', WORD_NUMBER, [roIgnoreCase]));
    Assert.AreEqual(1, TNameRegEx.Matches('zzz:= 9', WORD_NUMBER, [roIgnoreCase]).Count);
    M:= M.NextMatch;
  end;
  Assert.AreEqual('Alpha Beta gamma', string.Join(' ', Names));
end;

const
  DIGITS = '\d+';

function TDLTV316speedPatternsTest.Bracketed(const pMatch: TMatch): string;
begin
  Result:= '<' + TNameRegEx.Matches('x' + pMatch.Value + 'y', DIGITS)[0].Value + '>';
end;

procedure TDLTV316speedPatternsTest.EvaluatorSearchesToo;
begin
  for var Round: Integer:= 1 to 3 do
    Assert.AreEqual('a<1>b<22>', TNameRegEx.Replace('a1b22', DIGITS, Bracketed));
end;

procedure TDLTV316speedPatternsTest.NamedGroupsStay;
const
  PATTERN = '(?<name>[a-z]+)=(?<value>\d+)';
begin
  var Found: TMatchCollection:= TNameRegEx.Matches('one=1 two=2', PATTERN);
  for var I: Integer:= 1 to 5 do TNameRegEx.Matches('other=99', PATTERN);
  Assert.AreEqual('two', Found[1].Groups['name'].Value);
  Assert.AreEqual('1', Found[0].Groups['value'].Value);
end;

procedure TDLTV316speedPatternsTest.BadPatternRaisesEachTime;
begin
  for var I: Integer:= 1 to 3 do
  begin
    Assert.WillRaise(procedure begin TNameRegEx.IsMatch('a', '(a'); end, ERegularExpressionError, 'IsMatch');
    Assert.WillRaise(procedure begin TNameRegEx.Match('a', '(a', [roCompiled]); end, ERegularExpressionError, 'Match');
  end;
  Assert.IsTrue(TNameRegEx.IsMatch('a', '(a)'));
end;

procedure TDLTV316speedPatternsTest.ThreadsDoNotMeet;
const
  WORKERS = 8;
  ROUNDS  = 2000;
begin
  var Wrong: Integer:= 0;
  var Done : Integer:= 0;
  TParallel.For(1, WORKERS,
    procedure(Worker: Integer)
    begin
      var Text: string:= Format('Name%d:= %d; Other:= %d', [Worker, Worker * 1000, Worker]);
      for var Round: Integer:= 1 to ROUNDS do
      begin
        var Found: TMatchCollection:= TNameRegEx.Matches(Text, WORD_NUMBER);
        if (Found.Count <> 2) or (Found[0].Groups[2].Value <> IntToStr(Worker * 1000)) or (Found[1].Groups[2].Value <> IntToStr(Worker)) then AtomicIncrement(Wrong);
        if TNameRegEx.IsMatch(Text, 'Name' + IntToStr(Worker + 1) + ':') then AtomicIncrement(Wrong);
        if TNameRegEx.Match(Text, WORD_NUMBER).Groups[1].Value <> 'Name' + IntToStr(Worker) then AtomicIncrement(Wrong);
        AtomicIncrement(Done);
      end;
    end);
  Assert.AreEqual(WORKERS * ROUNDS, Done, 'positive control: rounds done');
  Assert.AreEqual(0, Wrong, 'answers of another thread');
end;

procedure TDLTV316speedPatternsTest.ManyPatterns;
const
  PATTERNS = 5000;
begin
  for var I: Integer:= 1 to PATTERNS do
  begin
    var Name: string:= Format('Speed%d', [I]);
    if not TNameRegEx.IsMatch('a ' + Name + ' b', '\b' + Name + '\b') or TNameRegEx.IsMatch('a ' + Name + '0 b', '\b' + Name + '\b') then Assert.Fail(Name);
  end;
  Assert.IsTrue(TNameRegEx.IsMatch(PLAIN, WORD_NUMBER));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316speedPatternsTest);

end.
