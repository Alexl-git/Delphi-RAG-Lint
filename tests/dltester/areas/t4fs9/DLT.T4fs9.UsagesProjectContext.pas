unit DLT.T4fs9.UsagesProjectContext;

/// <summary>Twin of run_usages_project_context.ps1 (owner Q2, 2026-11-04, USAGES-PROJECT-CONTEXT): `usages --name X --in &lt;file&gt;` with no --db finds the unit's context: A / B the project beside or above the unit (DB exists: answers from it, stderr names project and DB), C project without a DB (exit 2, the exact index command, empty stdout), D two projects list the unit (exit 2, both named), E / F library units with no project (library DB answers and says the platform is assumed / a non-library used unit is named and the project asked for), G / H / I positive controls (no --in, explicit --db beats it all, a missing file), J / K library sources.</summary>
/// <remarks>Twin of run_usages_project_context.ps1. 21 checks, 1:1 with the runner (A1-A3, B, C1-C3, D1-D2, E1-E3, F1-F3, J, K, G, H1-H2, I). The fixture projects and the library holder are written and indexed into a scratch folder (spawned engine, plain exe as the runner), every `usages` call is a spawn with the scratch folder as working directory; stdout and stderr are kept apart as the runner's out / err. No real database. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_usages_project_context.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9UsagesProjectContextTest = class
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
    procedure T1UsagesProjectContextCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

