unit DLT.V250hardcodedstr25.Shapes;

/// <summary>2.5 HARDCODEDSTR25: four FP shapes of hardcoded-string found by the 2.4 rise audit (pooled B+D sample 14/20 TP).
/// s1 an all-capitals literal assigned to a data field (MyFolder.PartNmbr:= 'ALEX TEST'); s2 a trace variable
/// (p_Tracer:= p_Tracer + ' Est %NC'); s3 the DLT trace call; s4 command-line text ('index --all').
/// c1..c6 positive controls: a ShowMessage, a lower-case message in a data field, an all-capitals Caption,
/// a Caption of a control named *Tracer, a raise and a ShowMessage that merely mentions a switch still fire.</summary>
/// <remarks>Calls TxtScanText on the fixture (tests\fixtures\v250\hardcodedstr25\uHardStr25.pas, a unit using
/// Vcl.Forms). Lines 18-21 are the FP shapes, lines 24-29 the controls. Category v250hardcodedstr25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Which fixture lines hardcoded-string reports.</summary>
  [TestFixture]
  [Category('v250hardcodedstr25')]
  TDLTV250hardcodedstr25ShapesTest = class
  strict private
    class function HitLines: TArray<Integer>; static;
    class function Hits(pLine: Integer): Integer; static;
  public
    /// <summary>s1: all-capitals text in a data field is silent.</summary>
    [Test] procedure S1_AllCapsDataFieldSilent;
    /// <summary>s2: a trace variable is silent.</summary>
    [Test] procedure S2_TraceVariableSilent;
    /// <summary>s3: the DLT trace call is silent.</summary>
    [Test] procedure S3_DltTraceCallSilent;
    /// <summary>s4: command-line text is silent.</summary>
    [Test] procedure S4_CommandLineTextSilent;
    /// <summary>c1..c6: the six controls report exactly one finding each.</summary>
    [Test] procedure C1_ControlsFire;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.TXT.Support,
  DLT.Paths;

const
  FIXTURE = 'tests\fixtures\v250\hardcodedstr25\uHardStr25.pas';
  RULE_HS = 'hardcoded-string';
  LINE_ALLCAPS = 18;
  LINE_TRACER = 19;
  LINE_DLT = 20;
  LINE_CMD = 21;
  CONTROL_LINES: array[0..5] of Integer = (24, 25, 26, 27, 28, 29);

class function TDLTV250hardcodedstr25ShapesTest.HitLines: TArray<Integer>;
var
  Found: TList<TLintFinding>;
  Path: string;
begin
  Path:= TDLPaths.Repo(FIXTURE);
  Found:= TList<TLintFinding>.Create;
  try
    TxtScanText(TFile.ReadAllText(Path), Path, False, True, Found, '');
    Result:= nil;
    for var F: TLintFinding in Found do
      if SameText(F.RuleId, RULE_HS) then Result:= Result + [F.StartLine];
  finally
    Found.Free;
  end;
end;

class function TDLTV250hardcodedstr25ShapesTest.Hits(pLine: Integer): Integer;
begin
  Result:= 0;
  for var L: Integer in HitLines do
    if L = pLine then Inc(Result);
end;

procedure TDLTV250hardcodedstr25ShapesTest.S1_AllCapsDataFieldSilent;
begin
  Assert.AreEqual(0, Hits(LINE_ALLCAPS), 'MyFolder.PartNmbr:= ''ALEX TEST''');
end;

procedure TDLTV250hardcodedstr25ShapesTest.S2_TraceVariableSilent;
begin
  Assert.AreEqual(0, Hits(LINE_TRACER), 'p_Tracer:= p_Tracer + '' Est %NC''');
end;

procedure TDLTV250hardcodedstr25ShapesTest.S3_DltTraceCallSilent;
begin
  Assert.AreEqual(0, Hits(LINE_DLT), 'DLT(''hover'', ...)');
end;

procedure TDLTV250hardcodedstr25ShapesTest.S4_CommandLineTextSilent;
begin
  Assert.AreEqual(0, Hits(LINE_CMD), 'ManifestWriteRefused(''index --all'', ...)');
end;

procedure TDLTV250hardcodedstr25ShapesTest.C1_ControlsFire;
begin
  for var L: Integer in CONTROL_LINES do
    Assert.AreEqual(1, Hits(L), 'positive control on fixture line ' + L.ToString);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV250hardcodedstr25ShapesTest);

end.
