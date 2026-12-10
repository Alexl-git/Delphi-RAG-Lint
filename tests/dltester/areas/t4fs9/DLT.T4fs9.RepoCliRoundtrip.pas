unit DLT.T4fs9.RepoCliRoundtrip;

/// <summary>Twin of run_repo_cli_roundtrip.ps1: the `repo` verb family without Firebird (lane TTE, 1.52): restore / info / backup / init / gen-memtable / the path resolution of the field repository, on the byte-exact backups of tests\fixtures\fieldrepo (golden = 6/2/3/1 rows, bad_unknown_column_L28 = a defect on line 28).</summary>
/// <remarks>Twin of run_repo_cli_roundtrip.ps1. 22 checks, 1:1 with the runner (R1, R2, R2b, R3, R4, R4b, R5, R6, R6b, R7, R7b, R8, R8b, R8c, R9, R9b, R10, R10b, R10c and the three R11 loop passes). Every engine call is a process spawn of the hermetic engine copy (as the runner's Get-HermeticEngine); stdout and stderr are kept apart (the runner's Out and Err). No database, no real repository. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_repo_cli_roundtrip.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9RepoCliRoundtripTest = class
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
    procedure T1RepoCliRoundtripCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

type
  /// <summary>One engine call of the runner: exit code, stdout and stderr.</summary>
  TRtRun = record
    Code: Integer;
    Out: string;
    Err: string;
  end;

  TRtRunFn = reference to function(pArgs: TArray<string>): TRtRun;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

function Quote(const pText: string): string;
begin
  Result:= 'exit=' + pText;
end;

