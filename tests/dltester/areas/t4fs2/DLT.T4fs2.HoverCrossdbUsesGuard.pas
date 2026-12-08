unit DLT.T4fs2.HoverCrossdbUsesGuard;

/// <summary>Twin of run_hover_crossdb_uses_guard.ps1 (1.49 cross-DB hover): with two index DBs (A: shared + aside, B: shared + bside) the
/// CLI hover (--db A --db B), the LSP textDocument/hover and the LSP draglint/hoverBundle model facts name the use that lives only in B
/// (GoB) beside the primary store's GoA; with --db A alone GoB never appears (positive control P1).</summary>
/// <remarks>One test per Check line of the runner (12). Every engine call is spawned; both DBs and the lsp stdin are scratch files of
/// a TC4Fx folder (the lsp session is the scripted stdin-from-file shape of DLT.T4f.Common TT4fRpc.Script). Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_crossdb_uses_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2HoverCrossdbUsesGuardTest = class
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
    procedure T1HoverCrossdbUsesGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  PROV = '''
    unit uProv;

    interface

    type
      TProvider = class
      private
        FValue: Integer;
        function GetValue: Integer;
      public
        procedure Work;
        property Value: Integer read GetValue write FValue;
      end;

    implementation

    function TProvider.GetValue: Integer;
    begin
      Result:= FValue;
    end;

    procedure TProvider.Work;
    begin
    end;

    end.
    ''';
  CONS_A = '''
    unit uConsA;

    interface

    uses uProv;

    type
      TConsA = class
      public
        function GoA(const P: TProvider): Integer;
      end;

    implementation

    function TConsA.GoA(const P: TProvider): Integer;
    begin
      P.Work;
      Result:= P.Value;
    end;

    end.
    ''';
  CONS_B = '''
    unit uConsB;

    interface

    uses uProv;

    type
      TConsB = class
      public
        procedure GoB(const P: TProvider);
      end;

    implementation

    procedure TConsB.GoB(const P: TProvider);
    begin
      if P.Value > 0 then P.Work;
      P.Value:= 7;
    end;

    end.
    ''';
  MANIFEST = '''
    {
      "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },
      "indexes": {
        "outDir": "out",
        "sections": [
          { "name": "SecA", "db": "a.sqlite", "include": ["shared", "aside"] },
          { "name": "SecB", "db": "b.sqlite", "include": ["shared", "bside"] }
        ]
      }
    }
    ''';
  ID_HOVER = 2;
  ID_BUNDLE = 3;
  ID_SHUTDOWN = 9;
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';

function Hover(pFx: TC4Fx; const pQName, pFmt: string; const pDbs: array of string): string;
begin
  var A: TArray<string>:= ['hover', '--qname', pQName, '--format', pFmt];
  for var D: string in pDbs do
    A:= A + ['--db', TT4fDb.Guard(D)];
  Result:= TS2.Txt(pFx, A).Replace(#13#10, #10);
end;

/// <summary>The scripted session of the runner's Session(): initialize, hover and hoverBundle at the `Value` property, shutdown id 9.</summary>
function Session(pFx: TC4Fx; const pDbs: array of string; const pUri: string; pLine, pCol: Integer): TT4fRpcResult;
begin
  var Pos: string:= TT4fRpc.PosParams(pUri, pLine, pCol);
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(ID_HOVER, 'textDocument/hover', Pos)) + TT4fRpc.Frame(TT4fRpc.Msg(ID_BUNDLE, 'draglint/hoverBundle', Pos)) +
    TT4fRpc.Frame(TT4fRpc.Msg(ID_SHUTDOWN, 'shutdown', '{}'));
  var A: TArray<string>:= ['lsp'];
  for var D: string in pDbs do
    A:= A + ['--db', TT4fDb.Guard(D)];
  Result:= TT4fRpc.Script(TS2.Exe, A, Stdin, pFx.Work, True);
end;

function HoverMd(pRes: TT4fRpcResult): string;
begin
  Result:= '';
  var V: TJSONValue:= pRes.ResultOf(ID_HOVER);
  if V is TJSONObject then
    Result:= TJSONObject(V).GetValue<string>('contents.value', '');
end;

function BundleFacts(pRes: TT4fRpcResult): string;
begin
  Result:= '';
  var V: TJSONValue:= pRes.ResultOf(ID_BUNDLE);
  if V is TJSONObject then
  begin
    var Facts: TJSONValue:= TJSONObject(V).FindValue('model.facts');
    if Facts is TJSONArray then
      for var F: TJSONValue in TJSONArray(Facts) do
        Result:= Result + (if Result = '' then '' else ' | ') + F.Value;
  end;
end;

