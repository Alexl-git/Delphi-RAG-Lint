unit DLT.T2c4.Multiblock;

/// <summary>`convert-apply` on a book with several #convert blocks: every block is validated against ITS OWN From/To trees
/// (a block-1-only path fails in block 2 on its own line), a free #mapping is checked against the block that applies it
/// (and not at all when no block does), unresolved types REFUSE the unit as an index gap, a shared To type is built once,
/// an inherited form object no longer refuses the unit, an unreadable rules file is an error (exit 2), and the freshness
/// guard covers EVERY block's types.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_multiblock.ps1 (42 checks -> 42 tests, same expectations; the fixture is
/// written fresh into a scratch folder and indexed once; the I9 lock is a share-exclusive TFileStream). The runs happen once,
/// in order, in the fixture set-up (the G and F arms edit units AFTER indexing, last). Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_multiblock.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4MultiblockTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    function Apply(const pRules: string; const pExtra: array of string): TC4Res;
    function ApplyTo(const pUnit, pRules: string; const pExtra: array of string): TC4Res;
    function ErrLines(const pText: string): TArray<string>;
  public
    /// <summary>Writes and indexes the fixture and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure MultiblockCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T2a1;

const
  LIB_AB = '''
    unit LibAB;

    interface

    uses
      Classes;

    type
      TSrcA = class(TPersistent)
      private
        FCaption: string;
        FDown: Boolean;
      published
        property Caption: string read FCaption write FCaption;
        property Down: Boolean read FDown write FDown;
      end;

      TDstB = class(TPersistent)
      private
        FCaption: string;
        FDown: Boolean;
      published
        property Caption: string read FCaption write FCaption;
        property Down: Boolean read FDown write FDown;
      end;

      TSrcE = class(TPersistent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

      TSrcF = class(TPersistent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

    implementation

    end.
    ''';
  LIB_CD = '''
    unit LibCD;

    interface

    uses
      Classes;

    type
      TCKind = (ckOne, ckTwo);
      TDMode = (dmFirst, dmOther);

      TSrcC = class(TPersistent)
      private
        FText: string;
        FKind: TCKind;
      published
        property Text: string read FText write FText;
        property Kind: TCKind read FKind write FKind;
      end;

      TDstD = class(TPersistent)
      private
        FTitle: string;
        FMode: TDMode;
      published
        property Title: string read FTitle write FTitle;
        property Mode: TDMode read FMode write FMode;
      end;

    implementation

    end.
    ''';
  MY_PAS = '''
    unit MyForm;

    interface

    uses
      Classes, LibAB, LibCD;

    type
      TMyForm = class(TForm)
        btn1: TSrcA;
        edt1: TSrcC;
        btn2: TSrcE;
      end;

    implementation

    {$R *.dfm}

    end.
    ''';
  MY_DFM = '''
    object MyForm: TMyForm
      object btn1: TSrcA
        Caption = 'Hi'
        Down = True
      end
      object edt1: TSrcC
        Text = 'T'
        Kind = ckOne
      end
      object btn2: TSrcE
        Caption = 'E'
      end
    end
    ''';
  // M: block 2's links and the #mapping it applies exist ONLY in TSrcC/TDstD.
  GOOD_RULES = '''
    #mapping KindMap from LibCD.TCKind to LibCD.TDstD
    #mapping KindMap #when Kind = ckOne -> Mode = dmFirst
    #mapping KindMap #else -> Mode = dmOther
    #convert LibAB.TSrcA -> LibAB.TDstB, LibAB
    #link Caption <- Caption
    #link Down <- Down
    #convert LibCD.TSrcC -> LibCD.TDstD, LibCD
    #link Title <- Text
    #apply KindMap
    ''';
  // B: line 5 is valid in BLOCK 1's trees only -- it must still fail in block 2.
  BAD_LINK = '''
    #convert LibAB.TSrcA -> LibAB.TDstB, LibAB
    #link Caption <- Caption
    #convert LibCD.TSrcC -> LibCD.TDstD, LibCD
    #link Title <- Text
    #link Down <- Down
    ''';
  // W: the #when path on line 2 is missing from block 2's From tree (TSrcC).
  BAD_MAP = '''
    #mapping KindMap from LibCD.TCKind to LibCD.TDstD
    #mapping KindMap #when NoKind = ckOne -> Mode = dmFirst
    #mapping KindMap #else -> Mode = dmOther
    #convert LibAB.TSrcA -> LibAB.TDstB, LibAB
    #link Caption <- Caption
    #convert LibCD.TSrcC -> LibCD.TDstD, LibCD
    #link Title <- Text
    #apply KindMap
    ''';
  // O: Orphan is applied by no block; its paths exist in no tree at all.
  ORPHAN = '''
    #mapping Orphan from LibX.TNope to LibX.TNowhere
    #mapping Orphan #when NoSuchSrc = x -> NoSuchDst = y
    #convert LibAB.TSrcA -> LibAB.TDstB, LibAB
    #link Caption <- Caption
    #convert LibCD.TSrcC -> LibCD.TDstD, LibCD
    #link Title <- Text
    ''';
  // F: block 2 carries no links, so the book validates on the old code too and the freshness arm isolates CheckFreshness.
  FRESH = '''
    #convert LibAB.TSrcA -> LibAB.TDstB, LibAB
    #link Caption <- Caption
    #convert LibCD.TSrcC -> LibCD.TDstD, LibCD
    ''';
  LIB_G = '''
    unit LibG;

    interface

    uses
      Classes;

    type
      TSrcG = class(TPersistent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

    implementation

    end.
    ''';
  INH_PAS = '''
    unit InhForm;

    interface

    uses
      Classes, LibAB, MyForm;

    type
      TInhForm = class(TMyForm)
      end;

    implementation

    {$R *.dfm}

    end.
    ''';
  INH_DFM = '''
    inherited InhForm: TInhForm
      inherited btn1: TSrcA
        Caption = 'Inh'
      end
    end
    ''';
  PLAIN = '''
    unit Plain;

    interface

    uses
      Classes;

    implementation

    end.
    ''';
  // S: block 3 (line 10) has no instance and a bogus link.
  SCOPE = '''
    #mapping KindMap from LibCD.TCKind to LibCD.TDstD
    #mapping KindMap #when Kind = ckOne -> Mode = dmFirst
    #mapping KindMap #else -> Mode = dmOther
    #convert LibAB.TSrcA -> LibAB.TDstB, LibAB
    #link Caption <- Caption
    #link Down <- Down
    #convert LibCD.TSrcC -> LibCD.TDstD, LibCD
    #link Title <- Text
    #apply KindMap
    #convert LibAB.TSrcF -> LibAB.TDstB, LibAB
    #link NoSuchDst <- NoSuchSrc
    ''';
  // G: block 2's type lives in LibG, which goes stale; nothing in MyForm/Plain uses it.
  GSCOPE = '''
    #use NewU
    #convert LibAB.TSrcA -> LibAB.TDstB, LibAB
    #link Caption <- Caption
    #convert LibG.TSrcG -> LibAB.TDstB, LibAB
    ''';
  // T: a bare header with a bogus link on line 2; a qualified To type that does not exist.
  BARE = '''
    #convert TSrcA -> TDstB, LibAB
    #link Caption <- NoSuchProp
    ''';
  GHOST = '''
    #convert LibAB.TSrcA -> LibAB.TNowhere, LibAB
    #link Caption <- Caption
    ''';
  // P: KindMap is applied by BOTH blocks. Line 2 is valid only in C/D, line 3 only in A/B.
  MAP2 = '''
    #mapping KindMap from LibCD.TCKind to LibCD.TDstD
    #mapping KindMap #when Kind = ckOne -> Mode = dmFirst
    #mapping KindMap #when Caption = 'x' -> Caption = 'y'
    #convert LibAB.TSrcA -> LibAB.TDstB, LibAB
    #link Caption <- Caption
    #apply KindMap
    #convert LibCD.TSrcC -> LibCD.TDstD, LibCD
    #link Title <- Text
    #apply KindMap
    ''';
  // C: two blocks share the To type TDstB (and btn1/btn2 convert through both).
  SHARED = '''
    #convert LibAB.TSrcA -> LibAB.TDstB, LibAB
    #link Caption <- Caption
    #convert LibAB.TSrcE -> LibAB.TDstB, LibAB
    #link Caption <- Caption
    ''';
  // I: an inherited object of a From type, plus a unit rule.
  INH_RULES = '''
    #unuse Classes
    #convert LibAB.TSrcA -> LibAB.TDstB, LibAB
    #link Caption <- Caption
    ''';

