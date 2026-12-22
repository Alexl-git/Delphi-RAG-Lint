unit DLT.V230g1lspsrc23.LspUnitSource;

/// <summary>2.3 G1LSPSRC23: one LSP session over two project DBs lints each file with the used-unit source
/// of the DB that OWNS it. Project A declares `Ver = 1`, project B `Ver = 3`, both in a unit uConsts; each
/// uIfc.pas puts garbage in the branch its own Ver makes inactive. On base the server's one process-wide
/// source (the startup --db list, A first) answered B's `{$IF Ver &gt;= 2}` from A's uConsts, so B published
/// a parser-error that `lint --db B` does not.</summary>
/// <remarks>Checks: B clean in `lint --json` (baseline), B clean in the two-DB session (the RED), parity of
/// the two, A clean in the same session (control: the first project is unchanged), B clean in a one-DB
/// session (control: single-project LSP unchanged). Category v230g1lspsrc23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Per-file used-unit source in a long-lived LSP.</summary>
  [TestFixture]
  [Category('v230g1lspsrc23')]
  TDLV230g1lspsrc23LspUnitSourceTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds both projects and runs the sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspUnitSourceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Good = '  Result := 1;';
  Garbage = '  Result := := ) ;';
  NoPublish = 'NO-PUBLISH';
  ShutdownId = 99; { the LSP shutdown request id, as in the t4fs3 guard }

/// <summary>uConsts declaring Ver = pVer.</summary>
function ConstsSrc(const pVer: string): string;
begin
  Result:= 'unit uConsts;'#10'interface'#10'const'#10'  Ver = ' + pVer + ';'#10'implementation'#10'end.'#10;
end;

/// <summary>The uIfc unit: {$IF Ver >= 2} pIf {$ELSE} pElse {$ENDIF}.</summary>
function IfcSrc(const pIf, pElse: string): string;
begin
  Result:= 'unit uIfc;'#10#10'interface'#10#10'function Pick: Integer;'#10#10'implementation'#10#10'uses uConsts;'#10#10 +
    'function Pick: Integer;'#10'begin'#10'{$IF Ver >= 2}'#10 + pIf + #10'{$ELSE}'#10 + pElse + #10'{$ENDIF}'#10'end;'#10#10'end.'#10;
end;

/// <summary>Writes one project folder and indexes it into fx.sqlite there.</summary>
procedure NewProject(pFx: TC4Fx; const pName, pVer, pIf, pElse: string);
begin
  pFx.Put(pName + '\uIfc.pas', IfcSrc(pIf, pElse));
  pFx.Put(pName + '\uConsts.pas', ConstsSrc(pVer));
  TT4s1.Idx(pFx, pFx.P(pName), pFx.P(pName + '\fx.sqlite'));
end;

/// <summary>didOpen frame of one file.</summary>
function OpenFrame(const pPas: string): string;
begin
  Result:= TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(pPas)) +
    ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(TFile.ReadAllText(pPas, TEncoding.ASCII)) + '}}'));
end;

/// <summary>Runs one LSP session over pDbs that opens pOpen in order; returns, per file of pOpen, the
/// parser-error lines (1-based, ',') of its LAST publish, or NO-PUBLISH.</summary>
function LspLines(pFx: TC4Fx; const pDbs, pOpen: TArray<string>): TArray<string>;
begin
  var Frames: TArray<string>:= [TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')),
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}'))];
  for var F: string in pOpen do
    Frames:= Frames + [OpenFrame(F)];
  Frames:= Frames + [TT4fRpc.Frame(TT4fRpc.Msg(ShutdownId, 'shutdown', '{}')), TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'))];
  var Stdin: string:= string.Join('', Frames);
  var Args: TArray<string>:= ['lsp'];
  for var D: string in pDbs do
    Args:= Args + ['--db', TT4fDb.Guard(D)];
  var R: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, Args, Stdin, pFx.P(''), True);
  try
    var Pubs: TArray<TJSONObject>:= R.Notifications('textDocument/publishDiagnostics');
    SetLength(Result, Length(pOpen));
    for var I:= 0 to High(pOpen) do
    begin
      Result[I]:= NoPublish;
      var Uri: string:= TT4fRpc.FileUri(pOpen[I]);
      for var P: TJSONObject in Pubs do
      begin
        if not SameText(TT4s1.Str(P, 'params.uri'), Uri) then Continue;
        var Lines: TArray<string>:= nil;
        for var D: TJSONValue in TT4s1.Arr(P, 'params.diagnostics') do
          if TT4s1.Str(D, 'code') = 'parser-error' then
            Lines:= Lines + [IntToStr(StrToIntDef(TT4s1.Str(D, 'range.start.line'), 0) + 1)];
        Result[I]:= string.Join(',', Lines);
      end;
    end;
  finally
    R.Free;
  end;
end;

/// <summary>`lint --json` start_line values of parser-error for one file against one DB, joined by ','.</summary>
function CliLines(pFx: TC4Fx; const pPas, pDb: string): string;
begin
  var Keep: TJSONValue;
  var Lines: TArray<string>:= nil;
  var Rows: TArray<TJSONValue>:= TT4s1.Rows(TT3.Go(pFx, ['lint', pPas, '--json', '--db', TT4fDb.Guard(pDb)]).StdOut, Keep);
  try
    for var V: TJSONValue in Rows do
      if TT4s1.Str(V, 'rule') = 'parser-error' then
        Lines:= Lines + [TT4s1.Str(V, 'start_line')];
  finally
    Keep.Free;
  end;
  Result:= string.Join(',', Lines);
end;

procedure TDLV230g1lspsrc23LspUnitSourceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230g1lspsrc23');
  try
    NewProject(Fx, 'a', '1', Garbage, Good);
    NewProject(Fx, 'b', '3', Good, Garbage);
    var PasA: string:= Fx.P('a\uIfc.pas');
    var PasB: string:= Fx.P('b\uIfc.pas');
    var DbA: string:= Fx.P('a\fx.sqlite');
    var DbB: string:= Fx.P('b\fx.sqlite');
    var CliB: string:= CliLines(Fx, PasB, DbB);
    FRec.Add('lint --db B reports no parser-error on B', CliB = '', 'cli=[' + CliB + ']');
    var Two: TArray<string>:= LspLines(Fx, [DbA, DbB], [PasA, PasB]);
    var Det: string:= 'lspA=[' + Two[0] + '] lspB=[' + Two[1] + '] cli=[' + CliB + ']';
    FRec.Add('two-DB session: B linted with B''s unit source (no parser-error)', Two[1] = '', Det);
    FRec.Add('two-DB session: B parity with lint --json', Two[1] = CliB, Det);
    FRec.Add('two-DB session: A linted with A''s unit source (CONTROL)', Two[0] = '', Det);
    var One: TArray<string>:= LspLines(Fx, [DbB], [PasB]);
    FRec.Add('one-DB session: B unchanged (CONTROL)', One[0] = '', 'lspB=[' + One[0] + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLV230g1lspsrc23LspUnitSourceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV230g1lspsrc23LspUnitSourceTest.T1LspUnitSourceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspUnitSourceCheck', ['lint --db B reports no parser-error on B',
    'two-DB session: B linted with B''s unit source (no parser-error)', 'two-DB session: B parity with lint --json',
    'two-DB session: A linted with A''s unit source (CONTROL)', 'one-DB session: B unchanged (CONTROL)']);
  TDUnitX.RegisterTestFixture(TDLV230g1lspsrc23LspUnitSourceTest);

end.
