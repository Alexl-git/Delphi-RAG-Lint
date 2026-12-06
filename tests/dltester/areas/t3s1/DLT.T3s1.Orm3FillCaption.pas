unit DLT.T3s1.Orm3FillCaption;

/// <summary>Twin (PARTIAL) of run_v162_ORM3_FILL_CAPTION.ps1 (ORM3-FILL OC5, the OQ3 caption rule) part 2: `repo read-dfm` on tests\fixtures\fieldrepo\caption wires the rule into DISPLAY_LABEL planning. C1 a label equal to the field name is not stored, C2 a '~' label is stored normalised, C3 disagreeing datasets: the most stated caption checked and the other unchecked, C3b apply writes the 5 checked changes, C4 a real repository caption wins (unchecked update + warning), C5 an empty repository caption takes the DFM label, C6 equal after normalising = no change.</summary>
/// <remarks>Seven of the runner's checks (C1, C2, C3, C3b, C4, C5, C6 -> 7 tests). NOT twinned: part 1 (U0 builds tests\fieldrepo\CaptionRuleTests.dpr with dcc64, U1 runs it): needs a compiler build; the runner's -SkipUnit switch is exactly this twin's scope. The engine is SPAWNED; output is stdout and stderr merged with CRLF folded to LF (as the runner joins lines with LF). Category t3s1.</remarks>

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
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common;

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
  TC4Registry.Add('T1Orm3FillCaptionCheck', ['C1 a label = the field name (any case) is not stored', 'C2 a ~ label is stored normalised',
    'C3 disagreeing datasets: the most stated caption checked, the other unchecked', 'C3b apply writes the 5 checked changes',
    'C4 a real repository caption wins: unchecked update + warning', 'C5 an empty repository caption takes the DFM label, checked', 'C6 equal after normalising / equal = no change']);
  TDUnitX.RegisterTestFixture(TDLT3s1Orm3FillCaptionTest);

end.