/// <summary>Counts error lines matching a pattern.</summary>
function CountRx(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if C4Rx(L, pPattern) then
      Inc(Result);
end;

function TDLT2c4MultiblockTest.Apply(const pRules: string; const pExtra: array of string): TC4Res;
begin
  Result:= ApplyTo('MyForm.pas', pRules, pExtra);
end;

function TDLT2c4MultiblockTest.ApplyTo(const pUnit, pRules: string; const pExtra: array of string): TC4Res;
begin
  Result:= FFx.Apply(FFx.P(pUnit), FFx.P(pRules), pExtra);
end;

function TDLT2c4MultiblockTest.ErrLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, '^\s+line \d+: ') then
      Result:= Result + [L];
end;

procedure TDLT2c4MultiblockTest.SetupFixture;  // dl:ok cyclomatic-complexity@e8ac -- REVIEWED 2026-12-03 DTEST2c: SetupFixture runs the runner script once; its sequential Check list mirrors the ps1 1:1 and splitting it would break the run order
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2c4multiblock');
  FFx.Put('LibAB.pas', LIB_AB);
  FFx.Put('LibCD.pas', LIB_CD);
  FFx.Put('MyForm.pas', MY_PAS);
  FFx.Put('MyForm.dfm', MY_DFM);
  FFx.Put('good.rules', GOOD_RULES);
  FFx.Put('bad-link.rules', BAD_LINK);
  FFx.Put('bad-map.rules', BAD_MAP);
  FFx.Put('orphan.rules', ORPHAN);
  FFx.Put('fresh.rules', FRESH);
  FFx.Put('LibG.pas', LIB_G);
  FFx.Put('InhForm.pas', INH_PAS);
  FFx.Put('InhForm.dfm', INH_DFM);
  FFx.Put('Plain.pas', PLAIN);
  FFx.Put('scope.rules', SCOPE);
  FFx.Put('scopeghost.rules', SCOPE.TrimRight + #10'#convert LibX.TGhost -> LibX.TNone, LibX'#10);
  FFx.Put('gscope.rules', GSCOPE);
  FFx.Put('bare.rules', BARE);
  FFx.Put('ghost.rules', GHOST);
  FFx.Put('map2.rules', MAP2);
  FFx.Put('shared.rules', SHARED);
  FFx.Put('inh.rules', INH_RULES);
  var R: TC4Res:= FFx.Index;
  FRec.Add('V', (R.Code = 0) and TFile.Exists(FFx.Db), 'exit=' + IntToStr(R.Code) + '; ' + R.Out);

  // ---- M: every block against its own trees
  R:= Apply('good.rules', []);
  FRec.Add('M1', R.Code = 0, R.Out);
  FRec.Add('M2', not C4Rx(R.Out, 'not found in'), R.Out);
  FRec.Add('M3', R.Out.Contains('2 instance(s) converted'), R.Out);
  // ---- B: a block-1-only path in block 2 fails on its own line
  R:= Apply('bad-link.rules', []);
  var E: TArray<string>:= ErrLines(R.Out);
  var EText: string:= string.Join(' | ', E);
  FRec.Add('B1', R.Code = 1, R.Out);
  FRec.Add('B2', (Length(E) = 2) and (CountRx(E, '^\s+line 5: ') = 2), EText);
  FRec.Add('B3', CountRx(E, 'link FromPath not found in --from tree: Down') = 1, EText);
  FRec.Add('B4', CountRx(E, 'link ToPath not found in --to tree: Down') = 1, EText);
  // ---- W: a free mapping is checked against the block that applies it
  R:= Apply('bad-map.rules', []);
  E:= ErrLines(R.Out);
  FRec.Add('W1', R.Code = 1, R.Out);
  FRec.Add('W2', (Length(E) = 1) and C4Rx(E[0].TrimRight, '^\s+line 2: mapping KindMap #when path not found in --from tree: NoKind \(#convert line 6: LibCD\.TSrcC -> LibCD\.TDstD\)$'), string.Join(' | ', E));
  // ---- O: a mapping applied by no block is not tree-checked
  R:= Apply('orphan.rules', []);
  FRec.Add('O1', R.Code = 0, R.Out);
  FRec.Add('O2', not C4Rx(R.Out, 'not found in'), R.Out);
  // ---- S: every block is validated
  R:= Apply('scope.rules', []);
  E:= ErrLines(R.Out);
  FRec.Add('S1', R.Code = 1, R.Out);
  FRec.Add('S2', CountRx(E, '^\s+line 11: link (To|From)Path not found') = 2, string.Join(' | ', E));
  var R3: TC4Res:= Apply('scopeghost.rules', []);
  FRec.Add('S3', (R3.Code = 1) and C4Rx(R3.Out, '(?m)^REFUSED: ' + TRegEx.Escape('LibX.TGhost (line 12), LibX.TNone (line 12) resolve in no --db -- index gap in the library or project index; reindex, or report it, before converting') + '\r?$') and
    not C4Rx(R3.Out, 'failed validation'), R3.Out);
  FRec.Add('S4', not C4Rx(R.Out, 'not validated here'), R.Out);
  R:= Apply('scope.rules', ['--format', 'json']);
  var L11: Integer:= 0;
  for var It: TJSONObject in C4Objs(R.J, 'rule_errors') do
    if C4Int(It, 'line') = 11 then  // dl:ok magic-literal@8434 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
      Inc(L11);
  FRec.Add('S5', (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'false') and (R.J.FindValue('blocks_not_validated') = nil) and (L11 = 2), R.Out);
  R:= Apply('scope.rules', ['--validate-all-blocks']);
  FRec.Add('S6', (R.Code = 3) and C4Rx(R.Out, 'Unknown argument: --validate-all-blocks'), R.Out);  // dl:ok magic-literal@6ef3 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  // ---- T: no block passes silently on an unresolved type
  R:= Apply('bare.rules', []);
  E:= ErrLines(R.Out);
  FRec.Add('T1', (R.Code = 1) and (Length(E) = 1) and C4Rx(E[0], '^\s+line 2: link FromPath not found in --from tree: NoSuchProp'), R.Out);
  R:= Apply('ghost.rules', []);
  E:= ErrLines(R.Out);
  FRec.Add('T2', (R.Code = 1) and (Length(E) = 0) and C4Rx(R.Out, '(?m)^REFUSED: LibAB\.TNowhere \(line 1\) resolves in no --db -- index gap'), R.Out);
  // ---- P: a mapping applied by two blocks of different types
  R:= Apply('map2.rules', []);
  E:= ErrLines(R.Out);
  for var I: Integer:= 0 to High(E) do
    E[I]:= E[I].TrimRight;
  FRec.Add('P1', (R.Code = 1) and (Length(E) = 4), string.Join(' | ', E));  // dl:ok magic-literal@e191 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  FRec.Add('P2', CountRx(E, '^\s+line 2: .*\(#convert line 4: LibAB\.TSrcA -> LibAB\.TDstB\)$') = 2, string.Join(' | ', E));
  FRec.Add('P3', CountRx(E, '^\s+line 3: .*\(#convert line 7: LibCD\.TSrcC -> LibCD\.TDstD\)$') = 2, string.Join(' | ', E));
  // ---- C: shared type built once; the plan reuses validation's trees
  R:= Apply('shared.rules', ['--format', 'json']);
  FRec.Add('C1', (R.Code = 0) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'true'), R.Out);
  FRec.Add('C2', (R.J <> nil) and (TT2a1.PathStr(R.J, 'classes_built') = '3'), 'classes_built=' + TT2a1.PathStr(R.J, 'classes_built'));
  FRec.Add('C3', (R.J <> nil) and (C4Len(R.J, 'converted') = 2), R.Out);
  // ---- I: an inherited object of a From type no longer refuses the unit
  var Hd: string:= TT2a1.HashOf(FFx.P('InhForm.dfm'));
  R:= ApplyTo('InhForm.pas', 'inh.rules', ['--format', 'json']);
  FRec.Add('I1', (R.Code = 0) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'true') and (TT2a1.PathStr(R.J, 'refused') = 'false') and not C4Rx(R.Out, 'are not converted yet'), R.Out);
  FRec.Add('I2', (R.J <> nil) and (C4Len(R.J, 'inherited') = 1) and (TT2a1.PathStr(R.J, 'inherited[0].name') = 'btn1') and
    (TT2a1.PathStr(R.J, 'inherited[0].ancestor_unit') = 'MyForm') and (TT2a1.PathStr(R.J, 'inherited[0].ancestor_state') = 'unconverted'), R.Out);
  // 1.27.0 (C9): Classes is indexed by no --db here, so the default uses reconciliation KEEPS it (unit-rule-unverified)
  R:= ApplyTo('InhForm.pas', 'inh.rules', ['--format', 'json']);
  var Kept: Integer:= 0;
  for var It: TJSONObject in C4Objs(R.J, 'uses') do
    if SameText(C4Str(It, 'action'), 'kept') and SameText(C4Str(It, 'unit'), 'Classes') then
      Inc(Kept);
  FRec.Add('I3a', (R.Code = 0) and (R.J <> nil) and (Kept = 1) and (Length(C4Kinds(R.J, 'unit-rule-unverified')) = 1), R.Out);
  R:= ApplyTo('InhForm.pas', 'inh.rules', ['--apply', '--no-backup', '--no-reconcile-uses']);
  FRec.Add('I3', (R.Code = 0) and not C4Rx(R.Out, '(?m)^REFUSED') and not C4Rx(TFile.ReadAllText(FFx.P('InhForm.pas')), '\bClasses\b'), R.Out);
  FRec.Add('I4', TT2a1.HashOf(FFx.P('InhForm.dfm')) = Hd);
  R:= Apply('bare.rules', ['--format', 'json']);
  FRec.Add('I6', (R.Code = 1) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'false') and (TT2a1.Path(R.J, 'refused') is TJSONFalse) and (TT2a1.PathStr(R.J, 'reason') = ''), R.Out);
  R:= Apply('bare.rules', []);
  FRec.Add('I7', (R.Code = 1) and C4Rx(R.Out, '(?m)^ERROR: conversion rules failed validation:') and not C4Rx(R.Out, 'REFUSED'), R.Out);
  R:= Apply('shared.rules', ['--format', 'json']);
  FRec.Add('I8', (R.Code = 0) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'true') and (TT2a1.Path(R.J, 'refused') is TJSONFalse) and (TT2a1.PathStr(R.J, 'reason') = ''), R.Out);
  var Lock: TFileStream:= TFileStream.Create(FFx.P('shared.rules'), fmOpenRead or fmShareExclusive);
  try
    R:= Apply('shared.rules', ['--format', 'json']);
  finally
    Lock.Free;
  end;
  FRec.Add('I9', (R.Code = 2) and C4Rx(R.Out, 'ERROR: cannot read rules file') and not C4Rx(R.Out, 'REFUSED') and not C4Rx(R.Out, '"refused"\s*:\s*true'), R.Out);

  // ---- G: freshness covers every block
  TFile.AppendAllText(FFx.P('LibG.pas'), '{ edited after indexing }'#13#10, TEncoding.ASCII);
  R:= Apply('gscope.rules', []);
  FRec.Add('G1', (R.Code = 0) and C4Rx(R.Out, 'WARNING: freshness guard failed') and C4Rx(R.Out, 'TSrcG: index is stale for .*LibG\.pas'), R.Out);
  var Hp: string:= TT2a1.HashOf(FFx.P('Plain.pas'));
  R:= ApplyTo('Plain.pas', 'gscope.rules', ['--apply', '--no-backup']);
  FRec.Add('G2', (R.Code = 1) and C4Rx(R.Out, 'refusing to --apply') and (TT2a1.HashOf(FFx.P('Plain.pas')) = Hp), R.Out);
  // ---- F: freshness covers block 2's types
  R:= Apply('fresh.rules', []);
  FRec.Add('F0', (R.Code = 0) and not C4Rx(R.Out, 'freshness guard failed'), R.Out);
  TFile.AppendAllText(FFx.P('LibCD.pas'), '{ edited after indexing }'#13#10, TEncoding.ASCII);
  var H0: string:= TT2a1.HashOf(FFx.P('MyForm.pas'));
  R:= Apply('fresh.rules', []);
  FRec.Add('F1', (R.Code = 0) and C4Rx(R.Out, 'WARNING: freshness guard failed') and C4Rx(R.Out, 'TSrcC: index is stale for .*LibCD\.pas') and C4Rx(R.Out, 'TDstD: index is stale for .*LibCD\.pas'), R.Out);
  R:= Apply('fresh.rules', ['--apply', '--no-backup']);
  FRec.Add('F2', (R.Code = 1) and C4Rx(R.Out, 'refusing to --apply') and C4Rx(R.Out, 'LibCD\.pas'), R.Out);
  FRec.Add('F3', TT2a1.HashOf(FFx.P('MyForm.pas')) = H0);
  FRec.Add('F4', not C4Rx(R.Out, 'LibAB\.pas'), R.Out);
end;

procedure TDLT2c4MultiblockTest.TearDownFixture;
begin
  FFx.Free;
  FRec.Free;
end;

procedure TDLT2c4MultiblockTest.MultiblockCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('MultiblockCheck', ['V', 'M1', 'M2', 'M3', 'B1', 'B2', 'B3', 'B4', 'W1', 'W2', 'O1', 'O2', 'S1', 'S2', 'S3', 'S4', 'S5', 'S6', 'T1', 'T2',
    'P1', 'P2', 'P3', 'C1', 'C2', 'C3', 'I1', 'I2', 'I3a', 'I3', 'I4', 'I6', 'I7', 'I8', 'I9', 'G1', 'G2', 'F0', 'F1', 'F2', 'F3', 'F4']);
  TDUnitX.RegisterTestFixture(TDLT2c4MultiblockTest);

end.