procedure TDLT4fs2HoverCrossdbUsesGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2xdb');
  try
    Fx.Put('shared\uProv.pas', PROV);
    Fx.Put('aside\uConsA.pas', CONS_A);
    Fx.Put('bside\uConsB.pas', CONS_B);
    Fx.Put('manifest.drag-lint.json', MANIFEST);
    for var Sec: string in ['SecA', 'SecB'] do
      TS2.Go(Fx, ['index', '--all', '--config', Fx.P('manifest.drag-lint.json'), '--only', Sec, '--jobs', '1']);
    var DbA: string:= Fx.P('out\a.sqlite');
    var DbB: string:= Fx.P('out\b.sqlite');
    FRec.Add('fixture: both DBs indexed', FileExists(DbA) and FileExists(DbB));
    // ---- CLI
    var MdAB: string:= Hover(Fx, 'uProv.TProvider.Value', 'md', [DbA, DbB]);
    var U: string:= TS2.Lines(MdAB, 'Used in:');
    FRec.Add('H1 CLI hover Value (A,B): Used in: names GoA', TS2.Rx(U, 'GoA'), U);
    FRec.Add('H1 CLI hover Value (A,B): Used in: names GoB (the B-only use)', TS2.Rx(U, 'GoB'), U);
    var MdA: string:= Hover(Fx, 'uProv.TProvider.Value', 'md', [DbA]);
    FRec.Add('P1 CLI hover Value (A only): GoA, never GoB', TS2.Rx(TS2.Lines(MdA, 'Used in:'), 'GoA') and not TS2.Rx(MdA, 'GoB'),
      TS2.Lines(MdA, 'Used in:'));
    var WAB: string:= Hover(Fx, 'uProv.TProvider.GetValue', 'md', [DbA, DbB]);
    FRec.Add('H2 CLI hover GetValue (A,B): Used in (via property Value): names GoB', TS2.Rx(TS2.Lines(WAB, 'Used in \(via property'), 'GoB'),
      TS2.Lines(WAB, 'Used in \(via property'));
    var WA: string:= Hover(Fx, 'uProv.TProvider.GetValue', 'md', [DbA]);
    FRec.Add('P1 CLI hover GetValue (A only): GoA, never GoB', TS2.Rx(TS2.Lines(WA, 'Used in \(via property'), 'GoA') and not TS2.Rx(WA, 'GoB'),
      TS2.Lines(WA, 'Used in \(via property'));
    var JAB: string:= Hover(Fx, 'uProv.TProvider.Value', 'json', [DbA, DbB]);
    FRec.Add('H3 CLI hover --format json (A,B): facts name GoB', TS2.Rx(JAB, 'GoB'), 'len=' + IntToStr(JAB.Length));
    // ---- LSP
    var Src: TArray<string>:= Fx.Text('shared\uProv.pas').Replace(#13#10, #10).Split([#10]);
    var Ln: Integer:= -1;
    for var I: Integer:= 0 to High(Src) do
      if TS2.Rx(Src[I], '^\s*property Value:') then
      begin
        Ln:= I;
        Break;
      end;
    var Col: Integer:= Src[Ln].IndexOf('Value') + 1;
    var Uri: string:= 'file:///' + Fx.P('shared\uProv.pas').Replace('\', '/');
    var AB: TT4fRpcResult:= Session(Fx, [DbA, DbB], Uri, Ln, Col);
    try
      var Hm: string:= HoverMd(AB);
      FRec.Add('L1 LSP hover Value (A,B): names GoA', TS2.Rx(Hm, 'GoA'), TS2.Lines(Hm, 'Used in:'));
      FRec.Add('L1 LSP hover Value (A,B): names GoB', TS2.Rx(Hm, 'GoB'), TS2.Lines(Hm, 'Used in:'));
      var Bf: string:= BundleFacts(AB);
      FRec.Add('L2 LSP hoverBundle facts (A,B): name GoB', TS2.Rx(Bf, 'GoB'), Bf);
    finally
      AB.Free;
    end;
    var OA: TT4fRpcResult:= Session(Fx, [DbA], Uri, Ln, Col);
    try
      var HmA: string:= HoverMd(OA);
      var BfA: string:= BundleFacts(OA);
      FRec.Add('P1 LSP (A only): hover names GoA, never GoB', TS2.Rx(HmA, 'GoA') and not TS2.Rx(HmA, 'GoB'), TS2.Lines(HmA, 'Used in:'));
      FRec.Add('P1 LSP (A only): hoverBundle never names GoB', not TS2.Rx(BfA, 'GoB'), BfA);
    finally
      OA.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2HoverCrossdbUsesGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2HoverCrossdbUsesGuardTest.T1HoverCrossdbUsesGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1HoverCrossdbUsesGuardCheck', [
    'fixture: both DBs indexed', 'H1 CLI hover Value (A,B): Used in: names GoA', 'H1 CLI hover Value (A,B): Used in: names GoB (the B-only use)',
    'P1 CLI hover Value (A only): GoA, never GoB', 'H2 CLI hover GetValue (A,B): Used in (via property Value): names GoB',
    'P1 CLI hover GetValue (A only): GoA, never GoB', 'H3 CLI hover --format json (A,B): facts name GoB',
    'L1 LSP hover Value (A,B): names GoA', 'L1 LSP hover Value (A,B): names GoB', 'L2 LSP hoverBundle facts (A,B): name GoB',
    'P1 LSP (A only): hover names GoA, never GoB', 'P1 LSP (A only): hoverBundle never names GoB']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2HoverCrossdbUsesGuardTest);

end.
