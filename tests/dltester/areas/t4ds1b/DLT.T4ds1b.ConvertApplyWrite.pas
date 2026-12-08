unit DLT.T4ds1b.ConvertApplyWrite;

/// <summary>Twin of run_convert_apply.ps1, part 2 of 3 (PHASE 2 and 3): the REAL `--apply` write path converts all five surfaces in ONE run (retype, uses-add, .dfm re-emit with the moved-depth Style.Active.Font.Size and OnClick2, instance-scoped access rewrite with Other.Caption left alone, creator retype with its TODO), keeps the originals as .BCK1, writes recovery.txt and the leading convert-apply comment, stays ASCII / CRLF, makes .BCK2 on a re-run; `--apply --no-backup` converts and writes neither .BCK nor recovery.txt.</summary>
/// <remarks>1:1 with the runner's Check lines of phases 2 and 3. The runner's Assert-AsciiCrlf checks carry the same text in both phases; here they are prefixed `phase2:` / `phase3:` so every id is unique. Part 1 is DLT.T4ds1b.ConvertApplyDry, part 3 DLT.T4ds1b.ConvertApplyRemainders. Category t4ds1b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply.ps1 twin, part 2 (write path, backups, no-backup).</summary>
  [TestFixture]
  [Category('t4ds1b')]
  TDLT4ds1bConvertApplyWriteTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pId: string; pOk: Boolean; const pDetail: string = '');
    procedure AsciiCrlf(const pPrefix, pPath: string);
  public
    /// <summary>Runs phases 2 and 3 once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ConvertApplyWriteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4ds1b.ConvertApplyKit;