/// <summary>The runner's R8-R11: path resolution of --project / fieldRepository, usage errors, gen-memtable and the verbs that need --connection.</summary>
procedure PathsAndGen(pRec: TC4Rec; pFx: TC4Fx; const pRun: TRtRunFn; const pRepo: string);
begin
  var R: TRtRun;
  // R8
  var Proj: string:= pFx.P('X.dproj');
  pFx.Put('X.dproj', '<Project/>');
  R:= pRun(['repo', 'init', '--project', Proj]);
  pRec.Add('R8 --project resolves to _DL-REPO\X.dlrepo', (R.Code = 0) and TFile.Exists(pFx.P('_DL-REPO\X.dlrepo')), Quote(IntToStr(R.Code)));
  pFx.Put('_D-RAG\drag-lint-project.json', '{ "fieldRepository": "shared\\db.dlrepo" }');
  R:= pRun(['repo', 'init', '--project', Proj]);
  pRec.Add('R8b fieldRepository key wins, relative to the project folder', (R.Code = 0) and TFile.Exists(pFx.P('shared\db.dlrepo')), Quote(IntToStr(R.Code)) + ' err=' + R.Err.Trim);
  R:= pRun(['repo', 'init', '--project', Proj, '--repo', pFx.P('explicit.dlrepo')]);
  pRec.Add('R8c --repo beats the project key', (R.Code = 0) and TFile.Exists(pFx.P('explicit.dlrepo')), Quote(IntToStr(R.Code)));

  // R9
  R:= pRun(['repo', 'info']);
  pRec.Add('R9 no --repo/--project -> exit 1', R.Code = 1, Quote(IntToStr(R.Code)));
  R:= pRun(['repo', 'frobnicate', '--repo', pRepo]);
  pRec.Add('R9b unknown sub-verb -> exit 1 naming the verbs', (R.Code = 1) and Rx(R.Err, 'import-fb') and Rx(R.Err, 'restore'), Quote(IntToStr(R.Code)));

  // R10
  var Csv: string:= pFx.P('f.csv');
  pFx.Put('f.csv', 'FieldName,FieldType,Size,FieldKind'#13#10'ID,Integer,0,Data'#13#10'NAME,String,40,Data'#13#10);
  R:= pRun(['repo', 'gen-memtable', '--in', Csv, '--name', 'Foo']);
  pRec.Add('R10 gen-memtable -> exit 0, CreateFooFields on stdout', (R.Code = 0) and Rx(R.Out, 'CreateFooFields'), Quote(IntToStr(R.Code)) + ' err=' + R.Err.Trim);
  var OutInc: string:= pFx.P('foo.inc');
  R:= pRun(['repo', 'gen-memtable', '--in', Csv, '--output', OutInc]);
  pRec.Add('R10b gen-memtable --output writes the file (default name FDMemTable)', (R.Code = 0) and TFile.Exists(OutInc) and Rx(TFile.ReadAllText(OutInc), 'CreateFDMemTableFields'), Quote(IntToStr(R.Code)));
  pFx.Put('f.csv', 'FieldName,FieldType,Size,FieldKind'#13#10'ID,NoSuchType,0,Data'#13#10);
  R:= pRun(['repo', 'gen-memtable', '--in', Csv]);
  pRec.Add('R10c bad FieldType -> exit 2', (R.Code = 2) and not Rx(R.Err, 'unknown command') and Rx(R.Err, 'NoSuchType|FieldType'), Quote(IntToStr(R.Code)) + ' err=' + R.Err.Trim);

  // R11
  for var V: string in ['import-fb', 'seed-fb', 'refresh-schema'] do
  begin
    R:= pRun(['repo', V, '--repo', pRepo]);
    pRec.Add('R11 ' + V + ' without --connection -> exit 1', (R.Code = 1) and Rx(R.Err, '--connection'), Quote(IntToStr(R.Code)));
  end;

end;
procedure TDLT4fs9RepoCliRoundtripTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-rtrip');
  try
    var Fixt: string:= TDLPaths.Repo('tests\fixtures\fieldrepo');
    var Golden: string:= TPath.Combine(Fixt, 'golden.dlrepo.txt');
    var Bad: string:= TPath.Combine(Fixt, 'bad_unknown_column_L28.dlrepo.txt');
    var Run: TRtRunFn:= function(pArgs: TArray<string>): TRtRun
      begin
        var R: TDLProcResult:= TT3.Go(Fx, pArgs, True);
        Result.Code:= R.ExitCode;
        Result.Out:= R.StdOut.TrimRight([#10, #13]);
        Result.Err:= R.StdErr;
      end;
    // the runner's Counts: tables.DL_FIELDS_INFO/DL_DATASETS_INFO/DL_ENUMVALUES/DL_ERROR_MESSAGES of `repo info --json`, '/'-joined; '' when info fails
    var Counts: TFunc<string, string>:= function(pRepo: string): string
      begin
        Result:= '';
        var R: TRtRun:= Run(['repo', 'info', '--json', '--repo', pRepo]);
        if R.Code <> 0 then Exit;
        var J: TJSONValue:= TJSONObject.ParseJSONValue(R.Out);
        try
          if J <> nil then
            Result:= J.GetValue<string>('tables.DL_FIELDS_INFO') + '/' + J.GetValue<string>('tables.DL_DATASETS_INFO') + '/' +
              J.GetValue<string>('tables.DL_ENUMVALUES') + '/' + J.GetValue<string>('tables.DL_ERROR_MESSAGES');
        finally
          J.Free;
        end;
      end;
    var Repo: string:= Fx.P('a.dlrepo');

    // R1
    var R: TRtRun:= Run(['repo', 'restore', '--in', Golden, '--repo', Repo]);
    FRec.Add('R1 restore golden into a missing repo', (R.Code = 0) and TFile.Exists(Repo), Quote(IntToStr(R.Code)) + ' err=' + R.Err.Trim);

    // R2
    R:= Run(['repo', 'info', '--json', '--repo', Repo]);
    var J: TJSONValue:= TJSONObject.ParseJSONValue(R.Out);
    try
      var SchemaOk: Boolean:= False;
      if J <> nil then
      begin
        var V: TJSONValue:= J.FindValue('schema_version');
        SchemaOk:= (V is TJSONNumber) and (TJSONNumber(V).AsInt = 1);
      end;
      FRec.Add('R2 info --json counts 6/2/3/1 + schema_version 1', (R.Code = 0) and (J <> nil) and (Counts(Repo) = '6/2/3/1') and SchemaOk, Quote(IntToStr(R.Code)));
    finally
      J.Free;
    end;
    var Rt: TRtRun:= Run(['repo', 'info', '--repo', Repo]);
    FRec.Add('R2b info text lists the table counts', (Rt.Code = 0) and Rx(Rt.Out, 'DL_FIELDS_INFO: 6 rows'), Quote(IntToStr(Rt.Code)));

    // R3
    var Bk: string:= Fx.P('b.txt');
    R:= Run(['repo', 'backup', '--output', Bk, '--repo', Repo]);
    var Same: Boolean:= TFile.Exists(Bk) and C4SameBytes(TFile.ReadAllBytes(Bk), TFile.ReadAllBytes(Golden));
    FRec.Add('R3 backup bytes equal the fixture', (R.Code = 0) and Same, Quote(IntToStr(R.Code)));

    // R4
    R:= Run(['repo', 'restore', '--in', Golden, '--repo', Repo]);
    FRec.Add('R4 second restore without --replace fails, counts unchanged', (R.Code = 1) and (Counts(Repo) = '6/2/3/1'), Quote(IntToStr(R.Code)));
    R:= Run(['repo', 'restore', '--in', Golden, '--repo', Repo, '--replace']);
    FRec.Add('R4b restore with --replace succeeds', (R.Code = 0) and (Counts(Repo) = '6/2/3/1'), Quote(IntToStr(R.Code)));

    // R5 (positive control: the same path restores fine with the good fixture in R1)
    var Repo2: string:= Fx.P('c.dlrepo');
    R:= Run(['repo', 'restore', '--in', Bad, '--repo', Repo2]);
    FRec.Add('R5 malformed backup -> exit 2, "line 28", no repository left', (R.Code = 2) and Rx(R.Err, 'line 28') and not TFile.Exists(Repo2) and not TFile.Exists(Repo2 + '.restoring'),
      Quote(IntToStr(R.Code)) + ' err=' + R.Err.Trim);

    // R6
    R:= Run(['repo', 'init', '--repo', Repo]);
    FRec.Add('R6 init on an existing file -> exit 1, rows untouched', (R.Code = 1) and (Counts(Repo) = '6/2/3/1'), Quote(IntToStr(R.Code)));
    var Repo3: string:= Fx.P('sub\d.dlrepo');
    R:= Run(['repo', 'init', '--repo', Repo3]);
    FRec.Add('R6b init on a fresh path -> exit 0, 0/0/0/0', (R.Code = 0) and TFile.Exists(Repo3) and (Counts(Repo3) = '0/0/0/0'), Quote(IntToStr(R.Code)));

    // R7
    var Txt: string:= Fx.P('plain.txt');
    Fx.Put('plain.txt', 'this is not a database'#13#10);
    R:= Run(['repo', 'info', '--repo', Txt]);
    FRec.Add('R7 info on a text file -> exit 1', R.Code = 1, Quote(IntToStr(R.Code)));
    R:= Run(['repo', 'info', '--repo', Fx.P('nothing.dlrepo')]);
    FRec.Add('R7b info on a missing file -> exit 1', R.Code = 1, Quote(IntToStr(R.Code)));

    PathsAndGen(FRec, Fx, Run, Repo);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9RepoCliRoundtripTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9RepoCliRoundtripTest.T1RepoCliRoundtripCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RepoCliRoundtripCheck', ['R1 restore golden into a missing repo', 'R2 info --json counts 6/2/3/1 + schema_version 1', 'R2b info text lists the table counts',
    'R3 backup bytes equal the fixture', 'R4 second restore without --replace fails, counts unchanged', 'R4b restore with --replace succeeds',
    'R5 malformed backup -> exit 2, "line 28", no repository left', 'R6 init on an existing file -> exit 1, rows untouched', 'R6b init on a fresh path -> exit 0, 0/0/0/0',
    'R7 info on a text file -> exit 1', 'R7b info on a missing file -> exit 1', 'R8 --project resolves to _DL-REPO\X.dlrepo',
    'R8b fieldRepository key wins, relative to the project folder', 'R8c --repo beats the project key', 'R9 no --repo/--project -> exit 1',
    'R9b unknown sub-verb -> exit 1 naming the verbs', 'R10 gen-memtable -> exit 0, CreateFooFields on stdout', 'R10b gen-memtable --output writes the file (default name FDMemTable)',
    'R10c bad FieldType -> exit 2', 'R11 import-fb without --connection -> exit 1', 'R11 seed-fb without --connection -> exit 1', 'R11 refresh-schema without --connection -> exit 1']);
  TDUnitX.RegisterTestFixture(TDLT4fs9RepoCliRoundtripTest);

end.
