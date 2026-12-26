unit DLT.T4fs4.LspLooseOpenScalingGuard;

/// <summary>Twin of run_lsp_loose_open_scaling_guard.ps1 (X-23): opening a LOOSE file (one no --db index owns) costs process CPU roughly
/// LINEAR in the file's size. One lsp session per size (2500 and 10000 lines of the INBOX shape: a const array plus one long procedure body)
/// sends initialize, didOpen, semanticTokens/full, shutdown; controls: pchar-arithmetic fires on the ONE real PChar step (after the long block)
/// and nowhere else, semanticTokens returns tokens; budgets: 4x the lines under 6x the CPU, the large open under 60000 ms CPU. REDFIX2-167:
/// duplicate-code still streams an over-cap family (450 distinct copies -> 449 findings).</summary>
/// <remarks>10 tests, 1:1 with the runner's Check lines. Process CPU time (user + kernel) of the spawned child, not wall time
/// (TS4.RunCpu). The session has an unrelated scratch --db so the measured file is loose; DRAGLINT_CONTEXT_DEFAULTS points at a missing scratch
/// file. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_loose_open_scaling_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspLooseOpenScalingGuardTest = class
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
    procedure T1LspLooseOpenScalingGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Classes,
  System.IOUtils,
  System.Math,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  SMALL_LINES = 2500;
  MAX_RATIO = 6.0;
  MAX_LARGE_CPU_MS = 60000;
  KILL_AFTER_MS = 180000;
  DUP_COPIES = 450;
  ID_TOKENS = 11;
  ID_SHUT = 2;
  ID_FINISHED = 'the 10000-line open finished (not killed after 180000 ms)';
  ID_RATIO = '4x the lines costs under 6 x the CPU (near-linear)';
  ID_CPU = 'the 10000-line open uses under 60000 ms CPU';
  ID_DUP = 'CONTROL: duplicate-code still streams an over-cap family (450 distinct copies -> 449 findings)';

type
  TMeasure = record
    Lines: Integer;
    CpuMs: Int64;
    Killed: Boolean;
    PLine: Integer;
    PcharLines: TArray<Integer>;
    Tokens: Integer;
  end;

