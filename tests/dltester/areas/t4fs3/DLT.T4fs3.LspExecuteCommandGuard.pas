unit DLT.T4fs3.LspExecuteCommandGuard;

/// <summary>Twin of run_lsp_execute_command_guard.ps1: `workspace/executeCommand` advertises draglint.showCallers, answers the call-site rows (file, line deduplicated: Thrice 3, Once 1, Never []), and answers -32601 for an unknown command and -32602 for missing or ill-typed arguments.</summary>
/// <remarks>Same 12 checks as the runner (1:1). One scripted session (ids 11..16 here; the runner used 10..15) against a spawned private engine on a scratch fixture DB. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_execute_command_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspExecuteCommandGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the session once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspExecuteCommandCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs3.Common;

const
  IdThrice = 11;
  IdOnce = 12;
  IdNever = 13;
  IdUnknown = 14;
  IdOneArg = 15;
  IdIllTyped = 16;

/// <summary>The 0-based lines of pText that match pPattern, in order.</summary>
function LinesOf(const pText, pPattern: string): TArray<Integer>;
begin
  Result:= nil;
  var N: Integer:= TT4s3.LineRx(pText, pPattern);
  while N >= 0 do
  begin
    Result:= Result + [N];
    N:= TT4s3.LineRx(pText, pPattern, N + 1);
  end;
end;

/// <summary>The error code of request pId as text, '' when it has no error.</summary>
function ErrCode(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= TT4s1.Str(pR.ErrorOf(pId), 'code');
end;

procedure TDLT4fs3LspExecuteCommandGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-exec');
  try
    Fx.Put('src\uLens.pas', LensSrc);
    FRec.Add('fixture indexed', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    var UriJ: string:= TT4fRpc.JStr(TT4fRpc.FileUri(Fx.P('src\uLens.pas')));
    var ThriceDecl: Integer:= LinesOf(LensSrc, '^\s*procedure Thrice;')[0];
    var OnceDecl: Integer:= LinesOf(LensSrc, '^\s*procedure Once;')[0];
    var NeverDecl: Integer:= LinesOf(LensSrc, '^\s*procedure Never;')[0];
    var ThriceSites: TArray<Integer>:= LinesOf(LensSrc, '^\s*T\.Thrice;');
    var OnceSites: TArray<Integer>:= LinesOf(LensSrc, '^\s*T\.Once;');
    const Cmd = 'workspace/executeCommand';
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [
      TT4fLspReq.Req(Cmd, '{"command":"draglint.showCallers","arguments":[' + UriJ + ',' + IntToStr(ThriceDecl) + ']}'),
      TT4fLspReq.Req(Cmd, '{"command":"draglint.showCallers","arguments":[' + UriJ + ',' + IntToStr(OnceDecl) + ']}'),
      TT4fLspReq.Req(Cmd, '{"command":"draglint.showCallers","arguments":[' + UriJ + ',' + IntToStr(NeverDecl) + ']}'),
      TT4fLspReq.Req(Cmd, '{"command":"draglint.nosuch","arguments":[]}'),
      TT4fLspReq.Req(Cmd, '{"command":"draglint.showCallers","arguments":[' + UriJ + ']}'),
      TT4fLspReq.Req(Cmd, '{"command":"draglint.showCallers","arguments":[5,"x"]}')]);
    try
      var Advertised: Boolean:= False;
      for var V: TJSONValue in TT4s1.Arr(R.ResultOf(1), 'capabilities.executeCommandProvider.commands') do
        if V.Value = 'draglint.showCallers' then
          Advertised:= True;
      FRec.Add('initialize advertises executeCommandProvider.commands with draglint.showCallers', Advertised);
      var T: TJSONValue:= R.ResultOf(IdThrice);
      FRec.Add('the method answered (not -32601)', (T <> nil) and (R.ErrorOf(IdThrice) = nil), 'error=' + TT4s3.ErrText(R, IdThrice));
      if (T = nil) or (R.ErrorOf(IdThrice) <> nil) then
        Exit;
      var Rows: TJSONArray:= (if T is TJSONArray then TJSONArray(T) else TJSONArray.Create);
      try
        FRec.Add('Thrice: exactly three call-site rows (file,line dedup)', Rows.Count = 3, 'got=' + Rows.ToString);  // dl:ok magic-literal@9371 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
        var Got: TList<Integer>:= TList<Integer>.Create;
        try  // dl:ok nested-try-depth@3c24 -- REVIEWED 2026-12-08 DTEST4F: scratch folder, session result and per-arm result each need their own try-finally; splitting the arm across routines would scatter the runner's check order
          for var V: TJSONValue in Rows do
            Got.Add(StrToIntDef(TT4s1.Str(V, 'line'), -1));
          Got.Sort;
          var GotS, WantS: string;
          for var N: Integer in Got do
            GotS:= GotS + (if GotS = '' then '' else ',') + IntToStr(N);
          for var N: Integer in ThriceSites do
            WantS:= WantS + (if WantS = '' then '' else ',') + IntToStr(N);
          FRec.Add('Thrice: the rows are the call-site lines (' + WantS + ')', GotS = WantS, 'got=' + GotS);
        finally
          Got.Free;
        end;
        var Bad: Integer:= 0;
        for var V: TJSONValue in Rows do
          if not (TT4s1.Str(V, 'uri').StartsWith('file:') and TT4s1.Str(V, 'uri').EndsWith('uLens.pas')) or (V.FindValue('character') = nil) then
            Inc(Bad);
        FRec.Add('Thrice: every row names uLens.pas and has a character', Bad = 0);
      finally
        if T is not TJSONArray then
          Rows.Free;
      end;
      var O: TJSONValue:= R.ResultOf(IdOnce);
      FRec.Add('Once: one row on line ' + IntToStr(OnceSites[0]), (O is TJSONArray) and (TJSONArray(O).Count = 1) and
        (TT4s1.Str(TJSONArray(O).Items[0], 'line') = IntToStr(OnceSites[0])), 'got=' + (if O <> nil then O.ToString else ''));
      FRec.Add('Never: []', (R.ResultOf(IdNever) is TJSONArray) and (TJSONArray(R.ResultOf(IdNever)).Count = 0) and (R.ErrorOf(IdNever) = nil));
      FRec.Add('unknown command answers -32601', ErrCode(R, IdUnknown) = '-32601', 'got=' + TT4s3.ErrText(R, IdUnknown));
      FRec.Add('one argument answers -32602', ErrCode(R, IdOneArg) = '-32602', 'got=' + TT4s3.ErrText(R, IdOneArg));
      FRec.Add('ill-typed arguments answer -32602', ErrCode(R, IdIllTyped) = '-32602', 'got=' + TT4s3.ErrText(R, IdIllTyped));
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspExecuteCommandGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspExecuteCommandGuardTest.T1LspExecuteCommandCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspExecuteCommandCheck', ['fixture indexed', 'initialize advertises executeCommandProvider.commands with draglint.showCallers',
    'the method answered (not -32601)', 'Thrice: exactly three call-site rows (file,line dedup)', 'Thrice: the rows are the call-site lines (36,37,38)',
    'Thrice: every row names uLens.pas and has a character', 'Once: one row on line 39', 'Never: []', 'unknown command answers -32601',
    'one argument answers -32602', 'ill-typed arguments answer -32602']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspExecuteCommandGuardTest);

end.
