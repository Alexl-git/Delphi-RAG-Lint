unit DLT.T4fs5.LspUsageBucketsGuard;

/// <summary>Twin of run_lsp_usage_buckets_guard.ps1: `draglint/usages` files raise / handle refs under their own `raises` / `handles` arrays exactly as the CLI `usages` verb does (XT-RAISE), not under the catch-all `calls`.</summary>
/// <remarks>Same 9 checks as the runner (1:1). One scripted LSP session (stdin from a file, spawned private engine, scratch DB indexed from a fixture) beside the CLI `usages --format json` payload. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_usage_buckets_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5LspUsageBucketsGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the CLI and the LSP once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspUsageBucketsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs5.Common;

const
  ErrSrc =
    'unit uErr;'#10#10'interface'#10#10'uses'#10'  System.SysUtils;'#10#10'type'#10'  EMyFail = class(Exception);'#10#10'procedure Boom;'#10'procedure Guard;'#10#10 +
    'implementation'#10#10'procedure Boom;'#10'begin'#10'  raise EMyFail.Create(''x'');'#10'end;'#10#10'procedure Guard;'#10'begin'#10'  try'#10'    Boom;'#10'  except'#10 +
    '    on E: EMyFail do'#10'      Writeln(E.Message);'#10'  end;'#10'end;'#10#10'end.'#10;

function CliUsages(pFx: TC4Fx; const pName: string): TJSONValue;
begin
  Result:= TT4s5.CutJson(TT3.Go(pFx, ['usages', '--name', pName, '--db', TT4fDb.Guard(pFx.Db), '--format', 'json']).StdOut);
end;

procedure TDLT4fs5LspUsageBucketsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-ubuck');
  try
    Fx.Put('src\uErr.pas', ErrSrc);
    TT4s1.Idx(Fx, Fx.P('src'), '');
    FRec.Add('1. SANITY: the index exists', TFile.Exists(Fx.Db));
    var CliE: TJSONValue:= CliUsages(Fx, 'EMyFail');
    var CliB: TJSONValue:= CliUsages(Fx, 'Boom');
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [TT4fLspReq.Req('draglint/usages', '{"name":"EMyFail"}'), TT4fLspReq.Req('draglint/usages', '{"name":"Boom"}')]);
    try
      FRec.Add('2. NON-VACUITY: CLI reports raises and handles for EMyFail', (TT4s5.Cnt(CliE, 'raises') > 0) and (TT4s5.Cnt(CliE, 'handles') > 0),
        'raises=' + IntToStr(TT4s5.Cnt(CliE, 'raises')) + ' handles=' + IntToStr(TT4s5.Cnt(CliE, 'handles')) + ' (an index from before XT-RAISE has neither)');
      var LspE: TJSONValue:= R.ResultOf(11);
      var LspB: TJSONValue:= R.ResultOf(12);
      FRec.Add('3. draglint/usages answered', (LspE <> nil) and (LspB <> nil));
      if (LspE <> nil) and (LspB <> nil) then
      begin
        FRec.Add('4. the reply carries raises and handles keys', (LspE.FindValue('raises') <> nil) and (LspE.FindValue('handles') <> nil));
        FRec.Add('5. LSP raises equal the CLI raises', TT4s5.PosList(LspE, 'raises') = TT4s5.PosList(CliE, 'raises'));
        FRec.Add('6. LSP handles equal the CLI handles', TT4s5.PosList(LspE, 'handles') = TT4s5.PosList(CliE, 'handles'));
        var Moved: string:= '|' + TT4s5.PosList(CliE, 'raises') + '|' + TT4s5.PosList(CliE, 'handles') + '|';
        var Leak: Integer:= 0;
        for var V: TJSONValue in TT4s1.Arr(LspE, 'calls') do
          if Moved.Contains('|' + TT4s1.Str(V, 'file') + ':' + TT4s1.Str(V, 'line') + ':' + TT4s1.Str(V, 'col') + '|') then
            Inc(Leak);
        FRec.Add('7. NO raise/handle row is filed under calls', Leak = 0, 'leaked=' + IntToStr(Leak));
        FRec.Add('8. POSITIVE CONTROL: the ordinary call to Boom is still in calls', (TT4s5.Cnt(LspB, 'calls') > 0) and (TT4s5.Cnt(CliB, 'calls') = TT4s5.Cnt(LspB, 'calls')),
          'lsp calls=' + IntToStr(TT4s5.Cnt(LspB, 'calls')) + ' cli calls=' + IntToStr(TT4s5.Cnt(CliB, 'calls')));
        FRec.Add('9. the whole payload equals the CLI payload (EMyFail)', (CliE <> nil) and (CliE.ToString = LspE.ToString));
      end
      else
        for var Nm: string in ['4. the reply carries raises and handles keys', '5. LSP raises equal the CLI raises', '6. LSP handles equal the CLI handles',
          '7. NO raise/handle row is filed under calls', '8. POSITIVE CONTROL: the ordinary call to Boom is still in calls', '9. the whole payload equals the CLI payload (EMyFail)'] do
          FRec.Add(Nm, False, 'no LSP answer');
    finally
      R.Free;
      CliE.Free;
      CliB.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5LspUsageBucketsGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5LspUsageBucketsGuardTest.T1LspUsageBucketsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspUsageBucketsCheck', ['1. SANITY: the index exists', '2. NON-VACUITY: CLI reports raises and handles for EMyFail', '3. draglint/usages answered',
    '4. the reply carries raises and handles keys', '5. LSP raises equal the CLI raises', '6. LSP handles equal the CLI handles', '7. NO raise/handle row is filed under calls',
    '8. POSITIVE CONTROL: the ordinary call to Boom is still in calls', '9. the whole payload equals the CLI payload (EMyFail)']);
  TDUnitX.RegisterTestFixture(TDLT4fs5LspUsageBucketsGuardTest);

end.
