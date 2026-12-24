unit DLT.Ps2606a.ExtractorGuardControls;

/// <summary>Controls of the native extractor version guard (ExtractorGuardRun of DLT.T4fs1.ExtractorVersionGuard): every arm of its baseline verdict on a scratch copy of src\ -- unchanged, changed without a bump, changed with a bump, a DEFER-UNTIL line that holds, has expired, covers another hash or has a bad date, and the malformed baselines.</summary>
/// <remarks>The runner had these arms but nothing ran them; the DEFER-UNTIL arm of the first twin refused every date. One scratch copy: the surface edit is one code token appended to the parser unit, the bump rewrites DRAGLINT_EXTRACTOR_VERSION in the copy, everything else is a different baseline file. The real tree is never written. Category ps2606a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Baseline verdict arms of the extractor version guard.</summary>
  [TestFixture]  // dl:ok middle-man@7cd6 -- REVIEWED 2026-12-24 PS26-06A: DUnitX fixture shape: DUnitX calls the methods by RTTI, the recorder holds the verdicts
  [Category('ps2606a')]
  TDLPs2606aExtractorGuardControlsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every arm once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per arm.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ExtractorControlCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  DLT.T4fs1.ExtractorVersionGuard;

const
  ID_CLEAN = 'control: the untouched copy passes';
  ID_EDIT = 'a surface edit without a bump is red and names the constant';
  ID_BUMP = 'the same edit with a bumped version passes';
  ID_DEFER = 'a DEFER-UNTIL line for the current hash with a future date passes';
  ID_TODAY = 'a DEFER-UNTIL line still holds on its own date';
  ID_EXPIRED = 'a DEFER-UNTIL line past its date is red';
  ID_OTHER = 'a DEFER-UNTIL line for another hash is red';
  ID_DATE = 'a DEFER-UNTIL line with an impossible date is red';
  ID_TWO = 'two active baseline lines are red';
  ID_TWODEFER = 'two DEFER-UNTIL lines are red';
  ID_NONE = 'a missing baseline is red';
  BASELINE = 'tests\extractor-version.baseline';
  PARSER = 'src\parser\DRagLint.Parser.Delphi13.pas';
  MODEL = 'src\core\DRagLint.Core.Model.pas';
  STALE_TEXT = 'DRAGLINT_EXTRACTOR_VERSION did NOT';
  LF = #10;

procedure TDLPs2606aExtractorGuardControlsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2606a-extr');
  try
    var Root: string:= Fx.P('w');
    ExtractorGuardStage(Root);
    var Bl: string:= TPath.Combine(Root, BASELINE);
    var V, H0, H1, Failed: string;
    TFile.WriteAllText(Bl, '0.0.0|0'#10, TEncoding.ASCII);
    ExtractorGuardRun(Root, V, H0, Failed);

    // Every run below judges one baseline text; the helper returns the red checks ('' = passes).
    var Judge: TFunc<string, string>:= function(pBaseline: string): string
      begin
        TFile.WriteAllText(Bl, pBaseline, TEncoding.ASCII);
        var Ver, Hash: string;
        ExtractorGuardRun(Root, Ver, Hash, Result);
      end;
    var Pinned: string:= V + '|' + H0 + LF;
    var R: string:= Judge(Pinned);
    FRec.Add(ID_CLEAN, (H0 <> '') and (R = ''), R);

    var P: string:= TPath.Combine(Root, PARSER);
    TFile.AppendAllText(P, 'X26Probe'#13#10, TEncoding.ASCII);
    R:= Judge(Pinned);
    FRec.Add(ID_EDIT, R.Contains(STALE_TEXT), R);
    ExtractorGuardRun(Root, V, H1, Failed);

    var Defer: TFunc<TDateTime, string, string>:= function(pDue: TDateTime; pHash: string): string
      begin
        Result:= 'DEFER-UNTIL|' + FormatDateTime('yyyy-mm-dd', pDue) + '|' + pHash + '|control' + LF;
      end;
    R:= Judge(Defer(IncMonth(Date), H1) + Pinned);
    FRec.Add(ID_DEFER, R = '', R);
    R:= Judge(Defer(Date, H1) + Pinned);
    FRec.Add(ID_TODAY, R = '', R);
    R:= Judge(Defer(IncDay(Date, -1), H1) + Pinned);
    FRec.Add(ID_EXPIRED, R.Contains(STALE_TEXT) and R.Contains('has EXPIRED'), R);
    R:= Judge(Defer(IncMonth(Date), H0) + Pinned);
    FRec.Add(ID_OTHER, R.Contains(STALE_TEXT) and R.Contains('does not cover the CURRENT'), R);
    R:= Judge('DEFER-UNTIL|2999-02-30|' + H1 + '|control' + LF + Pinned);
    FRec.Add(ID_DATE, R.Contains(STALE_TEXT) and R.Contains('not a valid yyyy-MM-dd'), R);
    R:= Judge(Defer(IncMonth(Date), H1) + Defer(IncMonth(Date), H1) + Pinned);
    FRec.Add(ID_TWODEFER, R.Contains('baseline carries at most ONE DEFER-UNTIL line'), R);
    R:= Judge(Pinned + Pinned);
    FRec.Add(ID_TWO, R.Contains('baseline carries exactly ONE active line'), R);
    TFile.Delete(Bl);
    ExtractorGuardRun(Root, V, H1, R);
    FRec.Add(ID_NONE, R.Contains('baseline carries exactly ONE active line'), R);

    var M: string:= TPath.Combine(Root, MODEL);
    var Text: string:= TFile.ReadAllText(M, TEncoding.ASCII);
    TFile.WriteAllText(M, Text.Replace('DRAGLINT_EXTRACTOR_VERSION = ''' + V + '''', 'DRAGLINT_EXTRACTOR_VERSION = ''999.0.0'''), TEncoding.ASCII);
    R:= Judge(Pinned);
    var Bumped, HashB: string;
    ExtractorGuardRun(Root, Bumped, HashB, Failed);
    FRec.Add(ID_BUMP, (R = '') and (Bumped = '999.0.0') and (HashB <> H0), Bumped + ' ' + R);
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2606aExtractorGuardControlsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2606aExtractorGuardControlsTest.T1ExtractorControlCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExtractorControlCheck', [ID_CLEAN, ID_EDIT, ID_BUMP, ID_DEFER, ID_TODAY, ID_EXPIRED, ID_OTHER, ID_DATE, ID_TWO, ID_TWODEFER, ID_NONE]);
  TDUnitX.RegisterTestFixture(TDLPs2606aExtractorGuardControlsTest);

end.