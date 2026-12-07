unit DLT.T4cs3.LoneCrLineAccounting;

/// <summary>Twin of run_lone_cr_line_accounting.ps1: a CR that is not part of a CRLF is a line terminator to Delphi and the IDE, so `lint` must number lines after it as the editor does: clean.pas (CRLF only) reports empty-procedure-body at 13/17 (regression control), withlf.pas (one extra LF, the oracle) at 14/18, lonecr.pas (one extra bare CR, byte-identical to withlf except 13 vs 10) at 14/18 -- the fix; and lonecr / withlf report the same lines, each one line after clean.</summary>
/// <remarks>13 runner checks -> 13 tests, 1:1 (ids = the runner Check names). Three fixtures written as bytes, three spawned hermetic `lint <file>` calls (stdout only, as the runner discards stderr). Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lone_cr_line_accounting.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3LoneCrLineAccountingTest = class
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
    procedure T1LoneCrLineAccountingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4cs3.Common;

const
  ID_CLEAN_NOCR = 'clean.pas contains NO lone CR';
  ID_LONE_ONE = 'lonecr.pas contains EXACTLY one';
  ID_LF_NOCR = 'withlf.pas contains NO lone CR';
  ID_SAMELEN = 'lonecr and withlf are the same LENGTH (one byte differs, 13 vs 10)';
  ID_PLUSONE = 'lonecr is exactly one byte longer than clean';
  ID_CLEAN_TWO = 'clean.pas yields two empty-procedure-body findings';
  ID_LONE_TWO = 'lonecr.pas yields two';
  ID_LF_TWO = 'withlf.pas yields two';
  ID_CLEAN_LINES = 'clean.pas reports 13 and 17 (regression control -- no lone CR, nothing must shift)';
  ID_LF_LINES = 'withlf.pas reports 14 and 18 (the ORACLE -- an ordinary LF, always numbered correctly)';
  ID_LONE_LINES = 'lonecr.pas reports 14 and 18 -- THE FIX';
  ID_SAME = 'lonecr and withlf report the SAME lines';
  ID_SHIFT = 'and they differ from clean by exactly one line each';
  RULE = 'empty-procedure-body';
  CR = 13;
  LF = 10;

/// <summary>Counts the bare CR bytes (a CR not followed by LF) of a file.</summary>
function CountLoneCr(const pPath: string): Integer;
begin
  Result:= 0;
  var B: TBytes:= TFile.ReadAllBytes(pPath);
  for var I: Integer:= 0 to High(B) do
    if (B[I] = CR) and ((I + 1 >= Length(B)) or (B[I + 1] <> LF)) then
      Inc(Result);
end;

/// <summary>Size of a file in bytes.</summary>
function FileLen(const pPath: string): Int64;
begin
  Result:= Length(TFile.ReadAllBytes(pPath));
end;


procedure TDLT4cs3LoneCrLineAccountingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3lonecr');
  try
    var Body: string:= 'unit LoneCrProbe;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TProbe = class'#13#10'    procedure Alpha;'#13#10'    procedure Beta;'#13#10'  end;'#13#10#13#10 +
      'implementation'#13#10#13#10'procedure TProbe.Alpha;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure TProbe.Beta;'#13#10'begin'#13#10'end;'#13#10#13#10'end.';
    var Impl: string:= 'implementation'#13#10;
    var FClean: string:= Fx.P('clean.pas');
    var FLone: string:= Fx.P('lonecr.pas');
    var FLf: string:= Fx.P('withlf.pas');
    TFile.WriteAllText(FClean, Body + #13#10, TEncoding.ASCII);
    TFile.WriteAllText(FLone, Body.Replace(Impl, Impl + #13) + #13#10, TEncoding.ASCII);
    TFile.WriteAllText(FLf, Body.Replace(Impl, Impl + #10) + #13#10, TEncoding.ASCII);
    FRec.Add(ID_CLEAN_NOCR, CountLoneCr(FClean) = 0, 'found ' + IntToStr(CountLoneCr(FClean)));
    FRec.Add(ID_LONE_ONE, CountLoneCr(FLone) = 1, 'found ' + IntToStr(CountLoneCr(FLone)));
    FRec.Add(ID_LF_NOCR, CountLoneCr(FLf) = 0, 'found ' + IntToStr(CountLoneCr(FLf)));
    FRec.Add(ID_SAMELEN, FileLen(FLone) = FileLen(FLf), 'lonecr=' + IntToStr(FileLen(FLone)) + ' withlf=' + IntToStr(FileLen(FLf)));
    FRec.Add(ID_PLUSONE, FileLen(FLone) = FileLen(FClean) + 1, 'lonecr=' + IntToStr(FileLen(FLone)) + ' clean=' + IntToStr(FileLen(FClean)));
    var LnClean: TArray<Integer>:= TT4cs3.RuleLines(TT4cs3.Eng(Fx, ['lint', FClean]).StdOut, RULE);
    var LnLone: TArray<Integer>:= TT4cs3.RuleLines(TT4cs3.Eng(Fx, ['lint', FLone]).StdOut, RULE);
    var LnLf: TArray<Integer>:= TT4cs3.RuleLines(TT4cs3.Eng(Fx, ['lint', FLf]).StdOut, RULE);
    FRec.Add(ID_CLEAN_TWO, Length(LnClean) = 2, 'got ' + TT4cs3.Show(LnClean));
    FRec.Add(ID_LONE_TWO, Length(LnLone) = 2, 'got ' + TT4cs3.Show(LnLone));
    FRec.Add(ID_LF_TWO, Length(LnLf) = 2, 'got ' + TT4cs3.Show(LnLf));
    FRec.Add(ID_CLEAN_LINES, TT4cs3.Show(LnClean) = '13,17', 'got ' + TT4cs3.Show(LnClean));
    FRec.Add(ID_LF_LINES, TT4cs3.Show(LnLf) = '14,18', 'got ' + TT4cs3.Show(LnLf));
    FRec.Add(ID_LONE_LINES, TT4cs3.Show(LnLone) = '14,18', 'got ' + TT4cs3.Show(LnLone) + ' -- 13,17 is the PRE-FIX behaviour: tree-sitter did not count the bare CR as a row');
    FRec.Add(ID_SAME, TT4cs3.Show(LnLone) = TT4cs3.Show(LnLf), 'lonecr=' + TT4cs3.Show(LnLone) + ' withlf=' + TT4cs3.Show(LnLf));
    FRec.Add(ID_SHIFT, (Length(LnLone) = 2) and (Length(LnClean) = 2) and (LnLone[0] - LnClean[0] = 1) and (LnLone[1] - LnClean[1] = 1),
      'clean=' + TT4cs3.Show(LnClean) + ' lonecr=' + TT4cs3.Show(LnLone));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3LoneCrLineAccountingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3LoneCrLineAccountingTest.T1LoneCrLineAccountingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LoneCrLineAccountingCheck', [
    ID_CLEAN_NOCR,
    ID_LONE_ONE,
    ID_LF_NOCR,
    ID_SAMELEN,
    ID_PLUSONE,
    ID_CLEAN_TWO,
    ID_LONE_TWO,
    ID_LF_TWO,
    ID_CLEAN_LINES,
    ID_LF_LINES,
    ID_LONE_LINES,
    ID_SAME,
    ID_SHIFT]);
  TDUnitX.RegisterTestFixture(TDLT4cs3LoneCrLineAccountingTest);

end.