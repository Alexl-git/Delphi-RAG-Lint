unit DLT.T4fs6.V152N3wide;

/// <summary>Twin of run_v152_N3WIDE.ps1: Find Usages WIDTH must reach the LSP path (owner N3, 1.52). For each width (narrow, wide, very-wide) the
/// CLI `usages --format json` and the LSP request draglint/usages answer the same payload; the transitive-caller `impact` group is empty at narrow
/// and non-empty at wide and very-wide (Compute has two callers, the positive control); the LSP wide answer differs from the LSP narrow one.</summary>
/// <remarks>14 tests, 1:1 with the runner's Check lines (3 widths x a..d, the sanity check and the closing wide-vs-narrow check). One scripted
/// `lsp --db` session on a scratch fixture DB (spawned private engine), three CLI `usages` calls. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_N3WIDE.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6V152N3wideTest = class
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
    procedure T1V152N3wideCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common;

const
  ID_SANE = 'N3W-0 SANITY: the fixture index exists';
  ID_X = 'N3W-x LSP wide answer differs from LSP narrow answer';
  WIDTHS: array[0..2] of string = ('narrow', 'wide', 'very-wide');
  SUFFIX: array[0..3] of string = (
    'a CLI impact count matches the width (narrow 0, else > 0)',
    'b LSP answered draglint/usages',
    'c LSP impact count matches the width (narrow 0, else > 0)',
    'd LSP payload EQUALS the CLI payload');
  ID_FIRST_REQ = 10;
  LIB_SRC = 'unit uLib;'#10#10'interface'#10#10'function Compute(const A: Integer): Integer;'#10#10'implementation'#10#10 +
    'function Compute(const A: Integer): Integer;'#10'begin'#10'  Result := A * 2;'#10'end;'#10#10'end.'#10;
  APP_SRC = 'unit uApp;'#10#10'interface'#10#10'procedure Run;'#10'procedure RunTwice;'#10'procedure Outer;'#10#10'implementation'#10#10'uses'#10'  uLib;'#10#10 +
    'procedure Run;'#10'var'#10'  N: Integer;'#10'begin'#10'  N := Compute(21);'#10'end;'#10#10'procedure RunTwice;'#10'var'#10'  N: Integer;'#10'begin'#10 +
    '  N := Compute(1) + Compute(2);'#10'end;'#10#10'procedure Outer;'#10'begin'#10'  Run;'#10'end;'#10#10'end.'#10;

function CheckId(const pWidth: string; pK: Integer): string;
begin
  Result:= 'N3W-' + pWidth + '-' + SUFFIX[pK];
end;

/// <summary>JSON text of the impact member of an answer ('null' when absent, as PowerShell ConvertTo-Json of ).</summary>
function ImpJson(pV: TJSONValue): string;
begin
  var I: TJSONValue:= TJSONObject(pV).GetValue('impact');
  Result:= (if I = nil then 'null' else I.ToJSON);
end;

procedure TDLT4fs6V152N3wideTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6n3w');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('src\uLib.pas', LIB_SRC);
    Fx.Put('src\uApp.pas', APP_SRC);
    var Db: string:= TT4fDb.Guard(Fx.P('app.sqlite'));
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add(ID_SANE, FileExists(Db));
    var Stdin: string:= TS4.Hdr;
    for var I: Integer:= 0 to High(WIDTHS) do
      Stdin:= Stdin + TT4fRpc.Frame(TT4fRpc.Msg(ID_FIRST_REQ + I, 'draglint/usages', '{"name":"Compute","width":"' + WIDTHS[I] + '"}'));  // dl:ok concat-in-loop@b59f -- REVIEWED 2026-12-08 DTEST4F: a short failure-detail string, at most a few iterations
    Stdin:= Stdin + TS4.Tail(3);  // dl:ok magic-literal@4da4 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R: TT4fRpcResult:= TS4.Lsp(Fx, ['--db', Db], Stdin);
    try
      for var I: Integer:= 0 to High(WIDTHS) do
      begin
        var W: string:= WIDTHS[I];
        var Cli: TJSONObject:= TS6.ObjIn(TS2.Txt(Fx, ['usages', '--name', 'Compute', '--width', W, '--db', Db, '--format', 'json']));
        try
          var Lsp: TJSONValue:= R.ResultOf(ID_FIRST_REQ + I);
          var CliImp: Integer:= TS6.ArrCount(Cli, 'impact');
          FRec.Add(CheckId(W, 0), (if W = 'narrow' then CliImp = 0 else CliImp > 0), 'cli impact=' + IntToStr(CliImp));
          FRec.Add(CheckId(W, 1), Lsp <> nil);
          if Lsp <> nil then
          begin
            var LspImp: Integer:= TS6.ArrCount(Lsp, 'impact');
            FRec.Add(CheckId(W, 2), (if W = 'narrow' then LspImp = 0 else LspImp > 0), 'lsp impact=' + IntToStr(LspImp));
            var CliTxt: string:= (if Cli <> nil then Cli.ToJSON else '');
            FRec.Add(CheckId(W, 3), CliTxt = Lsp.ToJSON, 'CLI=' + CliTxt + '  LSP=' + Lsp.ToJSON);  // dl:ok magic-literal@def6 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
          end;
        finally
          Cli.Free;
        end;
      end;
      var N: TJSONValue:= R.ResultOf(ID_FIRST_REQ);
      var Wd: TJSONValue:= R.ResultOf(ID_FIRST_REQ + 1);
      if (N is TJSONObject) and (Wd is TJSONObject) then
        FRec.Add(ID_X, ImpJson(N) <> ImpJson(Wd));
    finally
      R.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6V152N3wideTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6V152N3wideTest.T1V152N3wideCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= [ID_SANE];
  for var W: string in WIDTHS do
    for var K: Integer:= 0 to High(SUFFIX) do
      Result:= Result + [CheckId(W, K)];
  Result:= Result + [ID_X];
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1V152N3wideCheck', AllIds);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6V152N3wideTest);

end.
