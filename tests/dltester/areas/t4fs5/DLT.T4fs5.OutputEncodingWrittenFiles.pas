unit DLT.T4fs5.OutputEncodingWrittenFiles;

/// <summary>Twin of run_output_encoding_written_files.ps1 (E-OUTENC-WRITTEN-FILES): the files a verb WRITES checked against --output-encoding, beyond DLT.T4fs5.OutputEncoding (query / lint --output): the lint-all report by --output and at its default path under TEMP, and sql --output, text and --json, on a fixture directory whose name carries U+00E9, U+0434 and U+1F600.</summary>
/// <remarks>22 checks as the runner (1:1, same order, same ids): ascii default = 7-bit with the path as \uXXXX, utf8 = raw UTF-8 without BOM, utf16 = the exact UTF-16LE path, plus the positive control that a file without the path does not hold the raw bytes. The files are read as BYTES. The default-report arm points TEMP / TMP of this process at the scratch folder while the engine runs (children inherit it) and restores them. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_output_encoding_written_files.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5OutputEncodingWrittenFilesTest = class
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
    procedure T1OutputEncodingWrittenFilesCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs5.RawProc;

const
  EncSrc = 'unit EncUnit;'#13#10#13#10'interface'#13#10#13#10'procedure Noisy;'#13#10#13#10'implementation'#13#10#13#10'procedure Noisy;'#13#10'var'#13#10'  Unused: Integer;'#13#10'begin'#13#10'  WriteLn(''hello'');'#13#10'end;'#13#10#13#10'end.'#13#10;
  Bs = '\';
  CpAcute = $E9;
  CpCyril = $434;
  Smile: string = #$D83D#$DE00;
  ShowLen = 300;
  PathSql = 'select path from files limit 1';

function IsBom(const pB: TBytes): Boolean;
begin
  var Pre: TBytes:= TEncoding.UTF8.GetPreamble;
  Result:= (Length(pB) >= Length(Pre)) and CompareMem(@pB[0], @Pre[0], Length(Pre));
end;

