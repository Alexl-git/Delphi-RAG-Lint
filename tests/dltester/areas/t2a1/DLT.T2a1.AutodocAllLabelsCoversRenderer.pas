unit DLT.T2a1.AutodocAllLabelsCoversRenderer;

/// <summary>DRagLint.Doc.SharedFacts.ALL_LABELS must not drift from the fact labels DRagLint.Doc.Regions actually renders:
/// every emitted label is registered (or on the exemption list), every registration is still emitted (or legacy), exempt
/// bare words are emitted and not registered, legacy labels are registered and not emitted, the replacement label is both.</summary>
/// <remarks>Twin of tests\autotest\run_autodoc_all_labels_covers_renderer.ps1 (16 checks -> 16 tests, same expectations). The
/// PowerShell lib's comment lexer (offset-preserving NoComments projection) is re-implemented in this unit; the two source
/// files are read from the repo tree. Comparisons are case-insensitive like PowerShell -contains / -eq. Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections;

type
  /// <summary>run_autodoc_all_labels_covers_renderer.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@0c17 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2a1')]
  TDLT2a1AutodocAllLabelsCoversRendererTest = class
  strict private
    FEmitted: TArray<string>;
    FRegistered: TArray<string>;
    FSynthetic: TArray<string>;
    FSyntheticReg: TArray<string>;
    function NoComments(const pText: string): string;
    function Canonical(const pLiteral: string): string;
    function EmittedLabels(const pPascal: string): TArray<string>;
    function RegisteredLabels(const pPascal: string): TArray<string>;
    function Covers(const pReg, pEmit: string): Boolean;
    function Has(const pItems: TArray<string>; const pValue: string): Boolean;
    function ExemptBareWords: TArray<string>;
    function LegacyLabels: TArray<string>;
  public
    /// <summary>Scans the synthetic controls and the two real source files.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>P1 the extractor finds a planted AppendFact label.</summary>
    [Test] procedure P1AppendFactLabel;
    /// <summary>P1 the extractor finds a planted Format label, cut at its first %.</summary>
    [Test] procedure P1FormatLabelCutAtPercent;
    /// <summary>P1 the extractor finds both RefVerb:= literals.</summary>
    [Test] procedure P1BothRefVerbLiterals;
    /// <summary>P1 the extractor finds both RWLine:= literals.</summary>
    [Test] procedure P1BothRwLineLiterals;
    /// <summary>P1 the extractor finds both arms of a RefVerb:= if-expression.</summary>
    [Test] procedure P1BothIfExpressionArms;
    /// <summary>P1 the extractor cuts a label at " -- ".</summary>
    [Test] procedure P1CutAtDoubleDash;
    /// <summary>N1 a label inside a comment is not collected.</summary>
    [Test] procedure N1CommentedLabelsIgnored;
    /// <summary>N1 the synthetic yields exactly the 9 planted labels.</summary>
    [Test] procedure N1ExactlyNinePlanted;
    /// <summary>P2 the ALL_LABELS reader finds every literal in the array and nothing else.</summary>
    [Test] procedure P2RegisteredReader;
    /// <summary>E0 the renderer scan found labels at all.</summary>
    [Test] procedure E0RendererLabelsFound;
    /// <summary>E0 the ALL_LABELS array was found and is non-empty.</summary>
    [Test] procedure E0AllLabelsFound;
    /// <summary>E1 every emitted label is registered or exempt.</summary>
    [Test] procedure E1EveryEmittedRegistered;
    /// <summary>E2 every registered label is still emitted (no stale registration).</summary>
    [Test] procedure E2NoStaleRegistration;
    /// <summary>E3 every exempt bare word is emitted and not registered.</summary>
    [Test] procedure E3ExemptionIsLive;
    /// <summary>E4 every legacy label is registered and not emitted.</summary>
    [Test] procedure E4LegacyRetirementIsLive;
    /// <summary>E5 CONTROL the replacement label is both emitted and registered.</summary>
    [Test] procedure E5ReplacementLabelBoth;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  SITE_RX = '(?:AppendFact\(|Lines\.Add\(|RefVerb\s*:=|RWLine\s*:=(?:\s*RWLine\s*\+)?)\s*(?:Format\()?\s*''([^'']*)''';
  IFEXPR_RX = '(?:RefVerb|RWLine)\s*:=\s*if\b[^;]*?\bthen\s*''([^'']*)''\s*else\s*''([^'']*)''';
  ALL_LABELS_RX = 'ALL_LABELS\s*:\s*array\s*\[[^\]]*\]\s*of\s*string\s*=\s*\(([^;]*)\)\s*;';

  SYNTHETIC = '''
procedure Render;
begin
  { AppendFact('Ghost in brace: ' + X); }
  // AppendFact('Ghost in slashes: ' + X);
  (* AppendFact('Ghost in paren: ' + X); *)
  AppendFact('Planted label: ' + EscXml(X));
  Lines.Add(Format('Planted count %d of %d', [A, B]));
  if C then RefVerb:= 'Planted verb: ' else RefVerb:= 'Other verb: ';
  RefVerb:= if D then 'Planted ifexpr then: ' else 'Planted ifexpr else: ';
  RWLine:= 'Planted reads: ' + R;
  RWLine:= RWLine + 'Planted writes: ' + W;
  Lines.Add('Planted marker -- touches ' + T);
end;
''';

  SYNTHETIC_CONST = '''
  { the comment quotes 'Not a label:' and 'Nor this:' }
  ALL_LABELS: array[0..2] of string = (
    'Alpha:', 'Beta:',
    'Gamma ');
  OTHER: array[0..0] of string = ('Delta:');
''';

