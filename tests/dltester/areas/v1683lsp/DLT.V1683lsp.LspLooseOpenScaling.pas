unit DLT.V1683lsp.LspLooseOpenScaling;

/// <summary>Twin of run_lsp_loose_open_scaling_guard.ps1 (X-23): opening a LOOSE file (one no --db index owns) costs time roughly LINEAR in the file's size. One spawned `lsp --db other.sqlite` session per size sends initialize, didOpen (with the buffer text), semanticTokens/full and shutdown; the unit shape is the INBOX shape (a const array plus one long procedure body of `X := X + n; // step` lines) at 2500 and 4 x 2500 lines, and the CPU time of the two sessions is compared (CPU, not wall: the battery runs beside other lanes). Positive controls: both sizes publish a pchar-arithmetic diagnostic on the ONE real PChar step (after the long block), none on the Integer steps, and semanticTokens returns tokens.</summary>
/// <remarks>Same 10 checks as the runner (1:1, same names). The duplicate-code control uses the 1.68.3 enlarged fixture (about 220 tokens per copy, past the 150-token default, as in commit b00f70813), in the runner and here alike. CPU time comes from TDLProcResult.CpuMs (GetProcessTimes of the engine process, the runner's TotalProcessorTime). Category v1683lsp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_loose_open_scaling_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v1683lsp')]
  TDLV1683lspLspLooseOpenScalingTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LooseOpenCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Math,
  DLT.Paths,
  DLT.Process,
  DLT.Json,
  DLT.T4f.Common;

const
  SmallLines = 2500;
  LargeFactor = 4;
  MaxRatio = 6;
  MaxLargeCpuMs = 60000;
  KillAfterMs = 180000;
  PcharRule = 'pchar-arithmetic';
  TokensId = T4F_LSP_ID_FIRST;
  QuarterDivisor = 4;
  DupCopies = 450;
  DupRule = 'duplicate-code';
  DupCheckId = 'CONTROL: duplicate-code still streams an over-cap family (450 distinct copies -> 449 findings)';

type
  /// <summary>What one measured session produced (the runner's pscustomobject).</summary>
  TMeasure = record
    Lines: Integer;
    CpuMs: Int64;
    WallMs: Int64;
    Killed: Boolean;
    PLine: Integer;
    PcharLines: TArray<Integer>;
    Tokens: Integer;
  end;

