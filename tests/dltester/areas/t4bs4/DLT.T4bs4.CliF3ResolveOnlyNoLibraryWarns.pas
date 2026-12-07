unit DLT.T4bs4.CliF3ResolveOnlyNoLibraryWarns;

/// <summary>Twin of run_v1511_CLI_f3_resolve_only_no_library_warns.ps1: index --resolve-only without --library-db keeps the stored external targets and announces on stderr that no library store is attached; with --library-db it stays silent.</summary>
/// <remarks>Same 5 checks as the runner (one test per Check line). A folder library (uLibA.LibAdd) and a program calling it are written in the scratch folder; external targets are counted through sql. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_CLI_f3_resolve_only_no_library_warns.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4CliF3ResolveOnlyNoLibraryWarnsTest = class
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
    procedure T1CliF3ResolveOnlyNoLibraryWarnsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4CliF3ResolveOnlyNoLibraryWarnsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4f3');
  try
    Fx.Put('lib\uLibA.pas', 'unit uLibA;'#10#10'interface'#10#10'function LibAdd(A, B: Integer): Integer;'#10#10'implementation'#10#10'function LibAdd(A, B: Integer): Integer;'#10'begin'#10'  Result := A + B;'#10'end;'#10#10'end.'#10);
    Fx.Put('p\P.dpr', 'program P;'#10#10'uses'#10'  uLibA;'#10#10'var'#10'  N: Integer;'#10#10'begin'#10'  N := LibAdd(1, 2);'#10'  N := LibAdd(N, 3);'#10'end.'#10);
    var Lib: string:= Fx.P('lib.sqlite');
    var Db: string:= Fx.P('p.sqlite');
    var Dpr: string:= Fx.P('p\P.dpr');
    var ExtCount: TFunc<string, Integer>:=
      function(pDb: string): Integer
      begin
        var Q: TTwinRows:= TT3.Sql(Fx, pDb, 'SELECT COUNT(*) AS n FROM refs WHERE external_target IS NOT NULL');
        Result:= (if Q.Count = 1 then StrToIntDef(Q.Cell(0, 'n'), -1) else -1);
      end;
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib]);
    TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--library-db', Lib]);
    var N0: Integer:= ExtCount(Db);
    FRec.Add('sanity: the project DB has external targets after a run with --library-db', N0 > 0, 'n=' + IntToStr(N0));
    var C1: string:= Fx.P('c1.sqlite');
    TFile.Copy(Db, C1, True);
    var E1: string:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', C1, '--resolve-only', '--library-db', Lib]).StdErr;
    FRec.Add('control: --resolve-only WITH --library-db keeps the external targets', ExtCount(C1) = N0, 'n=' + IntToStr(ExtCount(C1)));
    FRec.Add('control: --resolve-only WITH --library-db prints no warning', not TT4s.Rx(E1, 'no library store attached'));
    var C2: string:= Fx.P('c2.sqlite');
    TFile.Copy(Db, C2, True);
    var E2: string:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', C2, '--resolve-only']).StdErr;
    FRec.Add('case: the run without a library KEEPS the stored targets (1.52 EXTR; 1.51.1 cleared them)', ExtCount(C2) = N0, 'n=' + IntToStr(ExtCount(C2)) + ' want ' + IntToStr(N0));
    FRec.Add('case: stderr warns "no library store attached ... pass --library-db"', TT4s.Rx(E2, 'no library store attached: library bindings are kept from the last library run, not refreshed; pass --library-db'), E2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4CliF3ResolveOnlyNoLibraryWarnsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4CliF3ResolveOnlyNoLibraryWarnsTest.T1CliF3ResolveOnlyNoLibraryWarnsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CliF3ResolveOnlyNoLibraryWarnsCheck', ['sanity: the project DB has external targets after a run with --library-db',
    'control: --resolve-only WITH --library-db keeps the external targets',
    'control: --resolve-only WITH --library-db prints no warning',
    'case: the run without a library KEEPS the stored targets (1.52 EXTR; 1.51.1 cleared them)',
    'case: stderr warns "no library store attached ... pass --library-db"']);
  TDUnitX.RegisterTestFixture(TDLT4bs4CliF3ResolveOnlyNoLibraryWarnsTest);

end.