unit DLT.T4e8.TexteditEncoding;

/// <summary>Twin of run_textedit_encoding.ps1: the text-edit helpers keep a file's encoding and line ending. EncodingHarness.dpr
/// (dcc64 -CC -U core;refactor;preprocess;report;index -NS System) drives TTextEditApplier.Apply ('edit') and PrependConvertComment
/// ('stamp') on byte-exact inputs (T1..T6, S1..S4: UTF-8 with / without BOM, LF-only, ANSI controls); `allow --apply` on a
/// UTF-8+BOM and on an ANSI+CRLF unit (A1, A2) keeps the BOM / bytes and changes only line 1.</summary>
/// <remarks>FIXDCC: build through TT4e8.BuildRun (gated, scratch). The runner has no rsvars gate (a failed build exits 1); the
/// twin skips with a SKIP text when RAD Studio is missing. The runner prints no build check, the twin adds B (build) so a
/// failed build is one named failure. Test files hold non-ASCII bytes by Char() code, never in this source. 13 checks -> 13
/// tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_textedit_encoding.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8TexteditEncodingTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Builds the harness, runs every case once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8TexteditEncodingCheck(const pId: string);
  end;

implementation

uses
  System.RegularExpressions, System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  TAIL_LINES = 8;
  HEX_BYTES = 48;
  LATIN1_CODEPAGE = 28591;
  UTF8_BOM: array[0..2] of Byte = ($EF, $BB, $BF);
  CRLF = #13#10;
  C_B = 'B EncodingHarness.dpr builds (Win64)';
  C_T1 = 'T1 edit on UTF-8+BOM keeps the BOM, edits after it, writes UTF-8';
  C_T2 = 'T2 edit on an LF-only file stays LF';
  C_T3 = 'T3 CONTROL edit on ANSI+CRLF is byte-identical to the historical output';
  C_T4 = 'T4 edit on UTF-8 without BOM: no BOM added, U+00EF written as UTF-8, rest intact';
  C_T5 = 'T5 CONTROL edit on pure ASCII stays ANSI (U+00EF written as one cp1252 byte)';
  C_T6 = 'T6 CONTROL high bytes that are not valid UTF-8 stay ANSI';
  C_S1 = 'S1 stamp on UTF-8+BOM: BOM first, header, original text';
  C_S2 = 'S2 stamp on LF-only: header lines end in LF';
  C_S3 = 'S3 CONTROL stamp on ANSI+CRLF: header + original bytes';
  C_S4 = 'S4 stamp on UTF-8 without BOM: header + original bytes, no BOM';
  ONE_LINE = ' interface implementation function F(A: Integer): Integer; begin Result:= A * 4711; end;'; { allow wants a finding on line 1 }
  C_A1 = 'A1 allow --apply line 1 of UTF-8+BOM: exit 0, BOM kept, only line 1 changed, non-ASCII line intact';
  C_A2 = 'A2 CONTROL allow --apply on ANSI+CRLF: only the target line changed';

function Ids: TArray<string>;
begin
  Result:= [C_B, C_T1, C_T2, C_T3, C_T4, C_T5, C_T6, C_S1, C_S2, C_S3, C_S4, C_A1, C_A2];
end;

