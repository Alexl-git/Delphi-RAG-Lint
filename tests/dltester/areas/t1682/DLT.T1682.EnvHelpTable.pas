unit DLT.T1682.EnvHelpTable;

/// <summary>Guard (1.68.2 TESTS item 5): every DRAGLINT_* name a source under src\ reads with GetEnvironmentVariable('DRAGLINT_...') is a row of the "Environment variables" section of `--help`.</summary>
/// <remarks>4 checks: S1 the scan finds the reads (a broken scan must not pass vacuously), S2 --help prints the section, S3 no read is missing from the table, S4 POSITIVE CONTROL: a fixture source reading a name that is not in --help is reported missing (the check can fail). The table is printed from ENV_VARS_HELP in src\cli\DRagLint.CLI.pas; its own rows are not GetEnvironmentVariable calls, so the table cannot satisfy itself. A read through a named constant is the PowerShell runner run_help_env_table.ps1 (quoted-literal scan), not this guard. --help is a spawned engine call. Category t1682.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>GetEnvironmentVariable reads versus the --help environment table.</summary>
  [TestFixture]
  [Category('t1682')]
  TDLT1682EnvHelpTableTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Scans src\, reads --help once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1EnvHelpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common;

const
  ID_S1 = 'S1 the source scan finds the DRAGLINT_* reads under src';
  ID_S2 = 'S2 --help prints the Environment variables section';
  ID_S3 = 'S3 every GetEnvironmentVariable DRAGLINT_* name is a row of the section';
  ID_S4 = 'S4 CONTROL a fixture source reading a name missing from --help is reported';
  MIN_NAMES = 40;
  FAKE_NAME = 'DRAGLINT_FAKE_1682_CONTROL';
  READ_RX = 'GetEnvironmentVariable\(\s*''(DRAGLINT_[A-Z0-9_]+)''';
  ROW_RX = '^  (DRAGLINT_[A-Z0-9_]+)\s';

/// <summary>The DRAGLINT_* names read with GetEnvironmentVariable in every .pas / .dpr under pRoot.</summary>
function ScanReads(const pRoot: string): TList<string>;
begin
  Result:= TList<string>.Create;
  for var Ext: string in ['*.pas', '*.dpr'] do
    for var F: string in TDirectory.GetFiles(pRoot, Ext, TSearchOption.soAllDirectories) do
      for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(F), READ_RX) do
        if not Result.Contains(M.Groups[1].Value) then
          Result.Add(M.Groups[1].Value);
end;

/// <summary>The row names of the "Environment variables" section of a --help text.</summary>
function HelpRows(const pHelp: string): TList<string>;
begin
  Result:= TList<string>.Create;
  var InSection: Boolean:= False;
  for var L: string in pHelp.Split([#10]) do
  begin
    var Line: string:= L.TrimRight([#13]);
    if not InSection then
      InSection:= Line.StartsWith('Environment variables')
    else if TRegEx.IsMatch(Line, ROW_RX) then
      Result.Add(TRegEx.Match(Line, ROW_RX).Groups[1].Value)
    else if Line.Trim <> '' then
      Break;
  end;
end;

/// <summary>The names of pReads that are not in pRows, comma-joined.</summary>
function MissingFrom(pReads, pRows: TList<string>): string;
begin
  Result:= '';
  for var N: string in pReads do
    if not pRows.Contains(N) then
      Result:= Result + (if Result = '' then '' else ', ') + N;
end;

/// <summary>The S4 control: a fixture source reading a name that --help does not list must be reported.</summary>
procedure ControlCheck(pRec: TC4Rec; pFx: TC4Fx; pRows: TList<string>);
begin
  var Dir: string:= pFx.P('fakesrc');
  TDirectory.CreateDirectory(Dir);
  TFile.WriteAllText(TPath.Combine(Dir, 'FakeEnv.pas'), 'unit FakeEnv;'#13#10'interface'#13#10'implementation'#13#10 +
    'uses System.SysUtils;'#13#10'var V: string = '''';'#13#10'initialization'#13#10'  V:= GetEnvironmentVariable(''' + FAKE_NAME + ''');'#13#10'end.'#13#10, TEncoding.ASCII);
  var Fake: TList<string>:= ScanReads(Dir);
  try
    pRec.Add(ID_S4, (Fake.Count = 1) and (MissingFrom(Fake, pRows) = FAKE_NAME), 'fake=' + MissingFrom(Fake, pRows));
  finally
    Fake.Free;
  end;
end;

/// <summary>S1 to S3 over the real src\ and the engine's --help.</summary>
procedure RealChecks(pRec: TC4Rec; pFx: TC4Fx);
begin
  var Reads: TList<string>:= ScanReads(TDLPaths.Repo('src'));
  try
    var Rows: TList<string>:= HelpRows(TDLProcess.Run(TT3.Exe, ['--help'], pFx.Work).Both);
    try
      pRec.Add(ID_S1, Reads.Count >= MIN_NAMES, 'names=' + IntToStr(Reads.Count));
      pRec.Add(ID_S2, Rows.Count >= MIN_NAMES, 'rows=' + IntToStr(Rows.Count));
      var Miss: string:= MissingFrom(Reads, Rows);
      pRec.Add(ID_S3, Miss = '', 'missing from --help: ' + Miss);
      ControlCheck(pRec, pFx, Rows);
    finally
      Rows.Free;
    end;
  finally
    Reads.Free;
  end;
end;

procedure TDLT1682EnvHelpTableTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t1682envhelp');
  try
    RealChecks(FRec, Fx);
  finally
    Fx.Free;
  end;
end;
procedure TDLT1682EnvHelpTableTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT1682EnvHelpTableTest.T1EnvHelpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EnvHelpCheck', [ID_S1, ID_S2, ID_S3, ID_S4]);
  TDUnitX.RegisterTestFixture(TDLT1682EnvHelpTableTest);

end.
