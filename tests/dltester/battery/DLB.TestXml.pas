unit DLB.TestXml;

/// <summary>Reads the NUnit XML of a tester and the skip lines of its stderr.</summary>
/// <remarks>DUnitX has no Assert.Ignore: a skip is Assert.Pass(reason), which the XML shows as a plain Success, so DLT.RunLogger names each one on
/// stderr ("DLT.Skip: Fixture.Test TAB reason"). Only the two together tell a pass from a skip. Pure functions.</remarks>

interface

type
  /// <summary>PASS, FAIL or SKIP of one test.</summary>
  TDLBVerdict = (tvPass, tvFail, tvSkip);

  /// <summary>One test case.</summary>
  TDLBTestCase = record
    /// <summary>Fixture and test.</summary>
    Name: string;
    /// <summary>The verdict.</summary>
    Verdict: TDLBVerdict;
    /// <summary>The result word of the XML.</summary>
    Outcome: string;
    /// <summary>Failure message or skip reason, on one line.</summary>
    Text: string;
  end;

  /// <summary>The parser.</summary>
  TDLBTestXml = class
  public
    /// <summary>All test cases of a result file.</summary>
    /// <param name="pXml">XML text.</param>
    /// <param name="pErr">stderr text of the same run.</param>
    /// <returns>In file order. The planted ignored test passes only when it was Ignored; any other ignored test fails.</returns>
    class function Cases(const pXml, pErr: string): TArray<TDLBTestCase>; static;
    /// <summary>Whether the file was written to its end.</summary>
    /// <param name="pXml">XML text.</param>
    /// <returns>False for a file cut off by a crash.</returns>
    class function Complete(const pXml: string): Boolean; static;
    /// <summary>How many tests were skipped for which reason.</summary>
    /// <param name="pCases">Test cases of one or many shards.</param>
    /// <returns>Lines 'count x reason', the most frequent first; empty when nothing was skipped.</returns>
    class function SkipReasons(const pCases: TArray<TDLBTestCase>): TArray<string>; static;
  end;

const
  /// <summary>The one test that must be Ignored: the parity gate checks that it can see an [Ignore].</summary>
  DLB_PLANTED_IGNORED = 'TDLParityPlantedTest.PlantedIgnored';
  /// <summary>DLT.RunLogger.DLT_SKIP_PREFIX, kept here because the driver does not link the tester units.</summary>
  DLB_SKIP_PREFIX = 'DLT.Skip: ';

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults;