function Same(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function Show(const pB: TBytes): string;
begin
  Result:= '';
  for var I: Integer:= 0 to Length(pB) - 1 do
  begin
    if I >= HEX_BYTES then
      Break;
    Result:= Result + (if I > 0 then ' ' else '') + IntToHex(pB[I], 2);
  end;
end;

function Bom(const pS: string): TBytes;
begin
  Result:= [UTF8_BOM[0], UTF8_BOM[1], UTF8_BOM[2]] + TEncoding.UTF8.GetBytes(pS);
end;

function RunHarness(pFx: TC4Fx; const pHarness, pMode, pFile: string; const pBytes: TBytes): TBytes;
begin
  var P: string:= TPath.Combine(pFx.Work, pFile);
  TFile.WriteAllBytes(P, pBytes);
  TDLProcess.Run(pHarness, [pMode, P], pFx.Work);
  Result:= TFile.ReadAllBytes(P);
end;

procedure Cmp(pRec: TC4Rec; const pId: string; const pGot, pExp: TBytes);
begin
  pRec.Add(pId, Same(pGot, pExp), Show(pGot));
end;

procedure Allow(pRec: TC4Rec; pFx: TC4Fx; const pName, pId: string; const pBytes: TBytes; pBom: Boolean; const pBody: string;  // dl:ok boolean-flag-parameter@284b, too-many-parameters@9b97 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing; REVIEWED 2026-12-08 DTEST4E-LINT: test twin: helper signature mirrors the runner fixture arguments
  pLatin1: TEncoding);
begin
  var P: string:= TPath.Combine(pFx.Work, pName + '.pas');
  TFile.WriteAllBytes(P, pBytes);
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['allow', P, '--fix-line', '1', '--fix-rule', 'magic-literal', '--apply'],
    pFx.Work);
  var B: TBytes:= TFile.ReadAllBytes(P);
  var Txt: string;
  var Ok: Boolean:= R.ExitCode = 0;
  if pBom then
  begin
    var HasBom: Boolean:= (Length(B) >= 3) and (B[0] = $EF) and (B[1] = $BB) and (B[2] = $BF);  // dl:ok magic-literal@e24b -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Ok:= Ok and HasBom;
    Txt:= (if HasBom then TEncoding.UTF8.GetString(B, 3, Length(B) - 3) else '');  // dl:ok magic-literal@98f4 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  end
  else
    Txt:= pLatin1.GetString(B);
  var Nl: Integer:= Txt.IndexOf(CRLF);
  Ok:= Ok and (Nl > 0) and C4Rx(Txt.Substring(0, Nl), '^unit ' + pName + ';' + TRegEx.Escape(ONE_LINE) + '\s+// dl:ok magic-literal@[0-9a-f]+$') and
    (Txt.Substring(Nl + 2) = pBody);
  pRec.Add(pId, Ok, 'exit=' + R.ExitCode.ToString + '; ' + TT4e8.OneLine(R.Both) + '; ' + Show(B));
end;