/// <summary>The runners' Measure-LooseOpen: generates the unit, runs one session, returns CPU, the pchar-arithmetic lines and the token count.</summary>
function MeasureLooseOpen(pFx: TC4Fx; const pDb: string; pLines: Integer): TMeasure;
begin
  var Dir: string:= pFx.P('s' + IntToStr(pLines));
  TDirectory.CreateDirectory(Dir);
  var NA: Integer:= pLines div 4;  // dl:ok magic-literal@6393 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  var NB: Integer:= pLines - NA;
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit uBig;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  CBig: array[0..' + IntToStr(NA - 1) + '] of Integer = ('#13#10);
    for var I: Integer:= 0 to NA - 2 do
      Sb.Append('    ' + IntToStr(I) + ','#13#10);
    Sb.Append('    ' + IntToStr(NA - 1) + ');'#13#10#13#10'procedure Big;'#13#10#13#10'implementation'#13#10#13#10'procedure Big;'#13#10'var'#13#10'  X: Integer;'#13#10 +
      '  P: PChar;'#13#10'begin'#13#10'  X := 0;'#13#10);
    for var I: Integer:= 0 to NB - 1 do
      Sb.Append('  X := X + ' + IntToStr(I) + '; // step'#13#10);
    Sb.Append('  P := P + 1;'#13#10'end;'#13#10#13#10'end.'#13#10);
    var Text: string:= Sb.ToString;
    var Fn: string:= TPath.Combine(Dir, 'uBig.pas');
    TFile.WriteAllText(Fn, Text, TEncoding.ASCII);
    { OFF by default since 2.8; the language server gets no --enable, so the file's own config switches it on }
    TFile.WriteAllText(TPath.Combine(Dir, 'drag-lint-lint.json'), '{"enabled":["pchar-arithmetic"]}', TEncoding.ASCII);
    Result.PLine:= 0;
    var K: Integer:= 0;
    for var Ln: string in Text.Split([#13#10]) do
    begin
      if Ln = '  P := P + 1;' then
        Result.PLine:= K;
      Inc(K);
    end;
    var Uri: string:= TS4.Uri(Fn);
    var Stdin: string:= TS4.Hdr + TS4.Open(Uri, Text) + TT4fRpc.Frame(TT4fRpc.Msg(ID_TOKENS, 'textDocument/semanticTokens/full',
      '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')) + TT4fRpc.Frame(TT4fRpc.Msg(ID_SHUT, 'shutdown', '{}'));
    TFile.WriteAllText(TPath.Combine(Dir, 'in.txt'), Stdin, TUTF8Encoding.Create(False));
    var Raw: string;
    Result.CpuMs:= TS4.RunCpu(TS2.Exe, ['lsp', '--db', TT4fDb.Guard(pDb)], TPath.Combine(Dir, 'in.txt'), Dir, KILL_AFTER_MS, Raw, Result.Killed);
    Result.Lines:= pLines;
    Result.PcharLines:= nil;
    Result.Tokens:= 0;
    var R: TT4fRpcResult:= TT4fRpcResult.Create;
    try
      TT4fRpc.ParseFramed(Raw, R);
      for var D: TJSONObject in TS4.LastDiags(R, Uri) do
      try
        if D.GetValue<string>('code', '') = 'pchar-arithmetic' then
          Result.PcharLines:= Result.PcharLines + [D.GetValue<Integer>('range.start.line', -1)];
      finally
        D.Free;
      end;
      var V: TJSONValue:= R.ResultOf(ID_TOKENS);
      if V is TJSONObject then
      begin
        var Data: TJSONArray:= TJSONObject(V).GetValue<TJSONArray>('data', nil);
        if Data <> nil then
          Result.Tokens:= Data.Count;
      end;
    finally
      R.Free;
    end;
  finally
    Sb.Free;
  end;
end;

procedure TDLT4fs4LspLooseOpenScalingGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4ls');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    // a tiny unrelated index, passed as --db: the session has a configured store that does NOT own the measured file (so it is loose)
    Fx.Put('other\uOther.pas', 'unit uOther;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
    var Db: string:= Fx.P('other.sqlite');
    TS2.Index(Fx, Fx.P('other'), Db);
    var S: TMeasure:= MeasureLooseOpen(Fx, Db, SMALL_LINES);
    var L: TMeasure:= MeasureLooseOpen(Fx, Db, SMALL_LINES * 4);  // dl:ok magic-literal@6d4a -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    for var M: TMeasure in [S, L] do
    begin
      var Has: Boolean:= False;
      for var P: Integer in M.PcharLines do
        if P = M.PLine then
          Has:= True;
      FRec.Add('CONTROL (' + IntToStr(M.Lines) + '): pchar-arithmetic fires on the one PChar step, after the long block', Has, 'want line ' + IntToStr(M.PLine));
      FRec.Add('CONTROL (' + IntToStr(M.Lines) + '): no pchar-arithmetic on the Integer steps', Length(M.PcharLines) = 1, 'count=' + IntToStr(Length(M.PcharLines)));
      FRec.Add('CONTROL (' + IntToStr(M.Lines) + '): semanticTokens returns tokens', M.Tokens > 0, 'data=' + IntToStr(M.Tokens));
    end;
    FRec.Add(ID_FINISHED, not L.Killed);
    var Ratio: Double:= (if S.CpuMs > 0 then RoundTo(L.CpuMs / S.CpuMs, -2) else 999);  // dl:ok large-magic-number@19d6, magic-literal@19d6 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    FRec.Add(ID_RATIO, Ratio < MAX_RATIO, 'ratio=' + Ratio.ToString(TFormatSettings.Invariant));
    FRec.Add(ID_CPU, L.CpuMs < MAX_LARGE_CPU_MS, 'cpu=' + IntToStr(L.CpuMs) + ' ms');
    // REDFIX2-167: 450 DISTINCT copies of one routine body (every window bucket over the 400 cap, copies far apart)
    var Dup: TStringBuilder:= TStringBuilder.Create;
    try
      Dup.Append('unit uDup;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10);
      for var K: Integer:= 0 to DUP_COPIES - 1 do
      begin
        Dup.Append('procedure P' + IntToStr(K) + '(var A, B: Integer; const S: string);'#13#10'begin'#13#10'  if A > B then A := B - Length(S) else B := A + Length(S);'#13#10);
        Dup.Append('  while A < B do begin Inc(A, 2); Dec(B); end;'#13#10'  if S = '''' then Exit;'#13#10'  A := A * B + Ord(S[1]) - Pos(''x'', S);'#13#10 +
          '  B := (A div 3) mod 7;'#13#10'  while A < 100 do'#13#10'  begin'#13#10'    A := A + B;'#13#10'    if A mod 2 = 0 then B := B + 1;'#13#10'  end;'#13#10 +
          '  for A := 1 to 10 do'#13#10'    C := C + A * B;'#13#10'  repeat'#13#10'    B := B - 1;'#13#10'  until B <= 0;'#13#10 +
          '  case A of'#13#10'    1: B := 2;'#13#10'    2: C := 3;'#13#10'  else A := 0;'#13#10'  end;'#13#10'end;'#13#10#13#10);
      end;
      Dup.Append('end.'#13#10);
      Fx.Put('dup\uDup.pas', Dup.ToString);
    finally
      Dup.Free;
    end;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(TS2.Txt(Fx, ['lint', Fx.P('dup\uDup.pas'), '--rule', 'duplicate-code', '--json']));
    var N: Integer:= 0;
    try
      if J is TJSONArray then
        for var V: TJSONValue in TJSONArray(J) do
          if (V as TJSONObject).GetValue<string>('rule', '') = 'duplicate-code' then
            Inc(N);
    finally
      J.Free;
    end;
    FRec.Add(ID_DUP, N = DUP_COPIES - 1, 'findings=' + IntToStr(N));
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspLooseOpenScalingGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspLooseOpenScalingGuardTest.T1LspLooseOpenScalingGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspLooseOpenScalingGuardCheck', [
    'CONTROL (2500): pchar-arithmetic fires on the one PChar step, after the long block', 'CONTROL (2500): no pchar-arithmetic on the Integer steps',
    'CONTROL (2500): semanticTokens returns tokens', 'CONTROL (10000): pchar-arithmetic fires on the one PChar step, after the long block',
    'CONTROL (10000): no pchar-arithmetic on the Integer steps', 'CONTROL (10000): semanticTokens returns tokens', ID_FINISHED, ID_RATIO, ID_CPU, ID_DUP]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspLooseOpenScalingGuardTest);

end.
