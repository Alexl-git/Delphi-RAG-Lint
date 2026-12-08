unit DLT.T4fs5.NoDefaultDb;

/// <summary>Twin of run_no_default_db.ps1: a verb with no resolvable database must FAIL LOUDLY, never silently adopt (or create) one in the current directory -- a planted stray drag-lint.sqlite is not adopted, not listed by resolve-dbs and not even opened; `index &lt;folder&gt;` with no --db writes to the folder's own _D-RAG and not into the cwd; an explicit --db still answers; purge-locals without --db refuses.</summary>
/// <remarks>Same 9 checks as the runner (1:1). Spawned CLI calls with the cwd set to a scratch folder; the private engine has no drag-lint.json, so "no resolvable database" is hermetic. The runner's -RealDb parameter is only an existence gate (the self-index is never opened): the twin needs no real DB at all. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_no_default_db.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5NoDefaultDbTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1NoDefaultDbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  DecoySrc = 'unit uDecoy;'#10'interface'#10'type'#10'  TDecoy = class'#10'    procedure DecoyMethod;'#10'  end;'#10'implementation'#10'procedure TDecoy.DecoyMethod;'#10'begin'#10'end;'#10'end.'#10;

procedure TDLT4fs5NoDefaultDbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-nodefdb');
  try
    Fx.Put('src\uDecoy.pas', DecoySrc);
    var Stray: string:= Fx.P('drag-lint.sqlite');
    var Plant: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', TT4fDb.Guard(Stray)]);
    FRec.Add('a stray database could be planted (explicit --db still works)', TFile.Exists(Stray), 'exit=' + IntToStr(Plant.ExitCode));
    Assert.IsTrue(TFile.Exists(Stray), 'FATAL: could not plant a stray');
    var LenBefore: Int64:= TFile.GetSize(Stray);
    var TimeBefore: TDateTime:= TFile.GetLastWriteTimeUtc(Stray);
    // 1. the stray must NOT be adopted
    var Q: TDLProcResult:= TT3.Go(Fx, ['query', '--name', 'DecoyMethod', '--exact']);
    FRec.Add('a verb with no resolvable --db exits non-zero', Q.ExitCode <> 0, 'exit=' + IntToStr(Q.ExitCode));
    var Rd: TDLProcResult:= TT3.Go(Fx, ['resolve-dbs', '--platform', 'win64']);
    FRec.Add('the stray is NOT among the databases a consumer would open', not TRegEx.IsMatch(Rd.Both, TRegEx.Escape(Stray), [roIgnoreCase]), 'resolve-dbs listed it');
    FRec.Add('it does NOT answer from the stray', not TRegEx.IsMatch(Q.Both, 'DecoyMethod\s'), 'output: ' + Q.Both.Trim);
    FRec.Add('the stray was not even OPENED (length and mtime unchanged)', (LenBefore = TFile.GetSize(Stray)) and (CompareDateTime(TimeBefore, TFile.GetLastWriteTimeUtc(Stray)) = 0),
      'len ' + IntToStr(LenBefore) + '->' + IntToStr(TFile.GetSize(Stray)));
    // 2. index with no --db goes to the target's own _D-RAG
    Fx.Put('scanme\uDecoy.pas', DecoySrc);
    TDirectory.CreateDirectory(Fx.P('elsewhere'));
    Fx.Cwd:= Fx.P('elsewhere');
    TT3.Go(Fx, ['index', Fx.P('scanme')]);
    FRec.Add('index with no --db wrote into the target folder _D-RAG', TDirectory.Exists(Fx.P('scanme\_D-RAG')), 'expected ' + Fx.P('scanme\_D-RAG'));
    FRec.Add('index with no --db did NOT create a database in the cwd', not TFile.Exists(Fx.P('elsewhere\drag-lint.sqlite')), 'cwd was ' + Fx.P('elsewhere'));
    Fx.Cwd:= '';
    // 3. CONTROL: an explicit --db still answers
    var Ok: TDLProcResult:= TT3.Go(Fx, ['query', '--name', 'DecoyMethod', '--db', TT4fDb.Guard(Stray)]);
    FRec.Add('control: an explicit --db still answers', (Ok.ExitCode = 0) and Ok.Both.Contains('DecoyMethod'), 'exit=' + IntToStr(Ok.ExitCode) + ' output: ' + Ok.Both.Trim);
    // 4. CONTROL: a dead guard on a DESTRUCTIVE verb now fires
    var Pl: TDLProcResult:= TT3.Go(Fx, ['purge-locals']);
    FRec.Add('control: purge-locals with no --db refuses (its guard was dead code)', Pl.ExitCode <> 0, 'exit=' + IntToStr(Pl.ExitCode) + ' output: ' + Pl.Both.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5NoDefaultDbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5NoDefaultDbTest.T1NoDefaultDbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NoDefaultDbCheck', ['a stray database could be planted (explicit --db still works)', 'a verb with no resolvable --db exits non-zero',
    'the stray is NOT among the databases a consumer would open', 'it does NOT answer from the stray', 'the stray was not even OPENED (length and mtime unchanged)',
    'index with no --db wrote into the target folder _D-RAG', 'index with no --db did NOT create a database in the cwd', 'control: an explicit --db still answers',
    'control: purge-locals with no --db refuses (its guard was dead code)']);
  TDUnitX.RegisterTestFixture(TDLT4fs5NoDefaultDbTest);

end.
