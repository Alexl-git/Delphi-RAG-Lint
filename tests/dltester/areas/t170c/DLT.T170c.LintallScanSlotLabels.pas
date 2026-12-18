unit DLT.T170c.LintallScanSlotLabels;

/// <summary>Twin of run_lintall_scan_slot_labels.ps1 (PF2, wave 150 item 3): the DRAGLINT_PROFILE per-file breakdown of lint-all names each of the five checkers that used to share one window labelled 'NamingChecker.Check' (AstChecker.CheckWithHiding, AstChecker.CheckEnumBareReadScoped, MissingUsesChecker.Check, EnumOrdinalCastChecker.Check, NamingChecker.Check) as its own slot row, and each row reports the fixture's file count (the window ran once per file).</summary>
/// <remarks>All 11 checks of the runner, one test case each (ids = the runner's labels): the breakdown line, then per slot "slot row" and "ran once per file". Fixture = the 60-unit PF2 missing-uses project (Fns = 2) built by DLT.T4ds4.ProjectRulesProfileLaps.BuildFixture; the breakdown is read from stderr of `lint-all --db &lt;db&gt; --json` run with DRAGLINT_PROFILE set for that call only. Category t170c.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lintall_scan_slot_labels.ps1 twin.</summary>
  [TestFixture]
  [Category('t170c')]
  TDLT170cLintallScanSlotLabelsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SlotLabelCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4ds4.ProjectRulesProfileLaps;

const
  SLOTS: array[0..4] of string = ('AstChecker.CheckWithHiding', 'AstChecker.CheckEnumBareReadScoped', 'MissingUsesChecker.Check',
    'EnumOrdinalCastChecker.Check', 'NamingChecker.Check');

var
  IDS: TArray<string>;

procedure TDLT170cLintallScanSlotLabelsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170cslots');
  try
    var Db: string:= BuildFixture(Fx);
    if not TFile.Exists(Db) then
      raise EFileNotFoundException.Create('no fixture DB');
    var Err: string:= TT3.Profiled(Fx, ['lint-all', '--db', Db, '--json']);
    var M: TMatch:= TRegEx.Match(Err, 'PER-FILE SCAN BREAKDOWN \((\d+) file');
    FRec.Add(IDS[0], M.Success, '');
    var Files: Integer:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
    for var N: Integer:= 0 to High(SLOTS) do
    begin
      var Row: TMatch:= TRegEx.Match(Err, '^\s+' + TRegEx.Escape(SLOTS[N]) + '\s+[\d.]+ s\s+\((\d+) file', [roMultiLine]);
      FRec.Add(IDS[1 + 2 * N], Row.Success, '');
      if Row.Success then
        FRec.Add(IDS[2 + 2 * N], StrToInt(Row.Groups[1].Value) = Files, 'rows=' + Row.Groups[1].Value + ' files=' + IntToStr(Files));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170cLintallScanSlotLabelsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170cLintallScanSlotLabelsTest.T1SlotLabelCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  IDS:= ['the profile prints the per-file breakdown'];
  for var Slot: string in SLOTS do
    IDS:= IDS + ['slot row ''' + Slot + '''', '''' + Slot + ''' ran once per file'];
  TC4Registry.Add('T1SlotLabelCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT170cLintallScanSlotLabelsTest);

end.