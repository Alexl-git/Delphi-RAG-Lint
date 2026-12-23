unit DLT.T3s1.Orm3FillCaption;

/// <summary>Twin of run_v162_ORM3_FILL_CAPTION.ps1 (ORM3-FILL OC5, the OQ3 caption rule): part 1 builds tests\fieldrepo\CaptionRuleTests.dpr with the gated dcc64 and runs it (U0, U1); part 2: `repo read-dfm` on tests\fixtures\fieldrepo\caption wires the rule into DISPLAY_LABEL planning. C1 a label equal to the field name is not stored, C2 a '~' label is stored normalised, C3 disagreeing datasets: the most stated caption checked and the other unchecked, C3b apply writes the 5 checked changes, C4 a real repository caption wins (unchecked update + warning), C5 an empty repository caption takes the DFM label, C6 equal after normalising = no change.</summary>
/// <remarks>All nine checks of the runner (U0, U1, C1, C2, C3, C3b, C4, C5, C6 -> 9 tests). U1 passes on exit 0 plus a SUMMARY line ending in pass=N fail=0 with N >= 1, as the runner does; the runner's -SkipUnit switch has no twin (a skipped check is not a pass). The engine is SPAWNED; output is stdout and stderr merged with CRLF folded to LF (as the runner joins lines with LF). Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_ORM3_FILL_CAPTION.ps1 twin (part 2 only).</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1Orm3FillCaptionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Orm3FillCaptionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common,
  DLT.T3s1.Common;

const
  TAIL_LINES = 8;

/// <summary>Merged stdout + stderr with CRLF folded to LF.</summary>
function Merged(const pRes: TDLProcResult): string;
begin
  Result:= pRes.Both.Replace(#13#10, #10);
end;

procedure TDLT3s1Orm3FillCaptionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1orm3cap');
  try
    var UnitDir: string:= Fx.P('unit');
    var Bld: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\fieldrepo'), 'CaptionRuleTests.dpr',
      '-B -U"' + TDLPaths.Repo('src\sql') + '" -NSSystem;Winapi;System.Win;Data;FireDAC', UnitDir);
    FRec.Add('U0 the unit tests build', TT4e7.BuildOk(Bld), TT4e7.Tail(Bld.StdOut, TAIL_LINES));
    var UExe: string:= TPath.Combine(UnitDir, 'CaptionRuleTests.exe');
    var Sum: string:= '';
    var UCode: Integer:= -1;
    if TFile.Exists(UExe) then
    begin
      var U: TDLProcResult:= TDLProcess.Run(UExe, [], UnitDir);
      UCode:= U.ExitCode;
      for var L: string in TT4e7.Lines(U.Both) do
      begin
        if L.StartsWith('SUMMARY ') then
        begin
          Sum:= L;
        end;
      end;
    end;
    FRec.Add('U1 unit tests', (UCode = 0) and C4Rx(Sum, 'pass=[1-9]\d* fail=0$'), 'exit ' + IntToStr(UCode) + '; ' + Sum);
    var Fix: string:= TDLPaths.Repo('tests\fixtures\fieldrepo\caption');
    var X: string:= Fx.P('x.dlrepo');
    TT3.Go(Fx, ['repo', 'init', '--repo', X]);
    var RA: TDLProcResult:= TT3.Go(Fx, ['repo', 'read-dfm', '--repo', X, '--dfm', Fix + '\uCapA.dfm', '--direction', 'dfm-to-repo']);
    var A: string:= Merged(RA);
    FRec.Add('C1 a label = the field name (any case) is not stored',
      (RA.ExitCode = 0) and C4Rx(A, '(?m)^\[\d+\] insert DL_FIELDS_INFO PARTS\|DESCR: [^\n]*$') and not C4Rx(A, 'PARTS\|DESCR: [^\n]*DISPLAY_LABEL'), A);
    FRec.Add('C2 a ~ label is stored normalised', A.Contains('PARTS|QTY:  -> FIELD_KIND=1; DISPLAY_LABEL=Min pcs;') and not A.Contains('Min~pcs'), A);
    FRec.Add('C3 disagreeing datasets: the most stated caption checked, the other unchecked',
      A.Contains('PARTS|NOTE DISPLAY_LABEL:  -> Remark'#10'  (unchecked)') and C4Rx(A, 'PARTS\|NOTE DISPLAY_LABEL:  -> Comment(\n\[|\nwarning)') and
      A.Contains('direction dfm-to-repo, 6 changes, 0 blocked, 1 unchecked'), A);
    var Ap: TDLProcResult:= TT3.Go(Fx, ['repo', 'read-dfm', '--repo', X, '--dfm', Fix + '\uCapA.dfm', '--direction', 'dfm-to-repo', '--apply']);
    FRec.Add('C3b apply writes the 5 checked changes', (Ap.ExitCode = 0) and Merged(Ap).Contains('applied: 5 changes'), Merged(Ap));
    var B: string:= Merged(TT3.Go(Fx, ['repo', 'read-dfm', '--repo', X, '--dfm', Fix + '\uCapB.dfm', '--direction', 'dfm-to-repo']));
    FRec.Add('C4 a real repository caption wins: unchecked update + warning',
      B.Contains('PARTS|PARTNO DISPLAY_LABEL: Part number -> Part no.'#10'  (unchecked)') and B.Contains('PARTS.PARTNO DISPLAY_LABEL: repository caption kept (OQ3)'), B);
    FRec.Add('C5 an empty repository caption takes the DFM label, checked', C4Rx(B, 'PARTS\|DESCR DISPLAY_LABEL:  -> Description(\n\[|\nwarning|\ndry)'), B);
    FRec.Add('C6 equal after normalising / equal = no change',
      not B.Contains('PARTS|QTY DISPLAY_LABEL') and not B.Contains('PARTS|NOTE DISPLAY_LABEL') and B.Contains('direction dfm-to-repo, 2 changes, 0 blocked, 1 unchecked'), B);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1Orm3FillCaptionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1Orm3FillCaptionTest.T1Orm3FillCaptionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Orm3FillCaptionCheck', ['U0 the unit tests build', 'U1 unit tests', 'C1 a label = the field name (any case) is not stored', 'C2 a ~ label is stored normalised',
    'C3 disagreeing datasets: the most stated caption checked, the other unchecked', 'C3b apply writes the 5 checked changes',
    'C4 a real repository caption wins: unchecked update + warning', 'C5 an empty repository caption takes the DFM label, checked', 'C6 equal after normalising / equal = no change']);
  TDUnitX.RegisterTestFixture(TDLT3s1Orm3FillCaptionTest);

end.
