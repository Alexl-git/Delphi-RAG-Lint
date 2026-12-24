unit DLT.T3s5.X16CommentEditGuard;

/// <summary>Twin of run_v165_X16_comment_edit_guard.ps1 (v165 EXT-PIN X16): a COMMENT-ONLY edit in a hashed unit must not force a re-pin of the extractor or the resolver version guard; a CODE edit still must. Part A: the guards' PascalCodeOnly normaliser (drops // { } (* *) comments, keeps {$..} directives and '..' strings, collapses whitespace). Part B: on a scratch copy of src\ + their baselines each guard is pinned, then one file is edited at a time and the guard's exit code read.</summary>
/// <remarks>Same 27 checks as the runner (A0 x2, A1-A14, B0 x2, B1-B9 -> 27 tests; the runner's B-check names end in "(exit N, want W)", here that is the failure detail). Both guards are native: the extractor guard through ExtractorGuardRun / ExtractorCodeOnly of DLT.T4fs1.ExtractorVersionGuard (since 2.6 PS26-06A), the resolver guard through ResolverGuardRun / ResolverCodeOnly of DLT.T4cs5.ResolverVersionGuard (since 2.2 PSF22E2). Part A runs the runner's expressions on the extractor reducer; the second A0 check compares the two reducers, two units with their own code, on the 12-sample corpus and on the whole parser unit. Part B restores every edit byte-identical after its guard run. No process is started and the real tree is never written. Category t3s5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_X16_comment_edit_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s5')]
  TDLT3s5X16CommentEditGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1X16Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4fs1.ExtractorVersionGuard,
  DLT.T4cs5.ResolverVersionGuard;

type
  /// <summary>An edit of one source text.</summary>
  TEditFn = reference to function(const pText: string): string;

const
  A0E = 'A0 the extractor guard carries the PascalCodeOnly block';
  A0R = 'A0 the native resolver guard reduces code exactly as the extractor guard block (no drift between the two guards)';
  Parser = 'src\parser\DRagLint.Parser.Delphi13.pas';
  Resolver = 'src\index\DRagLint.Index.CallResolver.pas';
  Storage = 'src\storage\DRagLint.Storage.SQLite.pas';
  /// <summary>Which guard a check runs.</summary>
  ExtractorGuard = 'extractor';
  ResolverGuard = 'resolver';
  Crlf = #13#10;
  /// <summary>Folder of the scratch repo copy inside the fixture.</summary>
  WorkName = 'w';

