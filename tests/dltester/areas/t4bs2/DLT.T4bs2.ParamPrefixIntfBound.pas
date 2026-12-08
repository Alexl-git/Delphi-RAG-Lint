unit DLT.T4bs2.ParamPrefixIntfBound;

/// <summary>Twin of run_param_prefix_intf_bound.ps1 (DTEST4B slice 2, 1.68): param-name-prefix stays silent on a parameter of a method bound to an interface (project and library-only interface), fires on the interface itself, on plain methods and on unbound parameters.</summary>
/// <remarks>Spawned engine; fixtures uIntf.pas / uImpl.pas of this area plus two tiny written units (library DB and project DB, both private to the scratch folder). Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_param_prefix_intf_bound.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2ParamPrefixIntfBoundTest = class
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
    procedure T1ParamPrefixIntfBoundCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs2.Common;

function CountAt(const pRows: TArray<TTwinFind>; const pFile: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var R: TTwinFind in pRows do
    if SameText(R.FileName, pFile + '.pas') and (R.Line = pLine) then
      Inc(Result);
end;

procedure TDLT4bs2ParamPrefixIntfBoundTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2ppib');
  try
    TT4.PutFix(Fx, 'uIntf.pas', 'src\uIntf.pas');
    TT4.PutFix(Fx, 'uImpl.pas', 'src\uImpl.pas');
    var Db: string:= Fx.P('p.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Rows: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', 'param-name-prefix', '--quiet']);
    FRec.Add('BOUND: TStoreImpl.Save Obj (uImpl.pas:11) silent', CountAt(Rows, 'uImpl', 11) = 0);
    FRec.Add('INTF: IStore.Save Obj (uIntf.pas:8) fires', CountAt(Rows, 'uIntf', 8) = 1);
    FRec.Add('CONTROL: TStoreImpl.Extra Count (uImpl.pas:13) fires', CountAt(Rows, 'uImpl', 13) = 1);
    FRec.Add('PLAIN: TPlain.Save Obj (uImpl.pas:18) fires', CountAt(Rows, 'uImpl', 18) = 1);  // dl:ok large-magic-number@5853 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('exactly three findings', Length(Rows) = 3, IntToStr(Length(Rows)));  // dl:ok magic-literal@300d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    Fx.Put('lib\uLibSvc.pas', 'unit uLibSvc;'#10#10'interface'#10#10'type'#10'  ILibSvc = interface'#10'    procedure Run(const Ctx: Integer);'#10'  end;'#10#10'implementation'#10#10'end.'#10);
    var LDb: string:= Fx.P('lib.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LDb]);
    Fx.Put('prj\uUseLib.pas', 'unit uUseLib;'#10#10'interface'#10#10'uses'#10'  uLibSvc;'#10#10'type'#10'  TRunner = class(TInterfacedObject, ILibSvc)'#10 +
      '  public'#10'    procedure Run(const Ctx: Integer);'#10'    procedure Other(Num: Integer);'#10'  end;'#10#10'implementation'#10#10 +
      'procedure TRunner.Run(const Ctx: Integer);'#10'begin'#10'end;'#10#10'procedure TRunner.Other(Num: Integer);'#10'begin'#10'end;'#10#10'end.'#10);
    var PDb: string:= Fx.P('prj.sqlite');
    TT3.Go(Fx, ['index', Fx.P('prj'), '--db', PDb]);
    var LRows: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fx.P('prj\uUseLib.pas'), '--db', PDb, '--library-db', LDb, '--rule', 'param-name-prefix', '--quiet']);
    var N11: Integer:= 0;
    var N12: Integer:= 0;
    for var R: TTwinFind in LRows do
    begin
      if R.Line = 11 then  // dl:ok magic-literal@a185 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
        Inc(N11);
      if R.Line = 12 then  // dl:ok magic-literal@3339 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
        Inc(N12);
    end;
    FRec.Add('LIBRARY: TRunner.Run Ctx (uUseLib.pas:11, ILibSvc in the library only) silent under lint --rule', N11 = 0);
    FRec.Add('LIBRARY control: TRunner.Other Num (uUseLib.pas:12) fires', N12 = 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2ParamPrefixIntfBoundTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2ParamPrefixIntfBoundTest.T1ParamPrefixIntfBoundCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ParamPrefixIntfBoundCheck', [
    'BOUND: TStoreImpl.Save Obj (uImpl.pas:11) silent', 'INTF: IStore.Save Obj (uIntf.pas:8) fires', 'CONTROL: TStoreImpl.Extra Count (uImpl.pas:13) fires',
    'PLAIN: TPlain.Save Obj (uImpl.pas:18) fires', 'exactly three findings',
    'LIBRARY: TRunner.Run Ctx (uUseLib.pas:11, ILibSvc in the library only) silent under lint --rule', 'LIBRARY control: TRunner.Other Num (uUseLib.pas:12) fires']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2ParamPrefixIntfBoundTest);

end.