procedure TDLT4fs5OutputEncodingWrittenFilesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-outenc-files');
  try
    var Work: string:= Fx.Work;
    var Eng: string:= TT3.Exe;
    var Odd: string:= Char(CpAcute) + Char(CpCyril) + Smile;
    var Fixture: string:= TPath.Combine(Work, 'fx_' + Odd);
    TDirectory.CreateDirectory(Fixture);
    TFile.WriteAllText(TPath.Combine(Fixture, 'EncUnit.pas'), EncSrc, TEncoding.ASCII);
    var Db: string:= TT4fDb.Guard(TPath.Combine(Work, 'enc.sqlite'));
    TT4Raw.Run(Eng, ['index', Fixture, '--db', Db], Work);
    FRec.Add('fixture indexed', TFile.Exists(Db));

    var Esc: string:= Bs + 'u00e9' + Bs + 'u0434' + Bs + 'ud83d' + Bs + 'ude00';
    var Esc2: string:= Bs + Bs + 'u00e9';
    var Utf8Odd: TBytes:= TEncoding.UTF8.GetBytes(Odd);
    var U16Odd: TBytes:= TEncoding.Unicode.GetBytes(Odd);

    var Names: TArray<string>:= ['lint-all --output', 'lint-all --json --output', 'sql --output', 'sql --json --output'];
    var Bases: TArray<TArray<string>>:= [['lint-all', '--db', Db], ['lint-all', '--db', Db, '--json'], ['sql', '--db', Db, '--query', PathSql],
      ['sql', '--db', Db, '--query', PathSql, '--json']];
    for var I: Integer:= 0 to High(Names) do
    begin
      var FA: string:= TPath.Combine(Work, 's' + IntToStr(I + 1) + '-a.txt');
      var FU: string:= TPath.Combine(Work, 's' + IntToStr(I + 1) + '-u.txt');
      var FW: string:= TPath.Combine(Work, 's' + IntToStr(I + 1) + '-w.txt');
      TT4Raw.Run(Eng, Bases[I] + ['--output', FA], Work);
      TT4Raw.Run(Eng, Bases[I] + ['--output', FU, '--output-encoding', 'utf8'], Work);
      TT4Raw.Run(Eng, Bases[I] + ['--output', FW, '--output-encoding', 'utf16'], Work);
      var BA: TBytes:= TFile.ReadAllBytes(FA);
      var BU: TBytes:= TFile.ReadAllBytes(FU);
      var BW: TBytes:= TFile.ReadAllBytes(FW);
      var TA: string:= TEncoding.ASCII.GetString(BA);
      FRec.Add(Names[I] + ' default: 7-bit', TT4Raw.HiCount(BA) = 0, IntToStr(TT4Raw.HiCount(BA)) + ' high byte(s)');
      FRec.Add(Names[I] + ' default: escapes the path', TA.Contains(Esc) or TA.Contains(Esc2), Copy(TA, 1, ShowLen));
      FRec.Add(Names[I] + ' utf8: raw UTF-8, no BOM', TT4Raw.HasBytes(BU, Utf8Odd) and not IsBom(BU));
      FRec.Add(Names[I] + ' utf16: raw UTF-16LE path', TT4Raw.HasBytes(BW, U16Odd));
    end;

    // lint-all default report path: <temp>\drag-lint\reports\<db base>\lint-report-<yyyymmdd>.txt, TEMP = the scratch
    var RepTmp: string:= TPath.Combine(Work, 'tmp');
    TDirectory.CreateDirectory(RepTmp);
    var SavedTemp: string:= GetEnvironmentVariable('TEMP');  // dl-hyg:ok saved to restore it, nothing is written there
    var SavedTmp: string:= GetEnvironmentVariable('TMP');  // dl-hyg:ok saved to restore it, nothing is written there
    SetEnvironmentVariable('TEMP', PChar(RepTmp));
    SetEnvironmentVariable('TMP', PChar(RepTmp));
    try
      var Rep: string:= TPath.Combine(RepTmp, 'drag-lint\reports\enc\lint-report-' + FormatDateTime('yyyymmdd', Now) + '.txt');
      TT4Raw.Run(Eng, ['lint-all', '--db', Db], Work);
      var Written: Boolean:= TFile.Exists(Rep);
      FRec.Add('default report written', Written);
      var B: TBytes:= nil;
      if Written then B:= TFile.ReadAllBytes(Rep);
      FRec.Add('default report, default encoding: 7-bit', Written and (TT4Raw.HiCount(B) = 0), IntToStr(TT4Raw.HiCount(B)) + ' high byte(s)');
      TT4Raw.Run(Eng, ['lint-all', '--db', Db, '--output-encoding', 'utf8'], Work);
      B:= if TFile.Exists(Rep) then TFile.ReadAllBytes(Rep) else nil;
      FRec.Add('default report, utf8: raw UTF-8, no BOM', TT4Raw.HasBytes(B, Utf8Odd) and not IsBom(B));
      TT4Raw.Run(Eng, ['lint-all', '--db', Db, '--output-encoding', 'utf16'], Work);
      B:= if TFile.Exists(Rep) then TFile.ReadAllBytes(Rep) else nil;
      FRec.Add('default report, utf16: raw UTF-16LE path', TT4Raw.HasBytes(B, U16Odd));
    finally
      SetEnvironmentVariable('TEMP', PChar(SavedTemp));
      SetEnvironmentVariable('TMP', PChar(SavedTmp));
    end;

    // positive control: a plain-ASCII file does not hold the raw bytes
    var FP: string:= TPath.Combine(Work, 'plain.txt');
    TT4Raw.Run(Eng, ['sql', '--db', Db, '--query', 'select ''plain ascii'' as v', '--output', FP, '--output-encoding', 'utf8'], Work);
    FRec.Add('a file without the path does not hold the raw bytes', not TT4Raw.HasBytes(TFile.ReadAllBytes(FP), Utf8Odd));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5OutputEncodingWrittenFilesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5OutputEncodingWrittenFilesTest.T1OutputEncodingWrittenFilesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OutputEncodingWrittenFilesCheck', ['fixture indexed',
    'lint-all --output default: 7-bit', 'lint-all --output default: escapes the path', 'lint-all --output utf8: raw UTF-8, no BOM', 'lint-all --output utf16: raw UTF-16LE path',
    'lint-all --json --output default: 7-bit', 'lint-all --json --output default: escapes the path', 'lint-all --json --output utf8: raw UTF-8, no BOM', 'lint-all --json --output utf16: raw UTF-16LE path',
    'sql --output default: 7-bit', 'sql --output default: escapes the path', 'sql --output utf8: raw UTF-8, no BOM', 'sql --output utf16: raw UTF-16LE path',
    'sql --json --output default: 7-bit', 'sql --json --output default: escapes the path', 'sql --json --output utf8: raw UTF-8, no BOM', 'sql --json --output utf16: raw UTF-16LE path',
    'default report written', 'default report, default encoding: 7-bit', 'default report, utf8: raw UTF-8, no BOM', 'default report, utf16: raw UTF-16LE path',
    'a file without the path does not hold the raw bytes']);
  TDUnitX.RegisterTestFixture(TDLT4fs5OutputEncodingWrittenFilesTest);

end.