/// <summary>The unit of the INBOX shape: a const array (a quarter of the lines) plus one procedure with a long body and one PChar step at the end.</summary>
function BigUnit(pLines: Integer): string;
begin
  var Na: Integer:= pLines div QuarterDivisor;
  var Nb: Integer:= pLines - Na;
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit uBig;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  CBig: array[0..' + IntToStr(Na - 1) + '] of Integer = ('#13#10);
    for var I: Integer:= 0 to Na - 2 do Sb.Append('    ' + IntToStr(I) + ','#13#10);
    Sb.Append('    ' + IntToStr(Na - 1) + ');'#13#10#13#10'procedure Big;'#13#10#13#10'implementation'#13#10#13#10 +
      'procedure Big;'#13#10'var'#13#10'  X: Integer;'#13#10'  P: PChar;'#13#10'begin'#13#10'  X := 0;'#13#10);
    for var I: Integer:= 0 to Nb - 1 do Sb.Append('  X := X + ' + IntToStr(I) + '; // step'#13#10);
    Sb.Append('  P := P + 1;'#13#10'end;'#13#10#13#10'end.'#13#10);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

/// <summary>The runner's Measure-LooseOpen: one session over a fresh unit of pLines lines, the engine's own --db being an unrelated index.</summary>
function MeasureLooseOpen(pFx: TC4Fx; const pExe, pDb: string; pLines: Integer): TMeasure;
begin
  Result:= Default(TMeasure);
  Result.Lines:= pLines;
  var Text: string:= BigUnit(pLines);
  var Rel: string:= 's' + IntToStr(pLines) + '\uBig.pas';
  pFx.Put(Rel, Text);
  { OFF by default since 2.8; the language server gets no --enable, so the file's own config switches it on }
  pFx.Put('s' + IntToStr(pLines) + '\drag-lint-lint.json', '{"enabled":["' + PcharRule + '"]}');
  var K: Integer:= 0;
  for var Ln: string in Text.Split([#13#10]) do
  begin
    if Ln = '  P := P + 1;' then Result.PLine:= K;
    Inc(K);
  end;
  var Uri: string:= TT4fRpc.FileUri(pFx.P(Rel));
  var DidOpen: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(Text) + '}}';
  var R: TT4fRpcResult:= TT4fRpc.LspSession(pExe, pFx.P('s' + IntToStr(pLines)), pDb,
    [TT4fLspReq.Note('textDocument/didOpen', DidOpen),
     TT4fLspReq.Req('textDocument/semanticTokens/full', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')],
    [], KillAfterMs);
  try
    Result.CpuMs:= R.Proc.CpuMs;
    Result.WallMs:= R.Proc.ElapsedMs;
    Result.Killed:= R.Proc.TimedOut;
    for var N: TJSONObject in R.Notifications('textDocument/publishDiagnostics') do
    begin
      var P: TJSONValue:= N.GetValue('params');
      if (P = nil) or (P.GetValue<string>('uri', '') <> Uri) then Continue;
      Result.PcharLines:= [];
      var Diags: TJSONArray:= P.GetValue<TJSONArray>('diagnostics', nil);
      if Diags <> nil then
        for var D: TJSONValue in Diags do
          if D.GetValue<string>('code', '') = PcharRule then
            Result.PcharLines:= Result.PcharLines + [D.GetValue<Integer>('range.start.line', -1)];
    end;
    var Res: TJSONValue:= R.ResultOf(TokensId);
    if (Res <> nil) and (Res is TJSONObject) then
    begin
      var Data: TJSONArray:= Res.GetValue<TJSONArray>('data', nil);
      if Data <> nil then Result.Tokens:= Data.Count;
    end;
  finally
    R.Free;
  end;
end;

/// <summary>The REDFIX2-167 fixture: DupCopies distinct copies of one routine body (about 220 tokens each, so a 150-token window inside a copy never holds the procedure name).</summary>
function DupUnit: string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit uDup;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10);
    for var K: Integer:= 0 to DupCopies - 1 do
    begin
      Sb.Append('procedure P' + IntToStr(K) + '(var A, B: Integer; const S: string);'#13#10'begin'#13#10 +
        '  if A > B then A := B - Length(S) else B := A + Length(S);'#13#10);
      Sb.Append('  while A < B do begin Inc(A, 2); Dec(B); end;'#13#10'  if S = '''' then Exit;'#13#10 +
        '  A := A * B + Ord(S[1]) - Pos(''x'', S);'#13#10'  B := (A div 3) mod 7;'#13#10 +
        '  while A < 100 do'#13#10'  begin'#13#10'    A := A + B;'#13#10'    if A mod 2 = 0 then B := B + 1;'#13#10'  end;'#13#10 +
        '  for A := 1 to 10 do'#13#10'    C := C + A * B;'#13#10'  repeat'#13#10'    B := B - 1;'#13#10'  until B <= 0;'#13#10 +
        '  case A of'#13#10'    1: B := 2;'#13#10'    2: C := 3;'#13#10'  else A := 0;'#13#10'  end;'#13#10'end;'#13#10#13#10);
    end;
    Sb.Append('end.'#13#10);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;
/// <summary>True when pValue is in pList.</summary>
function InList(const pList: TArray<Integer>; pValue: Integer): Boolean;
begin
  Result:= False;
  for var V: Integer in pList do
    if V = pValue then Exit(True);
end;

/// <summary>The runner's list text: values joined with commas.</summary>
function ListText(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var V: Integer in pList do Result:= Result + (if Result = '' then '' else ',') + IntToStr(V);
end;

/// <summary>The three CONTROL check names of one size, in the runner's order.</summary>
function ControlIds(pLines: Integer): TArray<string>;
begin
  Result:= [
    Format('CONTROL (%d): pchar-arithmetic fires on the one PChar step, after the long block', [pLines]),
    Format('CONTROL (%d): no pchar-arithmetic on the Integer steps', [pLines]),
    Format('CONTROL (%d): semanticTokens returns tokens', [pLines])];
end;

procedure TDLV1683lspLspLooseOpenScalingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v1683lsp-loose');
  try
    var Exe: string:= TDLPaths.EngineExe;
    // A tiny unrelated index, passed as --db: the session has a configured store that does NOT own the measured file.
    Fx.Put('other\uOther.pas', 'unit uOther;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
    var Db: string:= Fx.P('other.sqlite');
    Fx.Index(Fx.P('other'), Db);
    var S: TMeasure:= MeasureLooseOpen(Fx, Exe, Db, SmallLines);
    var L: TMeasure:= MeasureLooseOpen(Fx, Exe, Db, SmallLines * LargeFactor);
    for var M: TMeasure in [S, L] do
    begin
      var Ids: TArray<string>:= ControlIds(M.Lines);
      FRec.Add(Ids[0], InList(M.PcharLines, M.PLine), Format('want line %d, got [%s]', [M.PLine, ListText(M.PcharLines)]));
      FRec.Add(Ids[1], Length(M.PcharLines) = 1, Format('count=%d', [Length(M.PcharLines)]));
      FRec.Add(Ids[2], M.Tokens > 0, Format('data=%d', [M.Tokens]));
    end;
    FRec.Add(Format('the %d-line open finished (not killed after %d ms)', [L.Lines, KillAfterMs]), not L.Killed);
    var Ratio: Double:= (if S.CpuMs > 0 then RoundTo(L.CpuMs / S.CpuMs, -2) else 999);  // dl:ok magic-literal@19d6, large-magic-number@19d6 -- REVIEWED 2026-12-11 INT-1683: 999 is the no-baseline-CPU sentinel ratio that fails the check
    FRec.Add(Format('4x the lines costs under %d x the CPU (near-linear)', [MaxRatio]), Ratio < MaxRatio, 'ratio=' + FloatToStr(Ratio));  // dl:ok locale-sensitive-conversion@9f92 -- REVIEWED 2026-12-11 INT-1683: diagnostic text only; the pass/fail test is the numeric compare
    FRec.Add(Format('the %d-line open uses under %d ms CPU', [L.Lines, MaxLargeCpuMs]), L.CpuMs < MaxLargeCpuMs, Format('cpu=%d ms', [L.CpuMs]));
    // REDFIX2-167: the over-cap bucket stream stays alive (450 distinct copies -> 449 findings)
    Fx.Put('dup\uDup.pas', DupUnit);
    var Dup: TDLProcResult:= TDLProcess.Run(Exe, ['lint', Fx.P('dup\uDup.pas'), '--rule', DupRule, '--json'], Fx.P('dup'));
    var DupCount: Integer:= TDLJson.Findings(Dup.StdOut).CountOf(DupRule);
    FRec.Add(DupCheckId, DupCount = DupCopies - 1, Format('findings=%d', [DupCount]));
  finally
    Fx.Free;
  end;
end;

procedure TDLV1683lspLspLooseOpenScalingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV1683lspLspLooseOpenScalingTest.T1LooseOpenCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LooseOpenCheck', ControlIds(SmallLines) + ControlIds(SmallLines * LargeFactor) + [
    Format('the %d-line open finished (not killed after %d ms)', [SmallLines * LargeFactor, KillAfterMs]),
    Format('4x the lines costs under %d x the CPU (near-linear)', [MaxRatio]),
    Format('the %d-line open uses under %d ms CPU', [SmallLines * LargeFactor, MaxLargeCpuMs]), DupCheckId]);
  TDUnitX.RegisterTestFixture(TDLV1683lspLspLooseOpenScalingTest);
end.
