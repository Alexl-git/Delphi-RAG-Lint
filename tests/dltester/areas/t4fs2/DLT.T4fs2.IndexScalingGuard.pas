unit DLT.T4fs2.IndexScalingGuard;

/// <summary>Twin of run_index_scaling_guard.ps1 (X-23): indexing ONE file scales near-linearly with its size. One unit of N lines
/// `X := X + i; // step` (one routine body, every line a literal and a link in one comment-merge chain) is indexed at N = 20000 and
/// N = 40000 with DRAGLINT_PROFILE=1; both runs exit 0, write a DB and print a parseable profile (instrument control), the doc-scan
/// phase ratio 40k/20k is at most 4.0 (or the 40k doc-scan is under 0.5 s) and the TOTAL ratio is at most 3.0.</summary>
/// <remarks>3 tests, 1:1 with the runner's Check lines. Timing-based by design (generous bounds, as the runner); every index is a spawned
/// engine on a scratch DB in a TC4Fx folder. DRAGLINT_PROFILE is set only around the two child runs. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_scaling_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2IndexScalingGuardTest = class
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
    procedure T1IndexScalingGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  System.Math,
  Winapi.Windows,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  SMALL_LINES = 20000;
  LARGE_LINES = 40000;
  DOC_RATIO_MAX = 4.0;
  DOC_FLOOR_SEC = 0.5;
  TOTAL_RATIO_MAX = 3.0;
  ID_INSTR = 'both runs exit 0, write a DB and print a profile (instrument control)';
  ID_DOC = 'doc-scan near-linear: ratio <= 4 or 40k under 0.5 s';
  ID_TOTAL = 'TOTAL near-linear: ratio <= 3';

type
  /// <summary>One measured index run.</summary>
  TMeasure = record
    Exit: Integer;
    DbOk: Boolean;
    DocScan: Double;
    Total: Double;
    HasDoc: Boolean;
    HasTotal: Boolean;
  end;

function Measure(pFx: TC4Fx; pLines: Integer): TMeasure;
begin
  var Dir: string:= pFx.P('u' + IntToStr(pLines));
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit uBig;'#13#10#13#10'interface'#13#10#13#10'procedure Big;'#13#10#13#10'implementation'#13#10#13#10'procedure Big;'#13#10'var'#13#10'  X: Integer;'#13#10'begin'#13#10'  X := 0;'#13#10);
    for var I: Integer:= 0 to pLines - 1 do
      Sb.Append('  X := X + ').Append(I).Append('; // step'#13#10);
    Sb.Append('end;'#13#10#13#10'end.'#13#10);
    TDirectory.CreateDirectory(Dir);
    TFile.WriteAllText(TPath.Combine(Dir, 'uBig.pas'), Sb.ToString, TEncoding.ASCII);
  finally
    Sb.Free;
  end;
  var Db: string:= TT4fDb.Guard(pFx.P('u' + IntToStr(pLines) + '.sqlite'));
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  var R: TDLProcResult;
  try
    R:= TS2.Go(pFx, ['index', Dir, '--db', Db]);
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
  Result:= Default(TMeasure);
  Result.Exit:= R.ExitCode;
  Result.DbOk:= FileExists(Db) and (TFile.GetSize(Db) > 0);
  for var L: string in R.Both.Replace(#13#10, #10).Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^\s+(\S+)\s+([\d.]+) s$');
    if M.Success then
    begin
      var V: Double:= StrToFloat(M.Groups[2].Value, TFormatSettings.Invariant);
      if M.Groups[1].Value = 'doc-scan' then
      begin
        Result.DocScan:= V;
        Result.HasDoc:= True;
      end;
      if M.Groups[1].Value = 'TOTAL' then
      begin
        Result.Total:= V;
        Result.HasTotal:= True;
      end;
    end;
  end;
end;

procedure TDLT4fs2IndexScalingGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2scal');
  try
    var Small: TMeasure:= Measure(Fx, SMALL_LINES);
    var Large: TMeasure:= Measure(Fx, LARGE_LINES);
    var InstrOk: Boolean:= (Small.Exit = 0) and (Large.Exit = 0) and Small.DbOk and Large.DbOk and Small.HasTotal and Large.HasTotal and
      Small.HasDoc and Large.HasDoc and (Small.Total > 0) and (Large.Total > 0);
    FRec.Add(ID_INSTR, InstrOk, Format('exit=%d/%d', [Small.Exit, Large.Exit]));
    if not InstrOk then
      Exit;
    var DocRatio: Double:= (if Small.DocScan > 0 then Large.DocScan / Small.DocScan else MaxDouble);
    FRec.Add(ID_DOC, (Large.DocScan < DOC_FLOOR_SEC) or (DocRatio <= DOC_RATIO_MAX), Format('ratio=%.2f 40k=%.2f s', [DocRatio, Large.DocScan], TFormatSettings.Invariant));
    var TotRatio: Double:= Large.Total / Small.Total;
    FRec.Add(ID_TOTAL, TotRatio <= TOTAL_RATIO_MAX, Format('ratio=%.2f', [TotRatio], TFormatSettings.Invariant));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2IndexScalingGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2IndexScalingGuardTest.T1IndexScalingGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1IndexScalingGuardCheck', [ID_INSTR, ID_DOC, ID_TOTAL]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2IndexScalingGuardTest);

end.