procedure RunCases(pRec: TC4Rec; pFx: TC4Fx; const pHarness: string; pLatin1, pUtf8: TEncoding);
begin
  var E9: string:= Char($E9);  // dl:ok magic-literal@3622 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Ef: string:= Char($EF);  // dl:ok magic-literal@1a1c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Zh: string:= Char($4E2D);  // dl:ok magic-literal@e5af -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Aa: string:= Char($C1);  // dl:ok magic-literal@8e87 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Hdr0: string:= '// drag-lint convert-apply TS';
  var Hdr1: string:= '//   backup: a.pas.BCK1 /  ; rules: r.rules';
  Cmp(pRec, C_T1, RunHarness(pFx, pHarness, 'edit', 't1.pas', Bom('unit u;'#13#10'// caf' + E9 + ' ' + Zh + #13#10'end.'#13#10)),
    Bom('{x}unit u;'#13#10'// caf' + E9 + ' ' + Zh + #13#10'// na' + Ef + 've'#13#10'end.'#13#10));
  Cmp(pRec, C_T2, RunHarness(pFx, pHarness, 'edit', 't2.pas', pLatin1.GetBytes('unit u;'#10'x;'#10'end.'#10)),
    pLatin1.GetBytes('{x}unit u;'#10'x;'#10'// na' + Ef + 've'#10'end.'#10));
  Cmp(pRec, C_T3, RunHarness(pFx, pHarness, 'edit', 't3.pas', pLatin1.GetBytes('unit u;'#13#10'// caf' + E9 + #13#10'end.'#13#10)),
    pLatin1.GetBytes('{x}unit u;'#13#10'// caf' + E9 + #13#10'// na' + Ef + 've'#13#10'end.'#13#10));
  Cmp(pRec, C_T4, RunHarness(pFx, pHarness, 'edit', 't4.pas', pUtf8.GetBytes('unit u;'#13#10'// caf' + E9 + ' ' + Aa + ' ' + Zh + #13#10'end.'#13#10)),
    pUtf8.GetBytes('{x}unit u;'#13#10'// caf' + E9 + ' ' + Aa + ' ' + Zh + #13#10'// na' + Ef + 've'#13#10'end.'#13#10));
  Cmp(pRec, C_T5, RunHarness(pFx, pHarness, 'edit', 't5.pas', pLatin1.GetBytes('unit u;'#13#10'x;'#13#10'end.'#13#10)),
    pLatin1.GetBytes('{x}unit u;'#13#10'x;'#13#10'// na' + Ef + 've'#13#10'end.'#13#10));
  Cmp(pRec, C_T6, RunHarness(pFx, pHarness, 'edit', 't6.pas', pLatin1.GetBytes('unit u;'#13#10'// ' + E9 + E9 + ' caf' + E9 + #13#10'end.'#13#10)),
    pLatin1.GetBytes('{x}unit u;'#13#10'// ' + E9 + E9 + ' caf' + E9 + #13#10'// na' + Ef + 've'#13#10'end.'#13#10));
  Cmp(pRec, C_S1, RunHarness(pFx, pHarness, 'stamp', 's1.pas', Bom('unit u;'#13#10'// caf' + E9 + ' ' + Zh + #13#10)),
    Bom(Hdr0 + #13#10 + Hdr1 + #13#10'unit u;'#13#10'// caf' + E9 + ' ' + Zh + #13#10));
  Cmp(pRec, C_S2, RunHarness(pFx, pHarness, 'stamp', 's2.pas', pLatin1.GetBytes('unit u;'#10'end.'#10)),
    pLatin1.GetBytes(Hdr0 + #10 + Hdr1 + #10'unit u;'#10'end.'#10));
  Cmp(pRec, C_S3, RunHarness(pFx, pHarness, 'stamp', 's3.pas', pLatin1.GetBytes('unit u;'#13#10'// caf' + E9 + #13#10)),
    pLatin1.GetBytes(Hdr0 + #13#10 + Hdr1 + #13#10'unit u;'#13#10'// caf' + E9 + #13#10));
  Cmp(pRec, C_S4, RunHarness(pFx, pHarness, 'stamp', 's4.pas', pUtf8.GetBytes('unit u;'#13#10'// caf' + E9 + ' ' + Aa + ' ' + Zh + #13#10)),
    pUtf8.GetBytes(Hdr0 + #13#10 + Hdr1 + #13#10'unit u;'#13#10'// caf' + E9 + ' ' + Aa + ' ' + Zh + #13#10));
  var Body: string:= '// caf' + E9 + ' ' + Zh + #13#10'end.'#13#10;
  Allow(pRec, pFx, 'uA1', C_A1, Bom('unit uA1;' + ONE_LINE + #13#10 + Body), True, Body, pLatin1);
  var Orig: string:= 'unit uA2;' + ONE_LINE + #13#10'// caf' + E9 + #13#10'end.'#13#10;
  Allow(pRec, pFx, 'uA2', C_A2, pLatin1.GetBytes(Orig), False, Orig.Substring(Orig.IndexOf(CRLF) + 2), pLatin1);
end;

procedure TDLT4e8TexteditEncodingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8textedit2');
  var Latin1: TEncoding:= TEncoding.GetEncoding(LATIN1_CODEPAGE);
  var Utf8: TEncoding:= TUTF8Encoding.Create(False);
  try
    try
      var Src: string:= TDLPaths.Repo('src');
      var B, R: TDLProcResult;
      var Ok: Boolean:= TT4e8.BuildRun(Fx, TDLPaths.Repo('tests\autotest\fixtures\textedit'), 'EncodingHarness.dpr',
        '-CC -U"' + Src + '\core;' + Src + '\refactor;' + Src + '\preprocess;' + Src + '\report;' + Src + '\index" -NS"System"', False, [], B, R);
      FRec.Add(C_B, Ok, TT4e8.Tail(B.StdOut, TAIL_LINES));
      if not Ok then
      begin
        TT4e8.NotReached(FRec, Ids, FRec.Count, 'EncodingHarness did not build');
        Exit;
      end;
      var Harness: string:= TPath.Combine(Fx.P('out'), 'EncodingHarness.exe');
      RunCases(FRec, Fx, Harness, Latin1, Utf8);
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Utf8.Free;
    Latin1.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e8TexteditEncodingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8TexteditEncodingTest.TT4e8TexteditEncodingCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8TexteditEncodingCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8TexteditEncodingTest);

end.
