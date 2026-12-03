unit DLT.T2c4.StaleDfm;

/// <summary>`convert-apply` refuses to splice a re-emitted object over .dfm lines that no longer hold the instance:
/// a line added above or inside the block, a block that lost lines, a .dfm cut short, and a btn1/btn10 prefix
/// confusion are all refused with byte-identical files; a fresh index still converts.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_stale_dfm.ps1 (28 checks -> 28 tests, same expectations; each
/// fixture gets its own folder and --db under one scratch folder). The runs happen once, in order, in the fixture
/// set-up. Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_stale_dfm.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4StaleDfmTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    function NewFixture(const pSub, pPas, pDfm: string): string;
    function Run(const pDir: string; const pExtra: array of string): TC4Res;
    function Hashes(const pDir: string): string;
    procedure CheckRefusal(const pTag, pDir, pWhy: string; const pOnly: array of string);
  public
    /// <summary>Builds every fixture and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure StaleDfmCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T2a1;

const
  LIB_SRC = 'unit LibAB;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TSrcA = class(TPersistent)'#10'  private'#10'    FCaption: string;'#10 +
    '    FHint: string;'#10'    FTag: Integer;'#10'  published'#10'    property Caption: string read FCaption write FCaption;'#10 +
    '    property Hint: string read FHint write FHint;'#10'    property Tag: Integer read FTag write FTag;'#10'  end;'#10#10 +
    '  TDstB = class(TPersistent)'#10'  private'#10'    FCaption: string;'#10'    FHint: string;'#10'    FTag: Integer;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'    property Hint: string read FHint write FHint;'#10 +
    '    property Tag: Integer read FTag write FTag;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  FRM_PAS = 'unit Frm;'#10#10'interface'#10#10'uses'#10'  Classes, Forms, LibAB;'#10#10'type'#10'  TFrm = class(TForm)'#10'    btn1: TSrcA;'#10'  end;'#10#10 +
    'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10;
  FRM_DFM = 'object Frm: TFrm'#10'  object btn1: TSrcA'#10'    Caption = ''Hi'''#10'  end'#10'end'#10;
  RULES = '#convert LibAB.TSrcA -> LibAB.TDstB, LibAB'#10'#link Caption <- Caption'#10;
  REASON = 'btn1: index is stale for this .dfm -- reindex';

function TDLT2c4StaleDfmTest.NewFixture(const pSub, pPas, pDfm: string): string;
begin
  Result:= FFx.P(pSub);
  FFx.Put(pSub + '\LibAB.pas', LIB_SRC);
  FFx.Put(pSub + '\Frm.pas', pPas);
  FFx.Put(pSub + '\Frm.dfm', pDfm);
  FFx.Put(pSub + '\b.rules', RULES);
  var R: TC4Res:= FFx.Index(Result, TPath.Combine(Result, 'fx.sqlite'));
  FRec.Add('V' + pSub, (R.Code = 0) and TFile.Exists(TPath.Combine(Result, 'fx.sqlite')), R.Out);
end;

function TDLT2c4StaleDfmTest.Run(const pDir: string; const pExtra: array of string): TC4Res;
begin
  Result:= FFx.Apply(TPath.Combine(pDir, 'Frm.pas'), TPath.Combine(pDir, 'b.rules'), pExtra, TPath.Combine(pDir, 'fx.sqlite'));
end;

function TDLT2c4StaleDfmTest.Hashes(const pDir: string): string;
begin
  Result:= TT2a1.HashOf(TPath.Combine(pDir, 'Frm.pas')) + TT2a1.HashOf(TPath.Combine(pDir, 'Frm.dfm'));
end;

procedure TDLT2c4StaleDfmTest.CheckRefusal(const pTag, pDir, pWhy: string; const pOnly: array of string);
begin
  // 1.31.7 (B-18): an edited .dfm fails the TARGET freshness check first, so --apply is refused with
  // "index is stale for <Frm.dfm> ... -- reindex"; the dry run still plans and is refused by the span check.
  var ApplyWhy: string:= 'index is stale for ' + TRegEx.Escape(TPath.Combine(pDir, 'Frm.dfm')) + ' .* -- reindex';
  var H: string:= Hashes(pDir);
  var A1: TArray<string>:= ['--apply', '--no-backup'];
  var A2: TArray<string>:= ['--apply', '--no-backup', '--format', 'json'];
  var A4: TArray<string>:= ['--format', 'json'];
  for var O: string in pOnly do
  begin
    A1:= A1 + [O];
    A2:= A2 + [O];
    A4:= A4 + [O];
  end;
  var R: TC4Res:= Run(pDir, A1);
  var Refused: Integer:= 0;
  for var L: string in R.Out.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, '^REFUSED: ') then
      Inc(Refused);
  FRec.Add(pTag + '1', (R.Code = 1) and (Refused = 1) and C4Rx(R.Out, '(?m)^REFUSED: ' + ApplyWhy + '\r?$') and not C4Rx(R.Out, '(?m)^ERROR:'), R.Out);
  R:= Run(pDir, A2);
  FRec.Add(pTag + '2', (R.Code = 1) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'false') and (TT2a1.PathStr(R.J, 'refused') = 'true') and
    C4Rx(TT2a1.PathStr(R.J, 'reason'), '^' + ApplyWhy + '$'), R.Out);
  FRec.Add(pTag + '3', Hashes(pDir) = H);
  R:= Run(pDir, A4);
  FRec.Add(pTag + '4', (R.Code = 1) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'refused') = 'true') and SameText(TT2a1.PathStr(R.J, 'reason'), pWhy), R.Out);