const
  TAG_SUITE = '<test-suite';
  TAG_SUITE_END = '</test-suite>';
  TAG_CASE = '<test-case';
  TAG_CASE_END = '</test-case>';
  TAG_MESSAGE = '<message';
  TAG_MESSAGE_END = '</message>';
  MAX_UTF16_UNIT = $FFFF;
  ENTITY_NAMES: array[0..4] of string = ('lt', 'gt', 'quot', 'apos', 'amp');
  ENTITY_TEXT: array[0..4] of string = ('<', '>', '"', '''', '&');

{ The character an entity stands for; pName is the text between '&' and ';'. }
function EntityText(const pName: string): string;
begin
  if pName.StartsWith('#') then
  begin
    var Code: Integer:= StrToInt(pName.Substring(1).ToLower.Replace('x', '$'));
    Exit(if Code > MAX_UTF16_UNIT then Char.ConvertFromUtf32(Code) else Char(Code));
  end;
  Result:= ENTITY_TEXT[IndexStr(pName, ENTITY_NAMES)];
end;

{ The text without CDATA marks and entities. One pass: '&amp;#39;' is the text '&#39;', not an apostrophe. }
function Decode(const pText: string): string;
begin
  var Raw: string:= pText.Replace('<![CDATA[', '').Replace(']]>', '');
  if Pos('&', Raw) = 0 then Exit(Raw);  // dl:ok pos-for-contains@9ba9 -- REVIEWED 2026-12-24 PSINFRA26: fast exit before the regex, reads as intended
  Result:= '';
  var From: Integer:= 1;
  for var M: TMatch in TRegEx.Matches(Raw, '&(#[xX][0-9A-Fa-f]{1,5}|#\d{1,6}|lt|gt|quot|apos|amp);') do
  begin
    Result:= Result + Copy(Raw, From, M.Index - From) + EntityText(M.Groups[1].Value);  // dl:ok concat-in-loop@790a -- REVIEWED 2026-12-24 PSINFRA26: a few hundred short entries at most, once per run
    From:= M.Index + M.Length;
  end;
  Result:= Result + Copy(Raw, From);
end;
function OneLine(const pText: string): string;
begin
  Result:= TRegEx.Replace(Decode(pText), '\s+', ' ').Trim;
end;

{ Position after the '>' that ends the tag at pFrom; a '>' inside a quoted value does not end it. }
function TagEnd(const pXml: string; pFrom: Integer): Integer;
begin
  Result:= pFrom;
  var Quoted: Boolean:= False;
  while Result <= Length(pXml) do
  begin
    var C: Char:= pXml[Result];
    if C = '"' then Quoted:= not Quoted;
    Inc(Result);
    if (C = '>') and not Quoted then Break;
  end;
end;

function Attr(const pTag, pName: string): string;
begin
  var P: Integer:= Pos(' ' + pName + '="', pTag);
  if P = 0 then Exit('');
  Inc(P, Length(pName) + Length(' ="'));
  Result:= Decode(Copy(pTag, P, Pos('"', pTag, P) - P));
end;

procedure ReadSkips(const pErr: string; pInto: TDictionary<string, string>);
begin
  for var L: string in pErr.Replace(#13, '').Split([#10]) do
    if L.StartsWith(DLB_SKIP_PREFIX) then
    begin
      var F: TArray<string>:= L.Substring(Length(DLB_SKIP_PREFIX)).Split([#9], 2);
      if Length(F) > 1 then pInto.AddOrSetValue(F[0], F[1]) else pInto.AddOrSetValue(F[0], '');
    end;
end;

function Judge(const pTag, pBody, pSuite: string; pSkips: TDictionary<string, string>): TDLBTestCase;
begin
  Result:= Default(TDLBTestCase);
  Result.Name:= Attr(pTag, 'name');
  if (pSuite <> '') and not Result.Name.StartsWith(pSuite + '.', True) then Result.Name:= pSuite + '.' + Result.Name;
  Result.Outcome:= Attr(pTag, 'result');
  var Ok: Boolean:= SameText(Result.Outcome, 'Success') or SameText(Attr(pTag, 'success'), 'True');
  if (Result.Name = DLB_PLANTED_IGNORED) or Result.Name.EndsWith('.' + DLB_PLANTED_IGNORED) then Ok:= Result.Outcome = 'Ignored';
  var Why: string;
  if not Ok then
  begin
    Result.Verdict:= tvFail;
    var P: Integer:= Pos(TAG_MESSAGE, pBody);
    if P = 0 then Exit;
    P:= TagEnd(pBody, P);
    Result.Text:= OneLine(Copy(pBody, P, Pos(TAG_MESSAGE_END, pBody, P) - P));
  end
  else if pSkips.TryGetValue(Result.Name, Why) then
  begin
    Result.Verdict:= tvSkip;
    Result.Text:= Why;
  end;
end;

class function TDLBTestXml.Complete(const pXml: string): Boolean;
begin
  Result:= pXml.TrimRight.EndsWith('</test-results>');
end;

class function TDLBTestXml.SkipReasons(const pCases: TArray<TDLBTestCase>): TArray<string>;
begin
  var Counts: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var C: TDLBTestCase in pCases do
    begin
      if C.Verdict <> tvSkip then Continue;
      var Why: string:= if C.Text.Trim = '' then '(no reason given)' else C.Text.Trim;
      var N: Integer:= 0;
      Counts.TryGetValue(Why, N);
      Counts.AddOrSetValue(Why, N + 1);
    end;
    var Rows: TArray<TPair<string, Integer>>:= Counts.ToArray;
    TArray.Sort<TPair<string, Integer>>(Rows, TComparer<TPair<string, Integer>>.Construct(
      function(const pA, pB: TPair<string, Integer>): Integer
      begin
        Result:= pB.Value - pA.Value;
        if Result = 0 then Result:= CompareStr(pA.Key, pB.Key);
      end));
    Result:= nil;
    for var R: TPair<string, Integer> in Rows do Result:= Result + [Format('%5d x %s', [R.Value, R.Key])];
  finally
    Counts.Free;
  end;
end;

class function TDLBTestXml.Cases(const pXml, pErr: string): TArray<TDLBTestCase>;  // dl:ok method-order@8a56 -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  var Found: TList<TDLBTestCase>:= TList<TDLBTestCase>.Create;
  var Suites: TStack<string>:= TStack<string>.Create;
  var Skips: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    ReadSkips(pErr, Skips);
    var P: Integer:= Pos('<', pXml);
    while P > 0 do
    begin
      var Next: Integer:= TagEnd(pXml, P);
      var Tag: string:= Copy(pXml, P, Next - P);
      if Tag.StartsWith(TAG_SUITE_END) then
      begin
        if Suites.Count > 0 then Suites.Pop;
      end
      else if Tag.StartsWith(TAG_SUITE) then
      begin
        if not Tag.EndsWith('/>') then Suites.Push(Attr(Tag, 'name'));
      end
      else if Tag.StartsWith(TAG_CASE) then
      begin
        var Body: string:= '';
        if not Tag.EndsWith('/>') then
        begin
          var E: Integer:= Pos(TAG_CASE_END, pXml, Next);
          if E = 0 then E:= Length(pXml) + 1;
          Body:= Copy(pXml, Next, E - Next);
          Next:= E;
        end;
        Found.Add(Judge(Tag, Body, if Suites.Count > 0 then Suites.Peek else '', Skips));
      end;
      P:= Pos('<', pXml, Next);
    end;
    Result:= Found.ToArray;
  finally
    Skips.Free;
    Suites.Free;
    Found.Free;
  end;
end;

end.