/// <summary>Part A: the runner's normaliser expressions on the extractor reducer, and the two reducers compared.</summary>
procedure RunPartA(pRec: TC4Rec);
const
  Q3 = #39#39#39;
  Corpus: array[0..11] of string = ('a := 1; // note'#13#10'b := 2;', 'a{x}b', 'a (* x'#13#10' y *) b', '/// <summary>x</summary>'#13#10'procedure P;', '{$IFDEF X}a{$ENDIF}',
    '(*$I foo.inc*)', 's := ''// not a comment'';', 's := ''it''''s''; // c', 'a  :='#9'1;', 's:= ' + Q3 + #13#10'abc // x'#13#10 + Q3 + ';', 's:= ' + Q3 + #13#10'abc { x }'#13#10 + Q3 + ';',
    'q:= '''''''';  // c');
begin
  pRec.Add(A0E, ExtractorCodeOnly('a { c } := // d'#13#10' (* e *) 1;') = 'a := 1;', ExtractorCodeOnly('a { c } := // d'#13#10' (* e *) 1;'));
  var Differ: TArray<string>:= nil;
  for var S: string in Corpus do
    if ResolverCodeOnly(S) <> ExtractorCodeOnly(S) then
      Differ:= Differ + ['[' + S + ']'];
  var Whole: string:= TFile.ReadAllText(TDLPaths.Repo(Parser), TEncoding.UTF8);
  if ResolverCodeOnly(Whole) <> ExtractorCodeOnly(Whole) then
    Differ:= Differ + [Parser];
  pRec.Add(A0R, Differ = nil, 'the reducers differ on: ' + string.Join(' ', Differ));
  pRec.Add('A1 // line comment dropped', ExtractorCodeOnly(Corpus[0]) = 'a := 1; b := 2;');
  pRec.Add('A2 { } comment separates tokens (a{x}b = a b)', ExtractorCodeOnly('a{x}b') = 'a b');
  pRec.Add('A3 (* *) comment over lines dropped', ExtractorCodeOnly('a (* x'#13#10' y *) b') = 'a b');
  pRec.Add('A4 /// doc line dropped', ExtractorCodeOnly('/// <summary>x</summary>'#13#10'procedure P;') = 'procedure P;');
  pRec.Add('A5 {$..} directive kept (IFDEF X <> IFDEF Y)', ExtractorCodeOnly('{$IFDEF X}a{$ENDIF}') <> ExtractorCodeOnly('{$IFDEF Y}a{$ENDIF}'));
  pRec.Add('A6 (*$..*) directive kept', ExtractorCodeOnly('(*$I foo.inc*)') = '(*$I foo.inc*)');
  pRec.Add('A7 // inside a string kept', ExtractorCodeOnly('s := ''// not a comment'';') = 's := ''// not a comment'';');
  pRec.Add('A8 { } inside a string kept', ExtractorCodeOnly('s := ''{x}'';') <> ExtractorCodeOnly('s := ''{y}'';'));
  pRec.Add('A9 '''' escape inside a string', ExtractorCodeOnly('s := ''it''''s''; // c') = 's := ''it''''s'';');
  pRec.Add('A10 whitespace runs collapse', ExtractorCodeOnly('a  :='#9'1;') = 'a := 1;');
  pRec.Add('A11 positive control: a code change differs', ExtractorCodeOnly('a := 1;') <> ExtractorCodeOnly('a := 2;'));
  pRec.Add('A12 // inside a triple-quote multi-line string is code (REVFIX-EXT 1)',
    ExtractorCodeOnly('s:= ' + Q3 + #13#10'abc // x'#13#10 + Q3 + ';') <> ExtractorCodeOnly('s:= ' + Q3 + #13#10'abc // y'#13#10 + Q3 + ';'));
  pRec.Add('A13 { } inside a triple-quote multi-line string is code (REVFIX-EXT 1)',
    ExtractorCodeOnly('s:= ' + Q3 + #13#10'abc { x }'#13#10 + Q3 + ';') <> ExtractorCodeOnly('s:= ' + Q3 + #13#10'abc { y }'#13#10 + Q3 + ';'));
  pRec.Add('A14 the four-quote char literal does not open a multi-line string', ExtractorCodeOnly('q:= '''''''';  // c') = 'q:= '''''''';');
end;

/// <summary>Copies what the two guards read into a scratch tree.</summary>
procedure CopyWork(pFx: TC4Fx; const pWork: string);
begin
  ExtractorGuardStage(pFx.P(pWork));
  for var F: string in ['resolver-version.baseline', 'resolver-surface.txt'] do
    TFile.Copy(TDLPaths.Repo('tests\' + F), pFx.P(pWork + '\tests\' + F), True);
end;

/// <summary>One guard on the scratch copy; 1 when it has a red check, else 0 (the runner's exit code).</summary>
/// <param name="pFx">The fixture.</param>
/// <param name="pWork">Scratch repo folder in it.</param>
/// <param name="pName">ExtractorGuard or ResolverGuard.</param>
/// <param name="pLine">Receives the CURRENT version|hash of the copy.</param>
/// <param name="pFailed">Receives the red checks.</param>
function InvokeGuard(pFx: TC4Fx; const pWork, pName: string; out pLine, pFailed: string): Integer;
begin
  var V, H: string;
  var Red: Integer:= (if pName = ResolverGuard then ResolverGuardRun(pFx.P(pWork), V, H, pFailed) else ExtractorGuardRun(pFx.P(pWork), V, H, pFailed));
  pLine:= V + '|' + H;
  Result:= Ord(Red > 0);
end;
/// <summary>The runner's Set-Pin: the CURRENT version|hash of the copy becomes the baseline; True when the guard then passes.</summary>
function SetPin(pFx: TC4Fx; const pWork, pGuard, pBaseline: string): Boolean;
begin
  var Bl: string:= pFx.P(pWork + '\tests\' + pBaseline);
  TFile.WriteAllText(Bl, '0.0.0-probe|x' + Crlf, TEncoding.ASCII);
  var Line, Failed: string;
  InvokeGuard(pFx, pWork, pGuard, Line, Failed);
  if not TRegEx.IsMatch(Line, '^\d+\.\d+\.\d+[^|\s]*\|[0-9a-f]{64}$') then
    Exit(False);
  TFile.WriteAllText(Bl, Line + Crlf, TEncoding.ASCII);
  Result:= InvokeGuard(pFx, pWork, pGuard, Line, Failed) = 0;end;

/// <summary>The runner's Test-Edit: one edit, one guard run, the file restored byte-identical; records the check.</summary>
procedure TestEdit(pFx: TC4Fx; pRec: TC4Rec; const pRel: string; const pEdit: TEditFn; const pGuard: string; pWant: Integer; const pWhat: string);
begin
  var P: string:= pFx.P(WorkName + '\' + pRel);
  var Orig: TBytes:= TFile.ReadAllBytes(P);
  TFile.WriteAllBytes(P, TEncoding.ASCII.GetBytes(pEdit(TEncoding.ASCII.GetString(Orig))));
  var Line, Failed: string;
  var Rc: Integer;
  try
    Rc:= InvokeGuard(pFx, WorkName, pGuard, Line, Failed);
  finally
    TFile.WriteAllBytes(P, Orig);
  end;
  pRec.Add(pWhat, Rc = pWant, 'exit ' + IntToStr(Rc) + ', want ' + IntToStr(pWant) + ' ' + Failed);
end;

/// <summary>Inserts a text right after the first match of a regular expression (the runner's `Regex.Replace(t, "$1...", 1)`).</summary>
function InsertAfterFirst(const pText, pPattern, pInsert: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, pPattern);
  if not M.Success then
    Exit(pText);
  var EndAt: Integer:= M.Index + M.Length - 1;
  Result:= Copy(pText, 1, EndAt) + pInsert + Copy(pText, EndAt + 1, MaxInt);
end;

procedure TDLT3s5X16CommentEditGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  // ---- Part A: the normaliser
  RunPartA(FRec);
  // ---- Part B: both guards on a scratch repo copy
  var Fx: TC4Fx:= TC4Fx.Create('t3s5x16');
  try
    CopyWork(Fx, WorkName);
    FRec.Add('B0 extractor guard pinned on the copy (exit 0)', SetPin(Fx, WorkName, ExtractorGuard, 'extractor-version.baseline'));
    FRec.Add('B0 resolver guard pinned on the copy (exit 0)', SetPin(Fx, WorkName, ResolverGuard, 'resolver-version.baseline'));
    TestEdit(Fx, FRec, Parser, function(const pT: string): string begin Result:= pT + '// X16 probe: a trailing line comment' + Crlf; end,
      ExtractorGuard, 0, 'B1 extractor: // line appended -> unchanged');
    TestEdit(Fx, FRec, Parser, function(const pT: string): string
      begin
        Result:= TRegEx.Replace(pT, '(?m)^implementation\r?$', 'implementation' + Crlf + '{ X16 probe }' + Crlf + '(* X16 probe *)' + Crlf + '/// <summary>X16</summary>');
      end, ExtractorGuard, 0, 'B2 extractor: { } (* *) /// after implementation -> unchanged');
    TestEdit(Fx, FRec, Storage, function(const pT: string): string
      begin
        Result:= InsertAfterFirst(pT, '(?m)^(?:procedure|function)\s+\w+\.PutSymbolFacts\b[^\r\n]*\r?\n', '// X16 probe inside an emit slice' + Crlf);
      end, ExtractorGuard, 0, 'B3 extractor: // line inside the PutSymbolFacts emit slice -> unchanged');
    TestEdit(Fx, FRec, Resolver, function(const pT: string): string begin Result:= pT + '// X16 probe' + Crlf; end,
      ResolverGuard, 0, 'B4 resolver: // line appended to CallResolver -> unchanged');
    TestEdit(Fx, FRec, Storage, function(const pT: string): string
      begin
        Result:= pT.Replace('REVIEWED 2026-12-02 (v163 INT2): memo read', 'REVIEWED 2026-12-03 (X16 probe): memo read');
      end, ResolverGuard, 0, 'B5 resolver: dl:ok marker re-worded in PersistGlobalArgWrites -> unchanged');
    TestEdit(Fx, FRec, Parser, function(const pT: string): string begin Result:= pT + 'X16Probe' + Crlf; end,
      ExtractorGuard, 1, 'B6 positive control: extractor: a code token -> FAIL');
    TestEdit(Fx, FRec, Parser, function(const pT: string): string begin Result:= pT + '{$DEFINE X16PROBE}' + Crlf; end,
      ExtractorGuard, 1, 'B7 positive control: extractor: a {$DEFINE} directive -> FAIL');
    TestEdit(Fx, FRec, Resolver, function(const pT: string): string begin Result:= pT + 'X16Probe' + Crlf; end,
      ResolverGuard, 1, 'B8 positive control: resolver: a code token -> FAIL');
    TestEdit(Fx, FRec, Storage, function(const pT: string): string
      begin
        { 2.4 INT24: the dl:ok dataset-open-without-close marker on this line was removed (the rule is local-only now), so the
          anchor is the first QAnc.Open; after the PersistGlobalArgWrites implementation header }
        var Old: string:= 'QAnc.Open;';
        var R: Integer:= TRegEx.Match(pT, '(?m)^(?:procedure|function)\s+(?:\w+\.)?PersistGlobalArgWrites\b').Index;
        var P: Integer:= if R > 0 then pT.IndexOf(Old, R - 1) else -1;
        if P < 0 then
          Exit(pT);
        Result:= pT.Substring(0, P) + 'QAnc.Open; X16Probe;' + pT.Substring(P + Old.Length);
      end, ResolverGuard, 1, 'B9 positive control: resolver: code token in PersistGlobalArgWrites -> FAIL (it is resolver surface)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s5X16CommentEditGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s5X16CommentEditGuardTest.T1X16Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REG: A0 the extractor guard carries the PascalCodeOnly block
  //REG: A0 the native resolver guard reduces code exactly as the extractor guard block (no drift between the two guards)
  //REG: A1 // line comment dropped
  //REG: A2 { } comment separates tokens (a{x}b = a b)
  //REG: A3 (* *) comment over lines dropped
  //REG: A4 /// doc line dropped
  //REG: A5 {$..} directive kept (IFDEF X <> IFDEF Y)
  //REG: A6 (*$..*) directive kept
  //REG: A7 // inside a string kept
  //REG: A8 { } inside a string kept
  //REG: A9 '' escape inside a string
  //REG: A10 whitespace runs collapse
  //REG: A11 positive control: a code change differs
  //REG: A12 // inside a triple-quote multi-line string is code (REVFIX-EXT 1)
  //REG: A13 { } inside a triple-quote multi-line string is code (REVFIX-EXT 1)
  //REG: A14 the four-quote char literal does not open a multi-line string
  //REG: B1 extractor: // line appended -> unchanged
  //REG: B2 extractor: { } (* *) /// after implementation -> unchanged
  //REG: B3 extractor: // line inside the PutSymbolFacts emit slice -> unchanged
  //REG: B4 resolver: // line appended to CallResolver -> unchanged
  //REG: B5 resolver: dl{colon}ok marker re-worded in PersistGlobalArgWrites -> unchanged
  //REG: B6 positive control: extractor: a code token -> FAIL
  //REG: B7 positive control: extractor: a {$DEFINE} directive -> FAIL
  //REG: B8 positive control: resolver: a code token -> FAIL
  //REG: B9 positive control: resolver: code token in PersistGlobalArgWrites -> FAIL (it is resolver surface)
  //REGISTRY-BEGIN
  TC4Registry.Add('T1X16Check', [
    'B0 extractor guard pinned on the copy (exit 0)', 'B0 resolver guard pinned on the copy (exit 0)',
    'A0 the extractor guard carries the PascalCodeOnly block', 'A0 the native resolver guard reduces code exactly as the extractor guard block (no drift between the two guards)',
    'A1 // line comment dropped', 'A2 { } comment separates tokens (a{x}b = a b)', 'A3 (* *) comment over lines dropped', 'A4 /// doc line dropped',
    'A5 {$..} directive kept (IFDEF X <> IFDEF Y)', 'A6 (*$..*) directive kept', 'A7 // inside a string kept', 'A8 { } inside a string kept',
    'A9 '''' escape inside a string', 'A10 whitespace runs collapse', 'A11 positive control: a code change differs',
    'A12 // inside a triple-quote multi-line string is code (REVFIX-EXT 1)', 'A13 { } inside a triple-quote multi-line string is code (REVFIX-EXT 1)',
    'A14 the four-quote char literal does not open a multi-line string', 'B1 extractor: // line appended -> unchanged',
    'B2 extractor: { } (* *) /// after implementation -> unchanged', 'B3 extractor: // line inside the PutSymbolFacts emit slice -> unchanged',
    'B4 resolver: // line appended to CallResolver -> unchanged', 'B5 resolver: dl:ok marker re-worded in PersistGlobalArgWrites -> unchanged',
    'B6 positive control: extractor: a code token -> FAIL', 'B7 positive control: extractor: a {$DEFINE} directive -> FAIL',
    'B8 positive control: resolver: a code token -> FAIL',
    'B9 positive control: resolver: code token in PersistGlobalArgWrites -> FAIL (it is resolver surface)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s5X16CommentEditGuardTest);

end.
