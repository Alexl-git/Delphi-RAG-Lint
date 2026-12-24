unit DLT.T1682.EnvHelpTableRunner;

/// <summary>Twin of the retired runner run_help_env_table.ps1: the "Environment variables" section of `--help` names EVERY quoted 'DRAGLINT_*' literal under src\ and nothing else.</summary>
/// <remarks>Check for check with the runner: E1 the source scan finds >= 40 names, E2 --help prints the section with >= 40 rows, E3 every quoted literal is a row, E4 no stale row and no duplicate row, E5 CONTROL a fixture source holding a fake name is reported missing (the comparison can fail). The scan strips the rows of ENV_VARS_HELP themselves ("(Name: 'DRAGLINT_X';") first, or the table would satisfy its own check. Unlike DLT.T1682.EnvHelpTable (GetEnvironmentVariable reads only) this twin scans quoted literals, so a read through a named constant counts. --help is a spawned engine call. Category t1682.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Quoted DRAGLINT_* literals versus the --help environment table.</summary>
  [TestFixture]
  [Category('t1682')]
  TDLT1682EnvHelpTableRunnerTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Scans src\, reads --help once, records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1EnvTableRunnerCheck(const pId: string);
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
  ID_E1 = 'E1 source scan finds the variables (non-empty answer)';
  ID_E2 = 'E2 --help prints the Environment variables section';
  ID_E3 = 'E3 every DRAGLINT_* literal under src\ is in the section';
  ID_E4S = 'E4 no stale row (every row is read under src\)';
  ID_E4D = 'E4 no duplicate row';
  ID_E5 = 'E5 control: a fake name in a fixture source is reported missing';
  MIN_NAMES = 40;
  FAKE_NAME = 'DRAGLINT_FAKE_152B_CONTROL';
  ROW_RX = '^  (DRAGLINT_[A-Z0-9_]+)\s';
  TABLE_ROW_RX = '\(Name: ''DRAGLINT_[A-Z0-9_]+'';';
  LITERAL_RX = '''(DRAGLINT_[A-Z0-9_]+)''';

/// <summary>The quoted DRAGLINT_* names of every .pas / .dpr under pRoot, table rows excluded.</summary>
function ScanLiterals(const pRoot: string): TList<string>;
begin
  Result:= TList<string>.Create;
  var TableRow: TRegEx:= TRegEx.Create(TABLE_ROW_RX);
  var Literal: TRegEx:= TRegEx.Create(LITERAL_RX);
  for var Ext: string in ['*.pas', '*.dpr'] do
  begin
    for var F: string in TDirectory.GetFiles(pRoot, Ext, TSearchOption.soAllDirectories) do
    begin
      var Text: string:= TableRow.Replace(TFile.ReadAllText(F), '');
      for var M: TMatch in Literal.Matches(Text) do
        if not Result.Contains(M.Groups[1].Value) then
          Result.Add(M.Groups[1].Value);
    end;
  end;
end;

/// <summary>The row names of the "Environment variables" section of a --help text (duplicates kept).</summary>
function HelpRows(const pHelp: string): TList<string>;
begin
  Result:= TList<string>.Create;
  var InSection: Boolean:= False;
  var Row: TRegEx:= TRegEx.Create(ROW_RX);
  for var L: string in pHelp.Split([#10]) do
  begin
    var Line: string:= L.TrimRight([#13]);
    if not InSection then
      InSection:= Line.StartsWith('Environment variables')
    else if Row.IsMatch(Line) then
      Result.Add(Row.Match(Line).Groups[1].Value)
    else if Line.Trim <> '' then
      Break;
  end;
end;

/// <summary>Comma-joined names of pNames that are not in pOthers.</summary>
function NotIn(pNames, pOthers: TList<string>): string;
begin
  var Found: TStringList:= TStringList.Create;
  try
    Found.Delimiter:= ',';
    Found.StrictDelimiter:= True;
    for var N: string in pNames do
      if not pOthers.Contains(N) then
        Found.Add(N);
    Result:= Found.DelimitedText.Replace(',', ', ');
  finally
    Found.Free;
  end;
end;

/// <summary>Comma-joined names that occur more than once in pRows.</summary>
function Duplicates(pRows: TList<string>): string;
begin
  var Found: TStringList:= TStringList.Create;
  try
    Found.Delimiter:= ',';
    Found.StrictDelimiter:= True;
    for var I: Integer:= 0 to pRows.Count - 1 do
      if (pRows.IndexOf(pRows[I]) = I) and (pRows.LastIndexOf(pRows[I]) <> I) then // dl:ok string-equality-comparison@11fd -- REVIEWED 2026-12-23 PS25-01: IndexOf returns an Integer index, not a string (rule FP)
        Found.Add(pRows[I]);
    Result:= Found.DelimitedText.Replace(',', ', ');
  finally
    Found.Free;
  end;
end;

/// <summary>E5: the same comparison over src\ plus a fixture source holding a fake name must name it.</summary>
procedure ControlCheck(pRec: TC4Rec; pFx: TC4Fx; pReal, pRows: TList<string>);
begin
  var Dir: string:= pFx.P('fakesrc');
  TDirectory.CreateDirectory(Dir);
  TFile.WriteAllText(TPath.Combine(Dir, 'FakeEnv.pas'), 'unit FakeEnv;'#13#10'interface'#13#10'implementation'#13#10 +
    'const X = ''' + FAKE_NAME + ''';'#13#10'end.'#13#10, TEncoding.ASCII);
  var Fake: TList<string>:= ScanLiterals(Dir);
  try
    var All: TList<string>:= TList<string>.Create;
    try
      All.AddRange(pReal);
      All.AddRange(Fake);
      var Ctl: string:= NotIn(All, pRows);
      pRec.Add(ID_E5, Ctl.Contains(FAKE_NAME), Ctl);
    finally
      All.Free;
    end;
  finally
    Fake.Free;
  end;
end;

procedure TDLT1682EnvHelpTableRunnerTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t1682envtblrun');
  try
    var Src: TList<string>:= ScanLiterals(TDLPaths.Repo('src'));
    try
      var Rows: TList<string>:= HelpRows(TDLProcess.Run(TT3.Exe, ['--help'], Fx.Work).Both);
      try
        FRec.Add(ID_E1, Src.Count >= MIN_NAMES, 'names=' + IntToStr(Src.Count));
        FRec.Add(ID_E2, Rows.Count >= MIN_NAMES, 'rows=' + IntToStr(Rows.Count));
        var Miss: string:= NotIn(Src, Rows);
        FRec.Add(ID_E3, Miss.IsEmpty, Miss);
        var Stale: string:= NotIn(Rows, Src);
        FRec.Add(ID_E4S, Stale.IsEmpty, Stale);
        var Dups: string:= Duplicates(Rows);
        FRec.Add(ID_E4D, Dups.IsEmpty, Dups);
        ControlCheck(FRec, Fx, Src, Rows);
      finally
        Rows.Free;
      end;
    finally
      Src.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT1682EnvHelpTableRunnerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT1682EnvHelpTableRunnerTest.T1EnvTableRunnerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EnvTableRunnerCheck', [ID_E1, ID_E2, ID_E3, ID_E4S, ID_E4D, ID_E5]);
  TDUnitX.RegisterTestFixture(TDLT1682EnvHelpTableRunnerTest);

end.
