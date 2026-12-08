unit DLT.T4fs5.LspUsagesGuard;

/// <summary>Twin of run_lsp_usages_guard.ps1: `draglint/usages` must answer with EXACTLY the payload `usages --format json` prints (same keys, same content after a JSON round-trip), and the comparison must not be vacuous (declarations and calls both non-empty).</summary>
/// <remarks>Same 5 checks as the runner (1:1). One scripted LSP session (stdin from a file, spawned private engine, scratch DB indexed from the uLib / uApp fixture) beside the spawned CLI verb. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_usages_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5LspUsagesGuardTest = class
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
    procedure T1LspUsagesCheck(const pId: string);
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
  LibSrc = 'unit uLib;'#10'interface'#10'function Compute(const A: Integer): Integer;'#10'implementation'#10'function Compute(const A: Integer): Integer;'#10'begin'#10'  Result := A * 2;'#10'end;'#10'end.'#10;
  AppSrc = 'unit uApp;'#10'interface'#10'procedure Run;'#10'procedure RunTwice;'#10'implementation'#10'uses'#10'  uLib;'#10'procedure Run;'#10'var'#10'  N: Integer;'#10'begin'#10 +
    '  N := Compute(21);'#10'end;'#10'procedure RunTwice;'#10'var'#10'  N: Integer;'#10'begin'#10'  N := Compute(1) + Compute(2);'#10'end;'#10'end.'#10;
  Keys: array[0..9] of string = ('name', 'width', 'declarations', 'reads', 'writes', 'calls', 'types', 'attributes', 'events', 'impact');

procedure TDLT4fs5LspUsagesGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-usages');
  try
    Fx.Put('src\uLib.pas', LibSrc);
    Fx.Put('src\uApp.pas', AppSrc);
    TT4s1.Idx(Fx, Fx.P('src'), '');
    FRec.Add('1. SANITY: the index exists', TFile.Exists(Fx.Db));
    var Cli: TJSONValue:= TT4s5.CutJson(TT3.Go(Fx, ['usages', '--name', 'Compute', '--db', TT4fDb.Guard(Fx.Db), '--format', 'json']).StdOut);
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [TT4fLspReq.Req('draglint/usages', '{"name":"Compute"}')]);
    try
      var Lsp: TJSONValue:= R.ResultOf(11);
      FRec.Add('2. draglint/usages answered at all', (Lsp <> nil) and (Lsp is TJSONObject), 'an engine without the method replies -32601 and this stays null');
      if Lsp is TJSONObject then
      begin
        FRec.Add('3. the payload is NON-EMPTY (decls + calls), so 4 means something', (TT4s5.Cnt(Lsp, 'declarations') > 0) and (TT4s5.Cnt(Lsp, 'calls') > 0),
          'decls=' + IntToStr(TT4s5.Cnt(Lsp, 'declarations')) + ' calls=' + IntToStr(TT4s5.Cnt(Lsp, 'calls')));
        var Missing: string:= '';
        for var K: string in Keys do
          if Lsp.FindValue(K) = nil then
            Missing:= Missing + (if Missing = '' then '' else ', ') + K;
        FRec.Add('4. every key the CLI emits is present', Missing = '', 'missing: ' + Missing);
        FRec.Add('5. the LSP payload EQUALS the CLI payload', (Cli <> nil) and (Cli.ToString = Lsp.ToString), 'if this fails the two shapes have drifted');
      end
      else
      begin
        FRec.Add('3. the payload is NON-EMPTY (decls + calls), so 4 means something', False, 'no LSP answer');
        FRec.Add('4. every key the CLI emits is present', False, 'no LSP answer');
        FRec.Add('5. the LSP payload EQUALS the CLI payload', False, 'no LSP answer');
      end;
    finally
      R.Free;
      Cli.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5LspUsagesGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5LspUsagesGuardTest.T1LspUsagesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspUsagesCheck', ['1. SANITY: the index exists', '2. draglint/usages answered at all', '3. the payload is NON-EMPTY (decls + calls), so 4 means something',
    '4. every key the CLI emits is present', '5. the LSP payload EQUALS the CLI payload']);
  TDUnitX.RegisterTestFixture(TDLT4fs5LspUsagesGuardTest);

end.