/// <summary>The runner's UnitText.</summary>
function UnitText(const pName: string; const pUses: string = ''): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10 + (if pUses <> '' then 'uses ' + pUses + ';'#10 else '') + 'type'#10'  T' + pName + ' = class end;'#10'implementation'#10'end.'#10;
end;

/// <summary>The runner's DprText.</summary>
function DprText(const pName, pUnits: string): string;
begin
  Result:= 'program ' + pName + ';'#10'uses ' + pUnits + ';'#10'begin'#10'end.'#10;
end;

procedure TDLT4fs9UsagesProjectContextTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-usagesctx');
  try
    var Put: TFunc<string, string, string>:= function(pRel, pText: string): string
      begin
        Fx.Put(pRel, pText);
        Result:= Fx.P(pRel);
      end;
    var IndexProj: TProc<string, string>:= procedure(pProj, pDb: string)
      begin
        TDirectory.CreateDirectory(TPath.GetDirectoryName(pDb));
        var R: TDLProcResult:= TT3.Go(Fx, ['index', '--project', pProj, '--db', pDb]);
        Assert.IsTrue((R.ExitCode = 0) and TFile.Exists(pDb), 'FATAL: fixture ' + pProj + ' did not index: ' + R.Both);
      end;
    var Code: Integer:= 0;
    var Out, Err: string;
    var Ask: TProc<TArray<string>>:= procedure(pArgs: TArray<string>)
      begin
        var A: TArray<string>:= ['usages'];
        A:= A + pArgs;
        var R: TDLProcResult:= TT3.Go(Fx, A);
        Code:= R.ExitCode;
        Out:= R.StdOut.Replace(#13#10, #10).TrimRight([#10]);
        Err:= R.StdErr;
      end;

    // A: project beside the unit, indexed
    var UA: string:= Put('a\uA.pas', UnitText('uA'));
    var PA: string:= Put('a\AppA.dpr', DprText('AppA', 'uA in ''uA.pas'''));
    IndexProj(PA, Fx.P('a\_D-RAG\AppA.sqlite'));
    // B: project in an ancestor folder
    var UB: string:= Put('b\src\uB.pas', UnitText('uB'));
    var PB: string:= Put('b\AppB.dpr', DprText('AppB', 'uB in ''src\uB.pas'''));
    IndexProj(PB, Fx.P('b\_D-RAG\AppB.sqlite'));
    // C: project with no index
    var UC: string:= Put('c\uC.pas', UnitText('uC'));
    Put('c\AppC.dpr', DprText('AppC', 'uC in ''uC.pas'''));
    // D: a unit two projects list
    var UD: string:= Put('d\uD.pas', UnitText('uD'));
    var PD1: string:= Put('d\AppD1.dpr', DprText('AppD1', 'uD in ''uD.pas'''));
    var PD2: string:= Put('d\AppD2.dpr', DprText('AppD2', 'uD in ''uD.pas'''));
    IndexProj(PD1, Fx.P('d\_D-RAG\AppD1.sqlite'));
    IndexProj(PD2, Fx.P('d\_D-RAG\AppD2.sqlite'));
    // E / F: no project; a library index holding LibBase
    var ULibBase: string:= Put('lib\LibBase.pas', UnitText('LibBase'));
    var ULibIf: string:= Put('lib\LibIf.pas', UnitText('LibIf', 'uOtherPlatformOnly'));
    var PL: string:= Put('lib\LibHolder.dpr', DprText('LibHolder', 'LibBase in ''LibBase.pas'', LibIf in ''LibIf.pas'''));
    var LibDb: string:= Fx.P('libindex\lib.sqlite');
    IndexProj(PL, LibDb);
    var UE: string:= Put('lone\uLone.pas', UnitText('uLone', 'LibBase'));
    var UF: string:= Put('lone2\uOrphan.pas', UnitText('uOrphan', 'LibBase, uMissing'));

    Ask(['--name', 'TuA', '--in', UA]);
    FRec.Add('A1 exit 0', Code = 0, 'exit=' + IntToStr(Code) + ' err=' + Err);
    FRec.Add('A2 answers from the project DB', Rx(Out, 'declarations: 1'), 'out=' + Out);
    FRec.Add('A3 stderr names the project and DB', Rx(Err, 'AppA\.dpr') and Rx(Err, 'AppA\.sqlite'), 'err=' + Err);

    Ask(['--name', 'TuB', '--in', UB]);
    FRec.Add('B project in an ancestor folder', (Code = 0) and Rx(Out, 'declarations: 1') and Rx(Err, 'AppB\.dpr'), 'exit=' + IntToStr(Code) + ' out=' + Out + ' err=' + Err);

    // --no-create: without it a deployed engine now builds the index (1.44 C8, run_autocreate_project_db arm H).
    Ask(['--name', 'TuC', '--in', UC, '--json', '--no-create']);
    FRec.Add('C1 no DB: exit 2', Code = 2, 'exit=' + IntToStr(Code) + ' err=' + Err);
    FRec.Add('C2 prints the create command', Rx(Err, 'index --project') and Rx(Err, 'AppC\.dpr') and Rx(Err, '_D-RAG.AppC\.sqlite'), 'err=' + Err);
    FRec.Add('C3 stdout holds the error document only', Out.StartsWith('{"schema":"drag-lint/cli-error/1"'), 'out=' + Out);

    Ask(['--name', 'TuD', '--in', UD]);
    FRec.Add('D1 two projects: exit 2', Code = 2, 'exit=' + IntToStr(Code));
    FRec.Add('D2 both named', Rx(Err, 'AppD1') and Rx(Err, 'AppD2'), 'err=' + Err);

    Ask(['--name', 'TLibBase', '--in', UE, '--library-db', LibDb]);
    FRec.Add('E1 library unit: exit 0', Code = 0, 'exit=' + IntToStr(Code) + ' err=' + Err);
    FRec.Add('E2 library DB answers', Rx(Out, 'declarations: 1'), 'out=' + Out);
    FRec.Add('E3 stderr says library + assumed platform', Rx(Err, 'library unit') and Rx(Err, 'assumed platform'), 'err=' + Err);

    Ask(['--name', 'TLibBase', '--in', UF, '--library-db', LibDb]);
    FRec.Add('F1 non-library use: exit 2', Code = 2, 'exit=' + IntToStr(Code));
    FRec.Add('F2 names the unit, not the library one', Rx(Err, 'uMissing') and not Rx(Err, 'LibBase[,:]'), 'err=' + Err);
    FRec.Add('F3 asks for the project', Rx(Err, 'project'), 'err=' + Err);

    // The holder project plays the vendor's build project: it lists the unit, nobody indexed it.
    Ask(['--name', 'TLibBase', '--in', ULibBase, '--library-db', LibDb]);
    FRec.Add('J library source under an unindexed project: library answers', (Code = 0) and Rx(Out, 'declarations: 1') and Rx(Err, 'library unit'),
      'exit=' + IntToStr(Code) + ' out=' + Out + ' err=' + Err);
    Ask(['--name', 'TLibIf', '--in', ULibIf, '--library-db', LibDb]);
    FRec.Add('K a unit the library holds is not asked about what it uses', (Code = 0) and not Rx(Err, 'uOtherPlatformOnly'), 'exit=' + IntToStr(Code) + ' err=' + Err);

    Ask(['--name', 'TuA']);
    FRec.Add('G no --in, no --db: exit 2', Code = 2, 'exit=' + IntToStr(Code));

    Ask(['--name', 'TuA', '--db', Fx.P('a\_D-RAG\AppA.sqlite'), '--in', UD]);
    FRec.Add('H1 explicit --db wins', (Code = 0) and Rx(Out, 'declarations: 1'), 'exit=' + IntToStr(Code) + ' out=' + Out);
    FRec.Add('H2 no context note', not Rx(Err, 'AppD'), 'err=' + Err);

    Ask(['--name', 'TuA', '--in', Fx.P('nope\uNope.pas')]);
    FRec.Add('I missing file: exit 2', (Code = 2) and Rx(Err, 'not found'), 'exit=' + IntToStr(Code) + ' err=' + Err);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9UsagesProjectContextTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9UsagesProjectContextTest.T1UsagesProjectContextCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsagesProjectContextCheck', ['A1 exit 0', 'A2 answers from the project DB', 'A3 stderr names the project and DB', 'B project in an ancestor folder',
    'C1 no DB: exit 2', 'C2 prints the create command', 'C3 stdout holds the error document only', 'D1 two projects: exit 2', 'D2 both named',
    'E1 library unit: exit 0', 'E2 library DB answers', 'E3 stderr says library + assumed platform', 'F1 non-library use: exit 2', 'F2 names the unit, not the library one',
    'F3 asks for the project', 'J library source under an unindexed project: library answers', 'K a unit the library holds is not asked about what it uses',
    'G no --in, no --db: exit 2', 'H1 explicit --db wins', 'H2 no context note', 'I missing file: exit 2']);
  TDUnitX.RegisterTestFixture(TDLT4fs9UsagesProjectContextTest);

end.
