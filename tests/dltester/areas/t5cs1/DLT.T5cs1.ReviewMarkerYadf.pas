unit DLT.T5cs1.ReviewMarkerYadf;

/// <summary>Twin of run_review_marker_yadf.ps1: a dl:ok review marker with its content hash (try-except-swallowed@hhhh) survives the YADF formatter: drag-lint supplies the hash, the file lints clean before the reformat, YADF keeps the marker text verbatim and really reformats the line, the hash still matches (no finding, no review-marker-stale hint) afterwards, and the file is still 7-bit ASCII.</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1. Spawned engine for lint; the formatter is the real YADF.exe (C:\Projects\YADF\Win64\Debug\EXE\YADF.exe) run on a scratch file only. Skipped-by-data arm: when YADF is not built the runner exits 77 (SKIP) and every test of this twin passes with a SKIP message. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_review_marker_yadf.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1ReviewMarkerYadfTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ReviewMarkerYadfCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T5cs1.Common;

const
  ID_01 = 'drag-lint supplied a hash';
  ID_02 = 'clean before reformat';
  ID_03 = '1 marker text survives YADF verbatim';
  ID_04 = '1b YADF actually reformatted the line';
  ID_05 = '2 hash still matches after YADF';
  ID_06 = '2b no stale hint after YADF';
  ID_07 = '3 still 7-bit ASCII';

  YADF_EXE = 'C:\Projects\YADF\Win64\Debug\EXE\YADF.exe';  // dl:ok hardcoded-absolute-path@f6f9 -- REVIEWED 2026-12-06 DTEST5C: the runner's own fixed install path of the external YADF formatter; the test skips when it is absent
  EXCEPT_LINE = '        EXCEPT';
  ASCII_MAX = 127;

/// <summary>The runner's body lines with the EXCEPT line carrying pTail after it.</summary>
function BodyWith(const pTail: string): TArray<string>;
begin
  Result:= ['unit MarkYadf;', '', 'interface', '', 'procedure Run;', '', 'implementation', '',
    'procedure Run;', 'begin', '      try', '    Beep;', EXCEPT_LINE + pTail, '  end;', 'end;', '', 'end.'];
end;

procedure TDLT5cs1ReviewMarkerYadfTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TFile.Exists(YADF_EXE) then
  begin
    FSkip:= 'SKIP: review-marker-yadf: YADF not built at ' + YADF_EXE;
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1yadf');
  try
    var Src: string:= Fx.P('MarkYadf.pas');
    TT5.PutAscii(Src, BodyWith(' // dl:ok try-except-swallowed'));
    var Msg: string:= TT3.Go(Fx, ['lint', Src]).Both;
    var Hash: string:= TT5.GrpI(TT5.Cs(Msg, 'try-except-swallowed@([0-9a-f]{4})'), 1);
    FRec.Add(ID_01, TRegEx.IsMatch(Hash, '^[0-9a-f]{4}$'), 'hash=' + Hash);
    var Marker: string:= '// dl:ok try-except-swallowed@' + Hash + ' -- rethrown by the caller';
    TT5.PutAscii(Src, BodyWith(' ' + Marker));
    FRec.Add(ID_02, not C4Rx(TT3.Go(Fx, ['lint', Src]).Both, 'try-except-swallowed:'));
    TDLProcess.Run(YADF_EXE, [Src], Fx.Work, PROC_TIMEOUT_MS);
    var After: string:= TFile.ReadAllText(Src);
    FRec.Add(ID_03, ContainsText(After, Marker));
    FRec.Add(ID_04, not C4Rx(After, '        EXCEPT '));
    var Out2: string:= TT3.Go(Fx, ['lint', Src]).Both;
    FRec.Add(ID_05, not C4Rx(Out2, 'try-except-swallowed:'));
    FRec.Add(ID_06, not C4Rx(Out2, 'review-marker-stale'));
    var Ascii: Boolean:= True;
    for var B: Byte in TFile.ReadAllBytes(Src) do
      if B > ASCII_MAX then
        Ascii:= False;
    FRec.Add(ID_07, Ascii);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5cs1ReviewMarkerYadfTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1ReviewMarkerYadfTest.T1ReviewMarkerYadfCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip)
  else
    FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ReviewMarkerYadfCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07]);
  TDUnitX.RegisterTestFixture(TDLT5cs1ReviewMarkerYadfTest);

end.