function TDLT2a1AutodocAllLabelsCoversRendererTest.NoComments(const pText: string): string;
begin
  // Offset-preserving: comments blanked (CR/LF kept), string literals KEPT, {$..} and (*$..*) directives kept.
  var N: Integer:= Length(pText);
  var Buf: TArray<Char>;
  SetLength(Buf, N);
  var I: Integer:= 0;
  while I < N do
  begin
    var C: Char:= pText[I + 1];
    var J: Integer:= -1;
    var IsDir: Boolean:= False;
    if C = '{' then
    begin
      IsDir:= (I + 1 < N) and (pText[I + 2] = '$');
      J:= pText.IndexOf('}', I);
      if J < 0 then J:= N - 1;
    end
    else if (C = '(') and (I + 1 < N) and (pText[I + 2] = '*') then
    begin
      IsDir:= (I + 2 < N) and (pText[I + 3] = '$');
      J:= pText.IndexOf('*)', I + 2);
      if J < 0 then J:= N - 2;
      Inc(J);
    end;
    if J >= 0 then
    begin
      for var K: Integer:= I to J do
        Buf[K]:= (if IsDir or (pText[K + 1] = #13) or (pText[K + 1] = #10) then pText[K + 1] else ' ');
      I:= J + 1;
    end
    else if (C = '/') and (I + 1 < N) and (pText[I + 2] = '/') then
    begin
      var K: Integer:= I;
      while (K < N) and (pText[K + 1] <> #13) and (pText[K + 1] <> #10) do
      begin
        Buf[K]:= ' ';
        Inc(K);
      end;
      I:= K;
    end
    else if C = '''' then
    begin
      J:= pText.IndexOf('''', I + 1);
      if J < 0 then J:= N - 1;
      for var K: Integer:= I to J do
        Buf[K]:= pText[K + 1];
      I:= J + 1;
    end
    else
    begin
      Buf[I]:= C;
      Inc(I);
    end;
  end;
  SetString(Result, PChar(@Buf[0]), N);
end;

function TDLT2a1AutodocAllLabelsCoversRendererTest.Canonical(const pLiteral: string): string;
begin
  Result:= pLiteral;
  var P: Integer:= Result.IndexOf('%');
  if P >= 0 then
    Result:= Result.Substring(0, P);
  P:= Result.IndexOf(' -- ');
  if P >= 0 then
    Result:= Result.Substring(0, P);
end;

function TDLT2a1AutodocAllLabelsCoversRendererTest.Has(const pItems: TArray<string>; const pValue: string): Boolean;
begin
  Result:= False;
  for var S: string in pItems do
    if SameText(S, pValue) then
      Exit(True);
end;

function TDLT2a1AutodocAllLabelsCoversRendererTest.EmittedLabels(const pPascal: string): TArray<string>;
begin
  var Nc: string:= NoComments(pPascal);
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(Nc, SITE_RX) do
  begin
    var C: string:= Canonical(M.Groups[1].Value);
    if (C.Trim <> '') and not Has(Result, C) then
      Result:= Result + [C];
  end;
  for var M: TMatch in TRegEx.Matches(Nc, IFEXPR_RX) do
    for var G: Integer:= 1 to 2 do
    begin
      var C: string:= Canonical(M.Groups[G].Value);
      if (C.Trim <> '') and not Has(Result, C) then
        Result:= Result + [C];
    end;
end;

function TDLT2a1AutodocAllLabelsCoversRendererTest.RegisteredLabels(const pPascal: string): TArray<string>;
begin
  Result:= nil;
  var M: TMatch:= TRegEx.Match(NoComments(pPascal), ALL_LABELS_RX);
  if not M.Success then
    Exit;
  for var L: TMatch in TRegEx.Matches(M.Groups[1].Value, '''([^'']*)''') do
    if not Has(Result, L.Groups[1].Value) then
      Result:= Result + [L.Groups[1].Value];
end;

function TDLT2a1AutodocAllLabelsCoversRendererTest.Covers(const pReg, pEmit: string): Boolean;
begin
  Result:= SameText(pReg, pEmit) or SameText(pReg, pEmit.TrimRight);
end;

function TDLT2a1AutodocAllLabelsCoversRendererTest.ExemptBareWords: TArray<string>;
begin
  // the three bare-word markers deliberately NOT in ALL_LABELS (see the ALL_LABELS header in Doc.SharedFacts.pas)
  Result:= ['abstract', 'virtual', 'constructor'];
end;

function TDLT2a1AutodocAllLabelsCoversRendererTest.LegacyLabels: TArray<string>;
begin
  // registered, deliberately NOT emitted: 'Pure' (retired output, still a parse label), 'Used in classes:' (stored-only)
  Result:= ['Pure', 'Used in classes:'];
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.SetupFixture;
begin
  FSynthetic:= EmittedLabels(SYNTHETIC);
  FSyntheticReg:= RegisteredLabels(SYNTHETIC_CONST);
  FEmitted:= EmittedLabels(TFile.ReadAllText(TDLPaths.Repo('src\doc\DRagLint.Doc.Regions.pas'), TEncoding.ANSI));
  FRegistered:= RegisteredLabels(TFile.ReadAllText(TDLPaths.Repo('src\doc\DRagLint.Doc.SharedFacts.pas'), TEncoding.ANSI));
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.P1AppendFactLabel;
begin
  Assert.IsTrue(Has(FSynthetic, 'Planted label: '), 'P1 the extractor finds a planted AppendFact label; got: ' + string.Join(' | ', FSynthetic));
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.P1FormatLabelCutAtPercent;
begin
  Assert.IsTrue(Has(FSynthetic, 'Planted count '), 'P1 the extractor finds a planted Format label, cut at its first %');
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.P1BothRefVerbLiterals;
begin
  Assert.IsTrue(Has(FSynthetic, 'Planted verb: ') and Has(FSynthetic, 'Other verb: '), 'P1 the extractor finds both RefVerb:= literals');
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.P1BothRwLineLiterals;
begin
  Assert.IsTrue(Has(FSynthetic, 'Planted reads: ') and Has(FSynthetic, 'Planted writes: '), 'P1 the extractor finds both RWLine:= literals (plain and RWLine + ...)');
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.P1BothIfExpressionArms;
begin
  Assert.IsTrue(Has(FSynthetic, 'Planted ifexpr then: ') and Has(FSynthetic, 'Planted ifexpr else: '), 'P1 the extractor finds both arms of a RefVerb:= if-expression');
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.P1CutAtDoubleDash;
begin
  Assert.IsTrue(Has(FSynthetic, 'Planted marker'), 'P1 the extractor cuts a label at " -- "');
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.N1CommentedLabelsIgnored;
begin
  var Ghosts: string:= '';
  for var S: string in FSynthetic do
    if S.StartsWith('Ghost', True) then
      Ghosts:= Ghosts + S + ' | ';
  Assert.AreEqual('', Ghosts, 'N1 a label inside { }, // or (* *) is NOT collected');
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.N1ExactlyNinePlanted;
begin
  Assert.AreEqual<Integer>(9, Length(FSynthetic), 'N1 the synthetic yields exactly the 9 planted labels; got: ' + string.Join(' | ', FSynthetic));  // dl:ok magic-literal@f219 -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.P2RegisteredReader;
begin
  Assert.IsTrue((Length(FSyntheticReg) = 3) and Has(FSyntheticReg, 'Alpha:') and Has(FSyntheticReg, 'Beta:') and Has(FSyntheticReg, 'Gamma '),  // dl:ok magic-literal@38b9 -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
    'P2 the ALL_LABELS reader finds every literal in the array and nothing else; got: ' + string.Join(' | ', FSyntheticReg));
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.E0RendererLabelsFound;
begin
  Assert.IsTrue(Length(FEmitted) > 0, 'E0 the renderer scan found labels at all');
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.E0AllLabelsFound;
begin
  Assert.IsTrue(Length(FRegistered) > 0, 'E0 the ALL_LABELS array was found and is non-empty');
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.E1EveryEmittedRegistered;
begin
  var Bad: string:= '';
  var Exempt: TArray<string>:= ExemptBareWords;
  for var E: string in FEmitted do
  begin
    var Covered: Boolean:= False;
    for var R: string in FRegistered do
      if Covers(R, E) then
      begin
        Covered:= True;
        Break;
      end;
    if (not Covered) and not Has(Exempt, E.TrimRight) then
      Bad:= Bad + '[' + E + '] ';
  end;
  Assert.AreEqual('', Bad, 'E1 every emitted label is registered in ALL_LABELS or on the exemption list; unregistered: ' + Bad);
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.E2NoStaleRegistration;
begin
  var Stale: string:= '';
  var Legacy: TArray<string>:= LegacyLabels;
  for var R: string in FRegistered do
  begin
    var Hit: Boolean:= False;
    for var E: string in FEmitted do
      if Covers(R, E) then
      begin
        Hit:= True;
        Break;
      end;
    if (not Hit) and not Has(Legacy, R) then
      Stale:= Stale + '[' + R + '] ';
  end;
  Assert.AreEqual('', Stale, 'E2 every registered label is still emitted by the renderer (no stale registration); stale: ' + Stale);
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.E3ExemptionIsLive;
begin
  var Bad: string:= '';
  for var X: string in ExemptBareWords do
  begin
    var IsEmitted: Boolean:= False;
    for var E: string in FEmitted do
      if SameText(E.TrimRight, X) then
        IsEmitted:= True;
    var IsRegistered: Boolean:= Has(FRegistered, X);
    if (not IsEmitted) or IsRegistered then
      Bad:= Bad + Format('%s(emitted=%s registered=%s) ', [X, BoolToStr(IsEmitted, True), BoolToStr(IsRegistered, True)]);  // dl:ok concat-in-loop@3499 -- REVIEWED 2026-12-03 DTEST2a: a handful of names for an assertion message
  end;
  Assert.AreEqual('', Bad, 'E3 every exempt bare word IS emitted and is NOT registered (the exemption is live, two-way); bad: ' + Bad);
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.E4LegacyRetirementIsLive;
begin
  var Bad: string:= '';
  for var G: string in LegacyLabels do
  begin
    var IsEmitted: Boolean:= False;
    for var E: string in FEmitted do
      if SameText(E.TrimRight, G) then
        IsEmitted:= True;
    var IsRegistered: Boolean:= Has(FRegistered, G);
    if IsEmitted or (not IsRegistered) then
      Bad:= Bad + Format('%s(emitted=%s registered=%s) ', [G, BoolToStr(IsEmitted, True), BoolToStr(IsRegistered, True)]);  // dl:ok concat-in-loop@8f31 -- REVIEWED 2026-12-03 DTEST2a: a handful of names for an assertion message
  end;
  Assert.AreEqual('', Bad, 'E4 every legacy label IS registered and is NOT emitted (the retirement is live, two-way); bad: ' + Bad);
end;

procedure TDLT2a1AutodocAllLabelsCoversRendererTest.E5ReplacementLabelBoth;
begin
  var IsEmitted: Boolean:= False;
  for var E: string in FEmitted do
    if SameText(E.TrimRight, 'Effect-free (proven)') then
      IsEmitted:= True;
  var IsRegistered: Boolean:= Has(FRegistered, 'Effect-free (proven)');
  Assert.IsTrue(IsEmitted and IsRegistered, 'E5 CONTROL the replacement label "Effect-free (proven)" IS emitted AND IS registered; emitted=' + BoolToStr(IsEmitted, True) + ' registered=' + BoolToStr(IsRegistered, True));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AutodocAllLabelsCoversRendererTest);

end.
