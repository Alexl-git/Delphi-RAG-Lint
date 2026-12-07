unit DLT.T2n1.Wikigen;

/// <summary>Twin of run_v156_WIKIGEN.ps1: `repo gen-wiki` (lane WIKIGEN, CC-3): pages per table / per field, determinism, stale pages, ASCII + CRLF, --dry-run, usage exit; PARTIAL: the project-section arm D1, D2, D4 (a hand-filled index fixture made by tests\fixtures\v156\WIKIGEN\mkdb.ps1, formerly mkdb.py) has no twin yet; D3 (no project sections without --db) is twinned.</summary>
/// <remarks>Same checks and expectations as the runner (A0..A9, B1..B5, C1, C2, D3). The engine runs in-process (TDLEngine), stdout and stderr merged as the runner's 2&gt;&amp;1. Scratch folder from TC4Fx. Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_WIKIGEN.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1WikigenTest = class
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
    procedure O1WikigenCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths;

const
  AsciiMax = $7F;

/// <summary>Reads a file as ASCII text.</summary>
function Asc(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ASCII);
end;

procedure TDLT2n1WikigenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2nwikigen');
  try
    var Src: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\fieldrepo\golden_v2.txt')).Replace('DISPLAY_LABEL=City', 'DISPLAY_LABEL=Stadt'#$5C'u00E4');
    var Txt: string:= Fx.P('in.txt');
    TFile.WriteAllText(Txt, Src, TEncoding.ASCII);
    var Repo: string:= Fx.P('r.dlrepo');
    var R: TDLRunResult:= TDLEngine.Run(['repo', 'restore', '--repo', Repo, '--in', Txt], Fx.Work);
    FRec.Add('A0 restore the fixture repository', R.ExitCode = 0, R.Both);

    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo], Fx.Work);
    FRec.Add('A1 no --out = exit 2', R.ExitCode = 2, IntToStr(R.ExitCode) + ' ' + R.Both);
    var O1: string:= Fx.P('o1');
    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--output', Fx.P('o0')], Fx.Work);
    FRec.Add('A1b the canonical --output spelling works as --out does', (R.ExitCode = 0) and TRegEx.IsMatch(R.Both, '2 written'), R.Both);
    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O1], Fx.Work);
    FRec.Add('A2 run exits 0, 2 written', (R.ExitCode = 0) and TRegEx.IsMatch(R.Both, '2 written, 0 unchanged'), R.Both);
    FRec.Add('A3 note: no project index', TRegEx.IsMatch(R.Both, 'note: no project index'));
    var Cust: string:= TPath.Combine(O1, 'CUSTOMER.md');
    var TxtC: string:= (if TFile.Exists(Cust) then Asc(Cust) else '');
    FRec.Add('A4 pages: CUSTOMER.md and ORDERS.md', TFile.Exists(Cust) and TFile.Exists(TPath.Combine(O1, 'ORDERS.md')));
    var NonAscii: Boolean:= False;
    if TFile.Exists(Cust) then
      for var B: Byte in TFile.ReadAllBytes(Cust) do
        if B > AsciiMax then
          NonAscii:= True;
    FRec.Add('A5 caption heading, anchor and entity', TRegEx.IsMatch(TxtC, '^## Stadt&#228;\r$', [roMultiLine]) and TxtC.Contains('<a id="city"></a>') and not NonAscii);
    FRec.Add('A6 CRLF only (no bare LF)', (TRegEx.Matches(TxtC, '(?<!\r)\n').Count = 0) and TxtC.Contains(#13#10));
    FRec.Add('A7 dl:wiki block with TABLE.FIELD alias', TRegEx.IsMatch(TxtC, '/// dl:wiki Stadt&#228;') and TRegEx.IsMatch(TxtC, '/// Aliases: .*CUSTOMER\.CITY'));
    FRec.Add('A8 fields sorted: CITY before ID before NAME', (TxtC.IndexOf('id="city"') < TxtC.IndexOf('id="id"')) and (TxtC.IndexOf('id="id"') < TxtC.IndexOf('id="name"')));
    FRec.Add('A9 summary prose printed', TRegEx.IsMatch(TxtC, 'City of the customer'));

    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O1], Fx.Work);
    FRec.Add('B1 second run: 0 written, 2 unchanged', TRegEx.IsMatch(R.Both, '0 written, 2 unchanged'), R.Both);
    var O2: string:= Fx.P('o2');
    TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O2, '--per-field'], Fx.Work);
    var Tp: string:= (if TFile.Exists(TPath.Combine(O2, 'CUSTOMER.md')) then Asc(TPath.Combine(O2, 'CUSTOMER.md')) else '');
    FRec.Add('B2 --per-field: CUSTOMER.CITY.md exists, table page links it', TFile.Exists(TPath.Combine(O2, 'CUSTOMER.CITY.md')) and TRegEx.IsMatch(Tp, 'CUSTOMER\.CITY\.md'));
    FRec.Add('B3 --per-field: table page has no field section (positive control: default page has)', not TRegEx.IsMatch(Tp, 'Kind: data') and TRegEx.IsMatch(TxtC, 'Kind: data'));
    var O3: string:= Fx.P('o3');
    TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O3, '--table', 'orders'], Fx.Work);
    FRec.Add('B4 --table narrows to ORDERS.md only', TFile.Exists(TPath.Combine(O3, 'ORDERS.md')) and not TFile.Exists(TPath.Combine(O3, 'CUSTOMER.md')));
    var O4: string:= Fx.P('o4');
    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O4, '--dry-run'], Fx.Work);
    FRec.Add('B5 --dry-run writes nothing, reports 2', (R.ExitCode = 0) and not TDirectory.Exists(O4) and TRegEx.IsMatch(R.Both, '2 would be written'), R.Both);
    TFile.WriteAllText(TPath.Combine(O1, 'GONE.md'), '<!-- dl:wikigen table GONE -->'#13#10'# GONE'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(O1, 'README.md'), 'hand written'#13#10, TEncoding.ASCII);
    R:= TDLEngine.Run(['repo', 'gen-wiki', '--repo', Repo, '--out', O1], Fx.Work);
    FRec.Add('C1 stale generated page listed, never deleted', TRegEx.IsMatch(R.Both, 'stale page: GONE\.md') and TFile.Exists(TPath.Combine(O1, 'GONE.md')), R.Both);
    FRec.Add('C2 hand-written page and live pages are not stale (positive control: C1)', not TRegEx.IsMatch(R.Both, 'stale page: README') and not TRegEx.IsMatch(R.Both, 'stale page: CUSTOMER'), R.Both);
    FRec.Add('D3 no project sections without --db (positive control: D1)', not TRegEx.IsMatch(TxtC, '### Shown in'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2n1WikigenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1WikigenTest.O1WikigenCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1WikigenCheck', ['A0 restore the fixture repository', 'A1 no --out = exit 2', 'A1b the canonical --output spelling works as --out does', 'A2 run exits 0, 2 written',
    'A3 note: no project index', 'A4 pages: CUSTOMER.md and ORDERS.md', 'A5 caption heading, anchor and entity', 'A6 CRLF only (no bare LF)', 'A7 dl:wiki block with TABLE.FIELD alias',
    'A8 fields sorted: CITY before ID before NAME', 'A9 summary prose printed', 'B1 second run: 0 written, 2 unchanged', 'B2 --per-field: CUSTOMER.CITY.md exists, table page links it',
    'B3 --per-field: table page has no field section (positive control: default page has)', 'B4 --table narrows to ORDERS.md only', 'B5 --dry-run writes nothing, reports 2',
    'C1 stale generated page listed, never deleted', 'C2 hand-written page and live pages are not stale (positive control: C1)', 'D3 no project sections without --db (positive control: D1)']);
  TDUnitX.RegisterTestFixture(TDLT2n1WikigenTest);

end.
