unit DLT.T4fs5.OutputEncoding;

/// <summary>Twin of run_output_encoding.ps1: the engine's pipe output encoding (--output-encoding ascii | utf8 | utf16, the .drag-lint.json "outputEncoding" key, the --output file and the lossy-output warning) and a non-ANSI path on the way IN to the index, checked on the RAW stdout / stderr bytes of a spawned engine against a fixture directory carrying U+00E9, U+0434 and U+1F600.</summary>
/// <remarks>43 checks as the runner (1:1; the runner prints 'no BOM' and 'decodes back to the exact path' twice, here they carry the mode as a prefix so the ids stay unique). Bytes come from TT4Raw (CreateProcessW + files read as bytes), never from a decoded string. The private engine has no drag-lint.json, so the defaults-file arm uses its own scratch cwd. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_output_encoding.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5OutputEncodingTest = class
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
    procedure T1OutputEncodingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs5.RawProc;

const
  RULE = 'writeln-in-source'; { OFF by default since 2.8; TT4Raw.Run passes the arguments on as they are }
  EncSrc = 'unit EncUnit;'#13#10#13#10'interface'#13#10#13#10'procedure Noisy;'#13#10#13#10'implementation'#13#10#13#10'procedure Noisy;'#13#10'begin'#13#10'  WriteLn(''hello'');'#13#10'end;'#13#10#13#10'end.'#13#10;
  Bs = '\';
  NoParse = '<<no-parse>>';
  CpAcute = $E9;
  CpCyril = $434;
  Smile: string = #$D83D#$DE00;

function Ascii(const pB: TBytes): string;
begin
  Result:= TEncoding.ASCII.GetString(pB);
end;

function Utf8(const pB: TBytes): string;
begin
  Result:= TEncoding.UTF8.GetString(pB);
end;

{ The text without elapsed_ms, which is measured per run; a BOM or any other extra byte stays visible. }
function NoElapsed(const pB: TBytes): string;
const
  ElapsedRx = '"elapsed_ms":\s*\d+';
begin
  Result:= TRegEx.Replace(Utf8(pB), ElapsedRx, '');
end;

function HexOf(const pB: TBytes): string;
begin
  Result:= '';
  for var B: Byte in pB do Result:= Result + IntToHex(B, 2);
end;

{ rows[0][0] of a sql --json document; NoParse when it does not parse. }
function Row0(const pB: TBytes; pEnc: TEncoding): string;
begin
  Result:= NoParse;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pEnc.GetString(pB));
  try
    if V is TJSONObject then
    begin
      var Rows: TJSONValue:= TJSONObject(V).GetValue('rows');
      if (Rows is TJSONArray) and (TJSONArray(Rows).Count > 0) and (TJSONArray(Rows).Items[0] is TJSONArray) and (TJSONArray(TJSONArray(Rows).Items[0]).Count > 0) then
        Result:= TJSONArray(TJSONArray(Rows).Items[0]).Items[0].Value;
    end;
  finally
    V.Free;
  end;
end;

function JsonHas(const pB: TBytes; pEnc: TEncoding; const pKey: string): Boolean;
begin
  Result:= False;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pEnc.GetString(pB));
  try
    Result:= (V is TJSONObject) and (TJSONObject(V).GetValue(pKey) <> nil);
  finally
    V.Free;
  end;
end;

{ lossy_output of a sql --json document (0 when absent). }
function Lossy(const pB: TBytes): Integer;
begin
  Result:= 0;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Ascii(pB));
  try
    if (V is TJSONObject) and (TJSONObject(V).GetValue('lossy_output') <> nil) then
      Result:= StrToIntDef(TJSONObject(V).GetValue('lossy_output').Value, 0);
  finally
    V.Free;
  end;
end;

function Unescape(const pS: string): string;
begin
  Result:= '';
  var Pos0: Integer:= 1;
  for var M: TMatch in TRegEx.Matches(pS, '\\u([0-9a-f]{4})') do
  begin
    Result:= Result + Copy(pS, Pos0, M.Index - Pos0) + Char(StrToInt('$' + M.Groups[1].Value));
    Pos0:= M.Index + M.Length;
  end;
  Result:= Result + Copy(pS, Pos0, MaxInt);
end;

