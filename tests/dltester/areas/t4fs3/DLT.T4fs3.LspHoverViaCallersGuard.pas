unit DLT.T4fs3.LspHoverViaCallersGuard;

/// <summary>Twin of run_lsp_hover_via_callers_guard.ps1: the LSP caller answers count the sites that reach a method ONLY through the interface it implements (RB-5): `find-callers --resolved` lists TWorker.DoWork via IWorker.DoWork (N rows), draglint/hoverBundle carries the same N resolved rows each with via IWorker.DoWork / via_kind interface, a directly called method keeps one row with NO via key, and draglint/callerCounts reports N on the method's line.</summary>
/// <remarks>Same 7 checks as the runner (1:1). One spawned CLI `query find-callers --resolved --json` and one scripted LSP session (ids 11 / 12 hoverBundle, 13 callerCounts) on a scratch fixture DB. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_hover_via_callers_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspHoverViaCallersGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the CLI call and the session once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspHoverViaCallersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs3.Common;

const
  WorkSrc =
    'unit uViaWork;'#10#10'interface'#10#10'type'#10'  IWorker = interface'#10'    [''{6B1E2C30-0000-4000-8000-00000000C001}'']'#10 +
    '    procedure DoWork(const A: Integer);'#10'  end;'#10#10'  TWorker = class(TInterfacedObject, IWorker)'#10'  public'#10'    procedure DoWork(const A: Integer);'#10 +
    '    procedure Direct;'#10'  end;'#10#10'implementation'#10#10'procedure TWorker.DoWork(const A: Integer);'#10'begin'#10'end;'#10#10'procedure TWorker.Direct;'#10'begin'#10'end;'#10#10'end.'#10;
  UseSrc =
    'unit uViaUse;'#10#10'interface'#10#10'uses uViaWork;'#10#10'procedure UseOne(const W: IWorker);'#10'procedure UseTwo;'#10'procedure UseClass(const C: TWorker);'#10#10 +
    'implementation'#10#10'procedure UseOne(const W: IWorker);'#10'begin'#10'  W.DoWork(1);'#10'end;'#10#10'procedure UseTwo;'#10'var'#10'  W: IWorker;'#10'begin'#10 +
    '  W:= TWorker.Create;'#10'  W.DoWork(2);'#10'end;'#10#10'procedure UseClass(const C: TWorker);'#10'begin'#10'  C.Direct;'#10'end;'#10#10'end.'#10;
  Impl = 'uViaWork.TWorker.DoWork';
  Iface = 'uViaWork.IWorker.DoWork';
  Direct = 'uViaWork.TWorker.Direct';
  IdImpl = 11;
  IdDirect = 12;
  IdCounts = 13;

/// <summary>The resolvedCallers rows of a hoverBundle answer whose target_qname is pTarget.</summary>
function RowsFor(pR: TT4fRpcResult; pId: Integer; const pTarget: string): TArray<TJSONValue>;
begin
  Result:= nil;
  for var V: TJSONValue in TT4s3.Elems(TT4s3.Path(pR.ResultOf(pId), 'resolvedCallers')) do
    if TT4s1.Str(V, 'target_qname') = pTarget then
      Result:= Result + [V];
end;