end;

procedure TDLT2c4StaleDfmTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2c4staledfm');
  // ---- S: a line added ABOVE the instance after indexing
  var D: string:= NewFixture('s', FRM_PAS, FRM_DFM);
  var Dfm: string:= TPath.Combine(D, 'Frm.dfm');
  TFile.WriteAllText(Dfm, TFile.ReadAllText(Dfm).Replace('object Frm: TFrm'#13#10, 'object Frm: TFrm'#13#10'  Left = 1'#13#10), TEncoding.ASCII);
  CheckRefusal('S', D, REASON, []);
  // ---- N: a line added INSIDE the instance block
  D:= NewFixture('n', FRM_PAS, FRM_DFM);
  Dfm:= TPath.Combine(D, 'Frm.dfm');
  TFile.WriteAllText(Dfm, TFile.ReadAllText(Dfm).Replace('  object btn1: TSrcA'#13#10, '  object btn1: TSrcA'#13#10'    Tag = 1'#13#10), TEncoding.ASCII);
  CheckRefusal('N', D, REASON, []);
  // ---- F: control -- fresh index still converts
  D:= NewFixture('f', FRM_PAS, FRM_DFM);
  var R: TC4Res:= Run(D, ['--apply', '--no-backup', '--format', 'json']);
  FRec.Add('F1', (R.Code = 0) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'true') and (TT2a1.PathStr(R.J, 'refused') = 'false') and (C4Len(R.J, 'converted') = 1), R.Out);
  FRec.Add('F2', C4Rx(TFile.ReadAllText(TPath.Combine(D, 'Frm.dfm')), 'TDstB'));
  // ---- L: a block that LOST lines, its recorded end now on the sibling's end
  var PasAB: string:= 'unit Frm;'#10#10'interface'#10#10'uses'#10'  Classes, Forms, LibAB;'#10#10'type'#10'  TFrm = class(TForm)'#10'    btnA: TSrcA;'#10'    btnB: TDstB;'#10'  end;'#10#10 +
    'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10;
  var DfmAB: string:= 'object Frm: TFrm'#10'  object btnA: TSrcA'#10'    Caption = ''A'''#10'    Hint = ''h'''#10'    Tag = 1'#10'  end'#10'  object btnB: TDstB'#10 +
    '    Caption = ''B'''#10'  end'#10'end'#10;
  D:= NewFixture('l', PasAB, DfmAB);
  Dfm:= TPath.Combine(D, 'Frm.dfm');
  TFile.WriteAllText(Dfm, TFile.ReadAllText(Dfm).Replace('    Caption = ''A'''#13#10'    Hint = ''h'''#13#10'    Tag = 1'#13#10, ''), TEncoding.ASCII);
  CheckRefusal('L', D, 'btnA: index is stale for this .dfm -- reindex', []);
  FRec.Add('L5', C4Rx(TFile.ReadAllText(Dfm), '(?m)^  object btnB: TDstB\r?$'));
  // ---- T: the .dfm cut short after indexing (span past end of file)
  D:= NewFixture('t', FRM_PAS, FRM_DFM);
  TFile.WriteAllText(TPath.Combine(D, 'Frm.dfm'), 'object Frm: TFrm'#13#10'  object btn1: TSrcA'#13#10, TEncoding.ASCII);
  CheckRefusal('T', D, REASON, []);
  // ---- B: btn1 vs btn10 -- the name match is exact, not a prefix
  var Pas110: string:= 'unit Frm;'#10#10'interface'#10#10'uses'#10'  Classes, Forms, LibAB;'#10#10'type'#10'  TFrm = class(TForm)'#10'    btn1: TSrcA;'#10'    btn10: TSrcA;'#10'  end;'#10#10 +
    'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10;
  var Dfm110: string:= 'object Frm: TFrm'#10'  object btn1: TSrcA'#10'    Caption = ''One'''#10'  end'#10'  object btn10: TSrcA'#10'    Caption = ''Ten'''#10'  end'#10'end'#10;
  var Swapped: string:= 'object Frm: TFrm'#10'  object btn10: TSrcA'#10'    Caption = ''Ten'''#10'  end'#10'  object btn1: TSrcA'#10'    Caption = ''One'''#10'  end'#10'end'#10;
  D:= NewFixture('b', Pas110, Dfm110);
  FFx.Put('b\Frm.dfm', Swapped);
  CheckRefusal('B', D, REASON, ['--only', 'btn1']);
end;

procedure TDLT2c4StaleDfmTest.TearDownFixture;
begin
  FFx.Free;
  FRec.Free;
end;

procedure TDLT2c4StaleDfmTest.StaleDfmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('StaleDfmCheck', ['Vs', 'S1', 'S2', 'S3', 'S4', 'Vn', 'N1', 'N2', 'N3', 'N4', 'Vf', 'F1', 'F2', 'Vl', 'L1', 'L2', 'L3', 'L4', 'L5',
    'Vt', 'T1', 'T2', 'T3', 'T4', 'Vb', 'B1', 'B2', 'B3', 'B4']);
  TDUnitX.RegisterTestFixture(TDLT2c4StaleDfmTest);

end.