procedure TDLT4ds1bConvertApplyWriteTest.Chk(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

procedure TDLT4ds1bConvertApplyWriteTest.AsciiCrlf(const pPrefix, pPath: string);
begin
  var BareLf, NonAscii: Integer;
  AsciiCrlfCounts(pPath, BareLf, NonAscii);
  var Leaf: string:= TPath.GetFileName(pPath);
  Chk(pPrefix + ' ' + Leaf + ': CRLF (0 bare LF)', BareLf = 0, Format('bareLf=%d', [BareLf]));
  Chk(pPrefix + ' ' + Leaf + ': ASCII (0 non-ascii bytes)', NonAscii = 0, Format('nonAscii=%d', [NonAscii]));
end;

procedure TDLT4ds1bConvertApplyWriteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1bcawrite');
  var E: TCAEnv:= TCAEnv.Create(Fx);
  try
    var Phase2: string:= Fx.P('phase2-apply');
    var Phase3: string:= Fx.P('phase3-nosafety');
    E.NewFixture('phase2-apply');
    E.NewFixture('phase3-nosafety');
    var RulesPath: string:= E.Book('rules.txt', 'rules-main');
    E.IndexAll;

    // ===== PHASE 2: convert-apply --apply -- the real write path =====
    var P2Pas: string:= TPath.Combine(Phase2, 'MyForm.pas');
    var P2Dfm: string:= TPath.Combine(Phase2, 'MyForm.dfm');
    var P2PasOrig: TBytes:= TFile.ReadAllBytes(P2Pas);
    var P2DfmOrig: TBytes:= TFile.ReadAllBytes(P2Dfm);
    var A1: TCARun:= E.Apply(Phase2, 'MyForm.pas', RulesPath, ['--apply'], True);
    Chk('--apply (1st run) exits 0', A1.Code = 0, Format('exit=%d', [A1.Code]));
    var PasText: string:= TFile.ReadAllText(P2Pas, TEncoding.ASCII);
    var DfmText: string:= TFile.ReadAllText(P2Dfm, TEncoding.ASCII);
    Chk('MyForm.pas converted: Edit1: TNewEdit', Mt(PasText, 'Edit1\s*:\s*TNewEdit'), 'text=' + PasText);
    Chk('MyForm.pas converted: uses NewEditUnit', Mt(PasText, 'NewEditUnit'), 'text=' + PasText);
    Chk('MyForm.dfm converted: object Edit1: TNewEdit', Mt(DfmText, 'object Edit1:\s*TNewEdit'), 'text=' + DfmText);
    Chk('MyForm.pas converted: creator site TNewEdit.Create', Mt(PasText, TRegEx.Escape('TNewEdit.Create(Self)')), 'text=' + PasText);
    Chk('MyForm.pas converted: creator site carries TODO marker', Mt(PasText, TRegEx.Escape('TODO') + '.*verify creator for TNewEdit'), 'text=' + PasText);
    Chk('MyForm.pas converted: Edit1.Caption write -> Edit1.Text', Mt(PasText, TRegEx.Escape('Edit1.Text := ''x''')), 'text=' + PasText);
    Chk('MyForm.pas converted: Edit1.Caption read -> Edit1.Text', Mt(PasText, TRegEx.Escape('y := Edit1.Text;')), 'text=' + PasText);
    Chk('MyForm.pas converted: Other.Caption UNCHANGED (not a converted instance)', Mt(PasText, TRegEx.Escape('Other.Caption := ''z''')), 'text=' + PasText);
    Chk('MyForm.pas converted: no stray Other.Text (Other must not be rewritten)', not Mt(PasText, TRegEx.Escape('Other.Text')), 'text=' + PasText);
    Chk('MyForm.dfm converted: Text = ''Hi''', Mt(DfmText, 'Text\s*=\s*''Hi'''), 'text=' + DfmText);
    Chk('MyForm.dfm converted: moved-depth path is DOTTED and loadable', Mt(DfmText, 'Style\.Active\.Font\.Size\s*=\s*12'), 'text=' + DfmText);
    Chk('MyForm.dfm converted: NO classless object header was written', not Mt(DfmText, '(?m)^[ \t]*object[ \t]+[A-Za-z_]\w*[ \t]*\r?$'), 'text=' + DfmText);
    Chk('MyForm.dfm converted: DISCRIMINATION real component header still CLASSED', Mt(DfmText, 'object Edit1: TNewEdit'), 'text=' + DfmText);
    Chk('MyForm.dfm converted: moved-depth Size = 12 preserved', Mt(DfmText, 'Size\s*=\s*12'), 'text=' + DfmText);
    Chk('MyForm.dfm converted: event OnClick2 = MyForm1Click', Mt(DfmText, 'OnClick2\s*=\s*MyForm1Click'), 'text=' + DfmText);
    Chk('MyForm.dfm converted: old event name OnClick gone (only OnClick2 remains)', not Mt(DfmText, '(?<!2)OnClick\s*='), 'text=' + DfmText);
    var ClassNameHit: string:= '';
    for var L: string in TRegEx.Split(PasText, '\r\n') do
      if Mt(L, 'ClassName') and Mt(L, 'TODO.*verify creator') then
        ClassNameHit:= L;
    Chk('on-disk: ClassName line has no verify-creator TODO', ClassNameHit = '', 'line=' + ClassNameHit);
    var PasBck1: string:= P2Pas + '.BCK1';
    var DfmBck1: string:= P2Dfm + '.BCK1';
    Chk('MyForm.pas.BCK1 exists', TFile.Exists(PasBck1));
    Chk('MyForm.dfm.BCK1 exists', TFile.Exists(DfmBck1));
    if TFile.Exists(PasBck1) then
      Chk('MyForm.pas.BCK1 == original bytes', SameAsFile(P2PasOrig, PasBck1), Format('orig=%dB', [Length(P2PasOrig)]));
    if TFile.Exists(DfmBck1) then
      Chk('MyForm.dfm.BCK1 == original bytes', SameAsFile(P2DfmOrig, DfmBck1), Format('orig=%dB', [Length(P2DfmOrig)]));
    var RecoveryPath: string:= TPath.Combine(Phase2, 'recovery.txt');
    Chk('recovery.txt exists', TFile.Exists(RecoveryPath));
    if TFile.Exists(RecoveryPath) then
    begin
      var Rec: string:= TFile.ReadAllText(RecoveryPath, TEncoding.ASCII);
      Chk('recovery.txt has a [...] convert-apply --rules line', Mt(Rec, '\[[^\]]+\]\s+convert-apply\s+--rules'), 'rec=' + Rec);
      Chk('recovery.txt names rules.txt', Mt(Rec, TRegEx.Escape('rules.txt')), 'rec=' + Rec);
      Chk('recovery.txt maps MyForm.pas -> MyForm.pas.BCK1', Mt(Rec, TRegEx.Escape('MyForm.pas -> ') + '.*BCK1'), 'rec=' + Rec);
      Chk('recovery.txt maps MyForm.dfm -> MyForm.dfm.BCK1', Mt(Rec, TRegEx.Escape('MyForm.dfm -> ') + '.*BCK1'), 'rec=' + Rec);
    end;
    var Head: TArray<string>:= TFile.ReadAllLines(P2Pas, TEncoding.ASCII);
    var Line0: string:= (if Length(Head) > 0 then Head[0] else '');
    var Line1: string:= (if Length(Head) > 1 then Head[1] else '');
    Chk('MyForm.pas starts with the convert-apply comment', Mt(Line0, '^// drag-lint convert-apply'), 'line0=' + Line0);
    Chk('MyForm.pas comment line 2 names backup + rules', Mt(Line1, 'backup:.*BCK1.*rules:'), 'line1=' + Line1);
    AsciiCrlf('phase2:', P2Pas);
    AsciiCrlf('phase2:', P2Dfm);

    // Re-running --apply produces .BCK2 (next-free n; .BCK1 untouched): restore the ORIGINAL fixture, reindex, run again.
    var PasBck1Before: TBytes:= TFile.ReadAllBytes(PasBck1);
    Fx.Put('phase2-apply\MyForm.pas', E.Fix('MyForm.pas'));
    Fx.Put('phase2-apply\MyForm.dfm', E.Fix('MyForm.dfm'));
    var Re: TCARun:= E.IndexDir(Phase2);
    Chk('reindex phase2 before re-run exits 0', Re.Code = 0, Format('exit=%d; %s', [Re.Code, Re.Raw]));
    var A2: TCARun:= E.Apply(Phase2, 'MyForm.pas', RulesPath, ['--apply'], True);
    Chk('--apply (2nd run) exits 0', A2.Code = 0, Format('exit=%d', [A2.Code]));
    Chk('.BCK2 created on re-run', TFile.Exists(P2Pas + '.BCK2'));
    Chk('.dfm.BCK2 created on re-run', TFile.Exists(P2Dfm + '.BCK2'));
    Chk('.BCK1 untouched by re-run', SameAsFile(PasBck1Before, PasBck1));

    // ===== PHASE 3: convert-apply --apply --no-backup -- converts, writes NO .BCK / recovery.txt =====
    var P3Pas: string:= TPath.Combine(Phase3, 'MyForm.pas');
    var P3Dfm: string:= TPath.Combine(Phase3, 'MyForm.dfm');
    var A3: TCARun:= E.Apply(Phase3, 'MyForm.pas', RulesPath, ['--apply', '--no-backup'], True);  // dl:ok duplicate-code@da7b -- REVIEWED 2026-12-06 DTEST4D: the runner repeats the same check shape once per phase; each Chk keeps the runner line it transcribes
    Chk('--apply --no-backup exits 0', A3.Code = 0, Format('exit=%d', [A3.Code]));
    var P3PasText: string:= TFile.ReadAllText(P3Pas, TEncoding.ASCII);
    var P3DfmText: string:= TFile.ReadAllText(P3Dfm, TEncoding.ASCII);
    Chk('no-backup: MyForm.pas still converted (Edit1: TNewEdit)', Mt(P3PasText, 'Edit1\s*:\s*TNewEdit'), 'text=' + P3PasText);
    Chk('no-backup: MyForm.dfm still converted (object Edit1: TNewEdit)', Mt(P3DfmText, 'object Edit1:\s*TNewEdit'), 'text=' + P3DfmText);
    Chk('no-backup: no MyForm.pas.BCK1', not TFile.Exists(P3Pas + '.BCK1'));
    Chk('no-backup: no MyForm.dfm.BCK1', not TFile.Exists(P3Dfm + '.BCK1'));
    Chk('no-backup: no recovery.txt', not TFile.Exists(TPath.Combine(Phase3, 'recovery.txt')));
    AsciiCrlf('phase3:', P3Pas);
    AsciiCrlf('phase3:', P3Dfm);
  finally
    E.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds1bConvertApplyWriteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1bConvertApplyWriteTest.T1ConvertApplyWriteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  // IDS-BEGIN (generated from the Chk calls of this unit; 48 ids)
  TC4Registry.Add('T1ConvertApplyWriteCheck', [
    '--apply (1st run) exits 0',
    'MyForm.pas converted: Edit1: TNewEdit',
    'MyForm.pas converted: uses NewEditUnit',
    'MyForm.dfm converted: object Edit1: TNewEdit',
    'MyForm.pas converted: creator site TNewEdit.Create',
    'MyForm.pas converted: creator site carries TODO marker',
    'MyForm.pas converted: Edit1.Caption write -> Edit1.Text',
    'MyForm.pas converted: Edit1.Caption read -> Edit1.Text',
    'MyForm.pas converted: Other.Caption UNCHANGED (not a converted instance)',
    'MyForm.pas converted: no stray Other.Text (Other must not be rewritten)',
    'MyForm.dfm converted: Text = ''Hi''',
    'MyForm.dfm converted: moved-depth path is DOTTED and loadable',
    'MyForm.dfm converted: NO classless object header was written',
    'MyForm.dfm converted: DISCRIMINATION real component header still CLASSED',
    'MyForm.dfm converted: moved-depth Size = 12 preserved',
    'MyForm.dfm converted: event OnClick2 = MyForm1Click',
    'MyForm.dfm converted: old event name OnClick gone (only OnClick2 remains)',
    'on-disk: ClassName line has no verify-creator TODO',
    'MyForm.pas.BCK1 exists',
    'MyForm.dfm.BCK1 exists',
    'MyForm.pas.BCK1 == original bytes',
    'MyForm.dfm.BCK1 == original bytes',
    'recovery.txt exists',
    'recovery.txt has a [...] convert-apply --rules line',
    'recovery.txt names rules.txt',
    'recovery.txt maps MyForm.pas -> MyForm.pas.BCK1',
    'recovery.txt maps MyForm.dfm -> MyForm.dfm.BCK1',
    'MyForm.pas starts with the convert-apply comment',
    'MyForm.pas comment line 2 names backup + rules',
    'phase2: MyForm.pas: CRLF (0 bare LF)',
    'phase2: MyForm.pas: ASCII (0 non-ascii bytes)',
    'phase2: MyForm.dfm: CRLF (0 bare LF)',
    'phase2: MyForm.dfm: ASCII (0 non-ascii bytes)',
    'reindex phase2 before re-run exits 0',
    '--apply (2nd run) exits 0',
    '.BCK2 created on re-run',
    '.dfm.BCK2 created on re-run',
    '.BCK1 untouched by re-run',
    '--apply --no-backup exits 0',
    'no-backup: MyForm.pas still converted (Edit1: TNewEdit)',
    'no-backup: MyForm.dfm still converted (object Edit1: TNewEdit)',
    'no-backup: no MyForm.pas.BCK1',
    'no-backup: no MyForm.dfm.BCK1',
    'no-backup: no recovery.txt',
    'phase3: MyForm.pas: CRLF (0 bare LF)',
    'phase3: MyForm.pas: ASCII (0 non-ascii bytes)',
    'phase3: MyForm.dfm: CRLF (0 bare LF)',
    'phase3: MyForm.dfm: ASCII (0 non-ascii bytes)'
  ]);
  // IDS-END
  TDUnitX.RegisterTestFixture(TDLT4ds1bConvertApplyWriteTest);

end.