procedure TDLT4fs3LspHoverViaCallersGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-via');
  try
    Fx.Put('src\uViaWork.pas', WorkSrc);
    Fx.Put('src\uViaUse.pas', UseSrc);
    FRec.Add('fixture indexed', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    var Keep: TJSONValue;
    var All: TArray<TJSONValue>:= TT4s1.Rows(TT3.Go(Fx, ['query', 'find-callers', '--name', 'DoWork', '--resolved', '--json', '--db', TT4fDb.Guard(Fx.Db)]).StdOut, Keep);
    try
      var N: Integer:= 0;
      var NotVia: Integer:= 0;
      for var V: TJSONValue in All do
        if TT4s1.Str(V, 'target_qname') = Impl then
        begin
          Inc(N);
          if TT4s1.Str(V, 'via') <> Iface then
            Inc(NotVia);
        end;
      FRec.Add('FC find-callers --resolved: TWorker.DoWork has >= 1 caller, all via IWorker', (N >= 1) and (NotVia = 0), 'N=' + IntToStr(N));
      var ImplLine: Integer:= TT4s3.LineRx(WorkSrc, '^procedure TWorker\.DoWork\(const A: Integer\);$');
      var DirectLine: Integer:= TT4s3.LineRx(WorkSrc, '^procedure TWorker\.Direct;$');
      var ClassLine: Integer:= TT4s3.LineRx(WorkSrc, 'TWorker = class\(TInterfacedObject, IWorker\)');
      var DeclLine: Integer:= TT4s3.LineRx(WorkSrc, '^\s+procedure DoWork\(', ClassLine + 1);
      var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uViaWork.pas'));
      var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [
        TT4fLspReq.Req('draglint/hoverBundle', TT4fRpc.PosParams(Uri, ImplLine, TT4s1.LineAt(WorkSrc, ImplLine).IndexOf('DoWork') + 1)),
        TT4fLspReq.Req('draglint/hoverBundle', TT4fRpc.PosParams(Uri, DirectLine, TT4s1.LineAt(WorkSrc, DirectLine).IndexOf('Direct') + 1)),
        TT4fLspReq.Req('draglint/callerCounts', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')]);
      try
        FRec.Add('HB answered', R.ResultOf(IdImpl) <> nil);
        var Rows: TArray<TJSONValue>:= RowsFor(R, IdImpl, Impl);
        FRec.Add('HB1 hoverBundle: resolved rows for TWorker.DoWork = find-callers', (Length(Rows) >= 1) and (Length(Rows) = N), 'rows=' + IntToStr(Length(Rows)) + ' N=' + IntToStr(N));
        var BadVia: Integer:= 0;
        for var V: TJSONValue in Rows do
          if (TT4s1.Str(V, 'via') <> Iface) or (TT4s1.Str(V, 'via_kind') <> 'interface') then
            Inc(BadVia);
        FRec.Add('HB2 each row names via IWorker.DoWork, via_kind interface', (Length(Rows) >= 1) and (BadVia = 0));
        var DRows: TArray<TJSONValue>:= RowsFor(R, IdDirect, Direct);
        var HasVia: Integer:= 0;
        for var V: TJSONValue in DRows do
          if V.FindValue('via') <> nil then
            Inc(HasVia);
        FRec.Add('HB3 control: TWorker.Direct has its 1 direct row, no via key', (Length(DRows) = 1) and (HasVia = 0), 'rows=' + IntToStr(Length(DRows)));
        var Hit, WrongCount: Integer;
        Hit:= 0;
        WrongCount:= 0;
        var Got: string:= '';
        for var C: TJSONValue in TT4s3.Elems(TT4s3.Path(R.ResultOf(IdCounts), 'counts')) do
          if (TT4s1.Str(C, 'line') = IntToStr(DeclLine)) or (TT4s1.Str(C, 'line') = IntToStr(ImplLine)) then
          begin
            Inc(Hit);
            Got:= Got + (if Got = '' then '' else ',') + TT4s1.Str(C, 'count');
            if StrToIntDef(TT4s1.Str(C, 'count'), -1) <> N then
              Inc(WrongCount);
          end;
        FRec.Add('CC1 callerCounts on TWorker.DoWork = find-callers', (Hit >= 1) and (WrongCount = 0), 'got=' + Got + ' N=' + IntToStr(N));
      finally
        R.Free;
      end;
    finally
      Keep.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspHoverViaCallersGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspHoverViaCallersGuardTest.T1LspHoverViaCallersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspHoverViaCallersCheck', ['fixture indexed', 'FC find-callers --resolved: TWorker.DoWork has >= 1 caller, all via IWorker', 'HB answered',
    'HB1 hoverBundle: resolved rows for TWorker.DoWork = find-callers', 'HB2 each row names via IWorker.DoWork, via_kind interface',
    'HB3 control: TWorker.Direct has its 1 direct row, no via key', 'CC1 callerCounts on TWorker.DoWork = find-callers']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspHoverViaCallersGuardTest);

end.