function CountOf(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

procedure TDLT4fs5OutputEncodingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-outenc');
  try
    var Work: string:= Fx.Work;
    var Eng: string:= TT3.Exe;
    var Odd: string:= Char(CpAcute) + Char(CpCyril) + Smile;
    var Fixture: string:= TPath.Combine(Work, 'fx_' + Odd);
    TDirectory.CreateDirectory(Fixture);
    var UnitPath: string:= TPath.Combine(Fixture, 'EncUnit.pas');
    TFile.WriteAllText(UnitPath, EncSrc, TEncoding.ASCII);
    var Db: string:= TT4fDb.Guard(TPath.Combine(Work, 'enc.sqlite'));
    var EscOdd: string:= Bs + 'u00e9' + Bs + 'u0434' + Bs + 'ud83d' + Bs + 'ude00';
    var Utf8Odd: TBytes:= TEncoding.UTF8.GetBytes(Odd);
    var U16Odd: TBytes:= TEncoding.Unicode.GetBytes(Odd);

    // Input: a non-ANSI path survives into the index
    var R: TT4RawResult:= TT4Raw.Run(Eng, ['index', Fixture, '--db', Db, '--quiet'], Work);
    FRec.Add('index exits 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
    R:= TT4Raw.Run(Eng, ['sql', '--query', 'select hex(path) from files', '--db', Db, '--json'], Work);
    var Hex: string:= Row0(R.StdOut, TEncoding.ASCII);
    var Want: string:= HexOf(TEncoding.UTF8.GetBytes(UnitPath));
    FRec.Add('files.path holds the exact UTF-8 of the path', Hex = Want, 'got ' + Hex);
    FRec.Add('NEGATIVE: files.path has no ? where U+0434 was', not Hex.Contains('C3A93F'));

    // Default (ascii): JSON
    var Q: TArray<string>:= ['sql', '--query', 'select path from files', '--db', Db, '--json'];
    R:= TT4Raw.Run(Eng, Q, Work);
    FRec.Add('stdout is 7-bit ASCII', TT4Raw.HiCount(R.StdOut) = 0, IntToStr(TT4Raw.HiCount(R.StdOut)) + ' byte(s) >127');
    FRec.Add('the escape is \uXXXX, surrogate pair for U+1F600', Ascii(R.StdOut).Contains(EscOdd));
    FRec.Add('the JSON decodes back to the exact path', Row0(R.StdOut, TEncoding.ASCII) = UnitPath);
    var RA: TT4RawResult:= TT4Raw.Run(Eng, Q + ['--output-encoding', 'ascii'], Work);
    FRec.Add('--output-encoding ascii is byte-identical to the default', (Length(R.StdOut) > 0) and (NoElapsed(RA.StdOut) = NoElapsed(R.StdOut)));

    // Default (ascii): text (stdout) and stderr
    R:= TT4Raw.Run(Eng, ['lint', UnitPath, '--enable', RULE, '--db', Db], Work);
    var Txt: string:= Ascii(R.StdOut);
    FRec.Add('lint text fired on the fixture', TRegEx.IsMatch(Txt, RULE), '(else this asserts nothing)');
    FRec.Add('lint text stdout is 7-bit ASCII', TT4Raw.HiCount(R.StdOut) = 0);
    FRec.Add('lint text unescapes back to the path', Unescape(Txt).Contains(UnitPath));
    R:= TT4Raw.Run(Eng, ['index', Fixture, '--db', TT4fDb.Guard(TPath.Combine(Work, 'enc2.sqlite'))], Work);
    var ErrTxt: string:= Ascii(R.StdErr);
    FRec.Add('stderr (index progress) is 7-bit ASCII', TT4Raw.HiCount(R.StdErr) = 0, IntToStr(TT4Raw.HiCount(R.StdErr)) + ' byte(s) >127');
    FRec.Add('stderr carries the escaped path', ErrTxt.Contains('fx_' + EscOdd));

    // lint --json (the LSP reader: UTF-8 decode)
    R:= TT4Raw.Run(Eng, ['lint', UnitPath, '--enable', RULE, '--db', Db, '--json'], Work);
    var Paths: TArray<string>:= nil;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Utf8(R.StdOut));
    try
      if J is TJSONArray then
        for var E: TJSONValue in TJSONArray(J) do
          if (E is TJSONObject) and (TJSONObject(E).GetValue('file_path') <> nil) and (TJSONObject(E).GetValue('file_path').Value <> '') then
            Paths:= Paths + [TJSONObject(E).GetValue('file_path').Value];
    finally
      J.Free;
    end;
    var AllExact: Boolean:= Length(Paths) > 0;
    for var P: string in Paths do
      if not SameStr(P, UnitPath) then AllExact:= False;
    FRec.Add('lint --json has findings', Length(Paths) > 0);
    FRec.Add('a UTF-8 reader gets the exact path back', AllExact, if Length(Paths) > 0 then Paths[0] else '');

    // utf8
    R:= TT4Raw.Run(Eng, Q + ['--output-encoding', 'utf8'], Work);
    FRec.Add('utf8: no BOM', not ((Length(R.StdOut) >= 3) and (R.StdOut[0] = $EF) and (R.StdOut[1] = $BB) and (R.StdOut[2] = $BF)));
    FRec.Add('carries the raw UTF-8 bytes of the path', TT4Raw.HasBytes(R.StdOut, Utf8Odd));
    FRec.Add('NEGATIVE: no \u escape in utf8 mode', not Utf8(R.StdOut).Contains(Bs + 'u00e9'));
    FRec.Add('utf8: decodes back to the exact path', Row0(R.StdOut, TEncoding.UTF8) = UnitPath);
    R:= TT4Raw.Run(Eng, ['index', Fixture, '--db', TT4fDb.Guard(TPath.Combine(Work, 'enc3.sqlite')), '--output-encoding', 'utf8'], Work);
    FRec.Add('stderr in utf8 carries the raw UTF-8 path', TT4Raw.HasBytes(R.StdErr, Utf8Odd));

    // utf16
    R:= TT4Raw.Run(Eng, Q + ['--output-encoding', 'utf16'], Work);
    FRec.Add('utf16: no BOM', not ((Length(R.StdOut) >= 2) and (R.StdOut[0] = $FF) and (R.StdOut[1] = $FE)));
    FRec.Add('carries the UTF-16LE bytes of the path', TT4Raw.HasBytes(R.StdOut, U16Odd));
    FRec.Add('even byte count', (Length(R.StdOut) mod 2) = 0, IntToStr(Length(R.StdOut)));
    FRec.Add('utf16: decodes back to the exact path', Row0(R.StdOut, TEncoding.Unicode) = UnitPath);

    // ASCII-only output is identical in every mode but utf16
    var QA: TArray<string>:= ['sql', '--query', 'select ''plain ascii'' as v', '--db', Db, '--json'];
    var A1: TT4RawResult:= TT4Raw.Run(Eng, QA, Work);
    var A2: TT4RawResult:= TT4Raw.Run(Eng, QA + ['--output-encoding', 'utf8'], Work);
    var T1: string:= NoElapsed(A1.StdOut);
    var T2: string:= NoElapsed(A2.StdOut);
    FRec.Add('ascii == utf8 byte for byte on ASCII content', T1.Contains('plain ascii') and (T1 = T2), T1 + ' <> ' + T2);

    // Configuration and refusal
    R:= TT4Raw.Run(Eng, ['sql', '--query', 'select 1', '--db', Db, '--output-encoding', 'latin1'], Work);
    FRec.Add('an unknown value is an argument error (exit 3)', R.ExitCode = 3, 'exit ' + IntToStr(R.ExitCode));
    FRec.Add('the error names the accepted values', TRegEx.IsMatch(Ascii(R.StdErr) + Ascii(R.StdOut), 'ascii\|utf8\|utf16'));
    var CfgDir: string:= TPath.Combine(Work, 'cfg');
    TDirectory.CreateDirectory(CfgDir);
    TFile.WriteAllText(TPath.Combine(CfgDir, '.drag-lint.json'), '{ "outputEncoding": "utf8" }', TEncoding.ASCII);
    R:= TT4Raw.Run(Eng, Q + ['--quiet'], CfgDir);
    FRec.Add('the .drag-lint.json "outputEncoding" key selects utf8', TT4Raw.HasBytes(R.StdOut, Utf8Odd));
    R:= TT4Raw.Run(Eng, Q + ['--quiet', '--output-encoding', 'ascii'], CfgDir);
    FRec.Add('the command line beats the defaults file', (TT4Raw.HiCount(R.StdOut) = 0) and Ascii(R.StdOut).Contains(EscOdd));

    // Files a verb writes (--output) and the lossy-output warning
    var QF: TArray<string>:= ['sql', '--query', 'select path from files', '--db', Db, '--json'];
    var FileA: string:= TPath.Combine(Work, 'out-ascii.json');
    R:= TT4Raw.Run(Eng, QF + ['--output', FileA], Work);
    var B: TBytes:= TFile.ReadAllBytes(FileA);
    FRec.Add('default: --output file is 7-bit ASCII', TT4Raw.HiCount(B) = 0, IntToStr(TT4Raw.HiCount(B)) + ' byte(s) >127');
    FRec.Add('default: --output file carries the \uXXXX escape', Ascii(B).Contains(EscOdd));
    ErrTxt:= Ascii(R.StdErr);
    var Warn: Integer:= CountOf(ErrTxt, 'non-ASCII character\(s\) were written');
    FRec.Add('default: the warning appears exactly once', Warn = 1, IntToStr(Warn));
    var M: TMatch:= TRegEx.Match(ErrTxt, '(\d+) non-ASCII character');
    FRec.Add('default: the warning count is positive', M.Success and (StrToIntDef(M.Groups[1].Value, 0) > 0), M.Groups[1].Value);
    FRec.Add('default: the warning names the switch and the config key', ErrTxt.Contains('--output-encoding utf8') and ErrTxt.Contains('outputEncoding'));
    FRec.Add('default: a JSON file gains lossy_output > 0', Lossy(B) > 0, IntToStr(Lossy(B)));
    var FileU: string:= TPath.Combine(Work, 'out-utf8.json');
    R:= TT4Raw.Run(Eng, QF + ['--output', FileU, '--output-encoding', 'utf8'], Work);
    B:= TFile.ReadAllBytes(FileU);
    FRec.Add('utf8: --output file holds the raw UTF-8 path', TT4Raw.HasBytes(B, Utf8Odd));
    FRec.Add('utf8: --output file round-trips the exact path', Row0(B, TEncoding.UTF8) = UnitPath);
    FRec.Add('utf8: NEGATIVE no \u escape in the file', not Utf8(B).Contains(Bs + 'u00e9'));
    FRec.Add('utf8: NEGATIVE no warning, no lossy_output', not TRegEx.IsMatch(Ascii(R.StdErr), 'non-ASCII character') and not Utf8(B).Contains('lossy_output'));
    var FileW: string:= TPath.Combine(Work, 'out-utf16.json');
    TT4Raw.Run(Eng, QF + ['--output', FileW, '--output-encoding', 'utf16'], Work);
    B:= TFile.ReadAllBytes(FileW);
    FRec.Add('utf16: --output file round-trips the exact path', Row0(B, TEncoding.Unicode) = UnitPath);
    var FileR: string:= TPath.Combine(Work, 'lint-report.txt');
    TT4Raw.Run(Eng, ['lint', UnitPath, '--enable', RULE, '--db', Db, '--json', '--output', FileR, '--output-encoding', 'utf8'], Work);
    FRec.Add('lint --output (utf8) writes the raw UTF-8 path', TT4Raw.HasBytes(TFile.ReadAllBytes(FileR), Utf8Odd));
    var FilePlain: string:= TPath.Combine(Work, 'plain.json');
    R:= TT4Raw.Run(Eng, QA + ['--output', FilePlain], Work);
    FRec.Add('pure-ASCII run: NEGATIVE control, no warning on stderr', not TRegEx.IsMatch(Ascii(R.StdErr), 'non-ASCII character'));
    FRec.Add('pure-ASCII run: no lossy_output in the file', not TFile.ReadAllText(FilePlain).Contains('lossy_output'));
    R:= TT4Raw.Run(Eng, Q, Work);
    FRec.Add('stdout-only default run also warns once', CountOf(Ascii(R.StdErr), 'non-ASCII character\(s\) were written') = 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5OutputEncodingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5OutputEncodingTest.T1OutputEncodingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OutputEncodingCheck', ['index exits 0', 'files.path holds the exact UTF-8 of the path', 'NEGATIVE: files.path has no ? where U+0434 was', 'stdout is 7-bit ASCII',
    'the escape is \uXXXX, surrogate pair for U+1F600', 'the JSON decodes back to the exact path', '--output-encoding ascii is byte-identical to the default', 'lint text fired on the fixture',
    'lint text stdout is 7-bit ASCII', 'lint text unescapes back to the path', 'stderr (index progress) is 7-bit ASCII', 'stderr carries the escaped path', 'lint --json has findings',
    'a UTF-8 reader gets the exact path back', 'utf8: no BOM', 'carries the raw UTF-8 bytes of the path', 'NEGATIVE: no \u escape in utf8 mode', 'utf8: decodes back to the exact path',
    'stderr in utf8 carries the raw UTF-8 path', 'utf16: no BOM', 'carries the UTF-16LE bytes of the path', 'even byte count', 'utf16: decodes back to the exact path',
    'ascii == utf8 byte for byte on ASCII content', 'an unknown value is an argument error (exit 3)', 'the error names the accepted values',
    'the .drag-lint.json "outputEncoding" key selects utf8', 'the command line beats the defaults file', 'default: --output file is 7-bit ASCII',
    'default: --output file carries the \uXXXX escape', 'default: the warning appears exactly once', 'default: the warning count is positive',
    'default: the warning names the switch and the config key', 'default: a JSON file gains lossy_output > 0', 'utf8: --output file holds the raw UTF-8 path',
    'utf8: --output file round-trips the exact path', 'utf8: NEGATIVE no \u escape in the file', 'utf8: NEGATIVE no warning, no lossy_output',
    'utf16: --output file round-trips the exact path', 'lint --output (utf8) writes the raw UTF-8 path', 'pure-ASCII run: NEGATIVE control, no warning on stderr',
    'pure-ASCII run: no lossy_output in the file', 'stdout-only default run also warns once']);
  TDUnitX.RegisterTestFixture(TDLT4fs5OutputEncodingTest);

end.
