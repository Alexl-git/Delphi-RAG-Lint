unit DLT.T4ds1.CondExt;

/// <summary>Twin of run_cond_ext.ps1 (COND-EXT, 1.67): every indexed host unit carries its conditional header (file_conditionals) and its active-code fingerprint (file_build.active_fp); the header must not depend on the profile the unit was indexed with, the fingerprint must.</summary>
/// <remarks>18 of the runner's 20 checks (1:1). NOT twinned: the additive-migration pair P1 / X9, which the runner itself skips without -OldExe (a pre-1.67 engine is not in the lane); they are SKIP-ONLY. Every engine call is a spawned engine (TT3.Go); fixture tests\fixtures\cond_index is copied into a scratch folder. Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cond_ext.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1CondExtTest = class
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
    procedure T1CondExtCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

type
  TBuild = record
    Found: Boolean;
    Pd: string;
    Fp: string;
  end;

const
  EXPECTED = 'compilerversion=1;extra_sym=9;lib_extra=10;lib_has_y=3;local=3;mswindows=1;proj_q=5;proj_w=1;proj_x=1;proj_y=9;proj_z=1';
  TABLES3 = 'file_build,file_conditionals,project_copies';

/// <summary>The three tables that exist in a DB, comma-joined and ordered.</summary>
function Tables(pFx: TC4Fx; const pDb: string): string;
begin
  var R: TTwinRows:= TT4.Q(pFx, pDb, 'SELECT name FROM sqlite_master WHERE type=''table'' AND name IN (''file_conditionals'',''file_build'',''project_copies'') ORDER BY name');
  Result:= '';
  for var I: Integer:= 0 to R.Count - 1 do
    Result:= Result + (if Result = '' then '' else ',') + R.Cell(I, 'name');
end;

/// <summary>The conditional header of the file whose path ends in \Leaf, as 'sym=roles;...' sorted by symbol.</summary>
function CondSet(pFx: TC4Fx; const pDb, pLeaf: string): string;
begin
  var R: TTwinRows:= TT4.Q(pFx, pDb, 'SELECT f.path AS path, c.symbol AS sym, c.roles AS roles FROM file_conditionals c JOIN files f ON f.id = c.file_id ORDER BY c.symbol');
  Result:= '';
  for var I: Integer:= 0 to R.Count - 1 do
    if R.Cell(I, 'path').ToLower.EndsWith('\' + pLeaf.ToLower) then
      Result:= Result + (if Result = '' then '' else ';') + R.Cell(I, 'sym') + '=' + R.Cell(I, 'roles');
end;

/// <summary>The single file_build row of the file whose path ends in \Leaf.</summary>
function BuildRow(pFx: TC4Fx; const pDb, pLeaf: string): TBuild;
begin
  Result.Found:= False;
  Result.Pd:= '';
  Result.Fp:= '';
  var R: TTwinRows:= TT4.Q(pFx, pDb, 'SELECT f.path AS path, b.profile_digest AS pd, b.active_fp AS fp FROM file_build b JOIN files f ON f.id = b.file_id');
  var N: Integer:= 0;
  for var I: Integer:= 0 to R.Count - 1 do
    if R.Cell(I, 'path').ToLower.EndsWith('\' + pLeaf.ToLower) then
    begin
      Inc(N);
      Result.Pd:= R.Cell(I, 'pd');
      Result.Fp:= R.Cell(I, 'fp');
    end;
  Result.Found:= N = 1;
end;

/// <summary>The fingerprint text of a row, '&lt;no row&gt;' when absent.</summary>
function Fp(const pB: TBuild): string;
begin
  Result:= (if pB.Found then pB.Fp else '<no row>');
end;

/// <summary>Whether a row holds a 16-hex lowercase fingerprint.</summary>
function IsFp(const pB: TBuild): Boolean;
begin
  Result:= pB.Found and (Length(pB.Fp) = 16);  // dl:ok magic-literal@3aa0 -- REVIEWED 2026-12-06 DTEST4D: expected fixture count / exit code / line number copied from the runner check
  if Result then
    for var C: Char in pB.Fp do
      if not CharInSet(C, ['0'..'9', 'a'..'f']) then
        Exit(False);
end;

/// <summary>Whether a text is 8 lowercase hex characters.</summary>
function IsHex8(const pText: string): Boolean;
begin
  Result:= Length(pText) = 8;  // dl:ok magic-literal@0a37 -- REVIEWED 2026-12-06 DTEST4D: expected fixture count / exit code / line number copied from the runner check
  if Result then
    for var C: Char in pText do
      if not CharInSet(C, ['0'..'9', 'a'..'f']) then
        Exit(False);
end;

procedure TDLT4ds1CondExtTest.SetupFixture;  // dl:ok cyclomatic-complexity@d65a -- REVIEWED 2026-12-06 DTEST4D: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1condext');
  try
    Fx.CopyFixture('tests\fixtures\cond_index', 'fx');
    var Work: string:= Fx.P('fx');
    var DbA: string:= Fx.P('lib.sqlite');
    var DbX: string:= Fx.P('projA.sqlite');
    var DbB: string:= Fx.P('projB.sqlite');
    var DbC: string:= Fx.P('projC.sqlite');
    var RA: TDLProcResult:= TT3.Go(Fx, ['index', TPath.Combine(Work, 'lib'), '--db', DbA]);
    FRec.Add('I1 folder index of lib\ (built-ins) built', (RA.ExitCode = 0) and TFile.Exists(DbA), RA.Both);
    var RX: TDLProcResult:= TT3.Go(Fx, ['index', '--project', TPath.Combine(Work, 'ProjA.dproj'), '--db', DbX]);
    FRec.Add('I2 ProjA (PROJ_X;PROJ_Q) index built', (RX.ExitCode = 0) and TFile.Exists(DbX), RX.Both);
    var RB: TDLProcResult:= TT3.Go(Fx, ['index', '--project', TPath.Combine(Work, 'ProjB.dproj'), '--db', DbB]);
    FRec.Add('I3 ProjB (no extra define) index built', (RB.ExitCode = 0) and TFile.Exists(DbB), RB.Both);
    var RC: TDLProcResult:= TT3.Go(Fx, ['index', '--project', TPath.Combine(Work, 'ProjC.dproj'), '--db', DbC]);
    FRec.Add('I4 ProjC (PROJ_Y) index built', (RC.ExitCode = 0) and TFile.Exists(DbC), RC.Both);
    var Files: TTwinRows:= TT4.Q(Fx, DbX, 'SELECT path FROM files');
    var Lib3: Integer:= 0;
    for var I: Integer:= 0 to Files.Count - 1 do
    begin
      var P: string:= Files.Cell(I, 'path').ToLower;
      if P.EndsWith('\lib\libunit.pas') or P.EndsWith('\lib\libplain.pas') or P.EndsWith('\lib\libuser.pas') then
        Inc(Lib3);
    end;
    FRec.Add('I5 ProjA index holds the lib units (LibUnit, LibPlain, LibUser)', Lib3 = 3, 'count=' + IntToStr(Lib3));  // dl:ok magic-literal@65ec -- REVIEWED 2026-12-06 DTEST4D: expected fixture count / exit code / line number copied from the runner check

    FRec.Add('X0 file_build, file_conditionals, project_copies exist (folder + project DB)',
      (Tables(Fx, DbA) = TABLES3) and (Tables(Fx, DbX) = TABLES3), 'lib: ' + Tables(Fx, DbA) + ' projA: ' + Tables(Fx, DbX));

    var SA: string:= CondSet(Fx, DbA, 'LibUnit.pas');
    FRec.Add('X1 LibUnit header (built-ins) = every symbol with its roles (include, inactive include, Defined(), numeric)', SA = EXPECTED, 'got ' + SA);
    var SX: string:= CondSet(Fx, DbX, 'LibUnit.pas');
    var SB: string:= CondSet(Fx, DbB, 'LibUnit.pas');
    var SC: string:= CondSet(Fx, DbC, 'LibUnit.pas');
    FRec.Add('X2 LibUnit header is the same under every profile (ProjA, ProjB, ProjC)', (SX = SA) and (SB = SA) and (SC = SA) and (SA <> ''),
      'A=' + SA + ' X=' + SX + ' B=' + SB + ' C=' + SC);
    var All: TTwinRows:= TT4.Q(Fx, DbA, 'SELECT symbol AS sym FROM file_conditionals');
    var NMark: Integer:= 0;
    var NExtra: Integer:= 0;
    for var I: Integer:= 0 to All.Count - 1 do
    begin
      if All.Cell(I, 'sym') = 'tlibmarker' then
        Inc(NMark);
      if All.Cell(I, 'sym') = 'extra_sym' then
        Inc(NExtra);
    end;
    FRec.Add('X3 a Declared() argument is never stored (tlibmarker absent; extra_sym from the same inactive branch present)', (NMark = 0) and (NExtra = 1));
    var SPlain: string:= CondSet(Fx, DbA, 'LibPlain.pas');
    var SUser: string:= CondSet(Fx, DbA, 'LibUser.pas');
    var Inc2: TTwinRows:= TT4.Q(Fx, DbA, 'SELECT f.path AS path FROM file_conditionals c JOIN files f ON f.id = c.file_id WHERE lower(f.path) LIKE ''%.inc''');
    FRec.Add('X4 LibPlain = mswindows=1, LibUser has no row, no .inc carries a header (host files only)',
      (SPlain = 'mswindows=1') and (SUser = '') and (Inc2.Count = 0), 'plain=' + SPlain + ' user=' + SUser + ' inc rows=' + IntToStr(Inc2.Count));

    var BA: TDictionary<string, TBuild>:= TDictionary<string, TBuild>.Create;
    var BX: TDictionary<string, TBuild>:= TDictionary<string, TBuild>.Create;
    var BB: TDictionary<string, TBuild>:= TDictionary<string, TBuild>.Create;
    var BC: TDictionary<string, TBuild>:= TDictionary<string, TBuild>.Create;
    try
      for var U: string in ['LibUnit.pas', 'LibPlain.pas', 'LibUser.pas'] do
      begin
        BA.Add(U, BuildRow(Fx, DbA, U));
        BX.Add(U, BuildRow(Fx, DbX, U));
        BB.Add(U, BuildRow(Fx, DbB, U));
        BC.Add(U, BuildRow(Fx, DbC, U));
      end;
      var Bad: Integer:= 0;
      for var D: TDictionary<string, TBuild> in [BA, BX, BB, BC] do
        for var B: TBuild in D.Values do
          if not IsFp(B) then
            Inc(Bad);
      FRec.Add('X5 every lib unit has one file_build row with a 16-hex active_fp in all four DBs', Bad = 0, 'bad=' + IntToStr(Bad));
      FRec.Add('X6 LibUnit active_fp: ProjA (PROJ_X) differs from the library; ProjC (PROJ_Y, via the include) differs; ProjB equals it',
        IsFp(BA['LibUnit.pas']) and (Fp(BX['LibUnit.pas']) <> Fp(BA['LibUnit.pas'])) and (Fp(BC['LibUnit.pas']) <> Fp(BA['LibUnit.pas'])) and
        (Fp(BB['LibUnit.pas']) = Fp(BA['LibUnit.pas'])),
        'lib=' + Fp(BA['LibUnit.pas']) + ' A=' + Fp(BX['LibUnit.pas']) + ' B=' + Fp(BB['LibUnit.pas']) + ' C=' + Fp(BC['LibUnit.pas']));
      var Same: Boolean:= IsFp(BA['LibPlain.pas']) and IsFp(BA['LibUser.pas']);
      for var U: string in ['LibPlain.pas', 'LibUser.pas'] do
        if (Fp(BX[U]) <> Fp(BA[U])) or (Fp(BB[U]) <> Fp(BA[U])) or (Fp(BC[U]) <> Fp(BA[U])) then
          Same:= False;
      FRec.Add('X7 LibPlain and LibUser active_fp are the same under every profile', Same);
      var PdA: string:= (if BA['LibUnit.pas'].Found then BA['LibUnit.pas'].Pd else '<no row>');
      var PdX: string:= (if BX['LibUnit.pas'].Found then BX['LibUnit.pas'].Pd else '<no row>');
      var PdB: string:= (if BB['LibUnit.pas'].Found then BB['LibUnit.pas'].Pd else '<no row>');
      FRec.Add('X8 profile_digest: '''' for the built-ins folder run, the project''s 8-hex define digest for ProjA / ProjB (and they differ)',
        (PdA = '') and IsHex8(PdX) and IsHex8(PdB) and (PdX <> PdB), 'lib=' + PdA + ' A=' + PdX + ' B=' + PdB);
    finally
      BA.Free;
      BX.Free;
      BB.Free;
      BC.Free;
    end;
    var PC: TTwinRows:= TT4.Q(Fx, DbX, 'SELECT COUNT(*) AS n FROM project_copies');
    FRec.Add('X10 project_copies exists and the indexer writes no row of it (COND-SEL does)', (PC.Count = 1) and (PC.Cell(0, 'n') = '0'));

    // an edit replaces the rows (no stale symbol, no stale role)
    var LU: string:= TPath.Combine(Work, 'lib\LibUnit.pas');
    var T: string:= TFile.ReadAllText(LU, TEncoding.ASCII);
    var T2: string:= T.Replace('{$IFDEF PROJ_Q}'#13#10'    procedure QOnly;'#13#10'{$ENDIF}'#13#10, '')
      .Replace('{$IFDEF PROJ_Q}'#13#10'procedure TLibThing.QOnly;'#13#10'begin'#13#10'end;'#13#10'{$ENDIF}'#13#10#13#10, '');
    FRec.Add('P2 the fixture edit applies (both PROJ_Q tests removed)', (T2 <> T) and not T2.Contains('IFDEF PROJ_Q'));
    TFile.WriteAllText(LU, T2, TEncoding.ASCII);
    TFile.SetLastWriteTime(LU, Now + 1 / 24 / 60);  // dl:ok magic-literal@89f8 -- REVIEWED 2026-12-06 DTEST4D: expected fixture count / exit code / line number copied from the runner check
    var RA2: TDLProcResult:= TT3.Go(Fx, ['index', TPath.Combine(Work, 'lib'), '--db', DbA]);
    var SA2: string:= CondSet(Fx, DbA, 'LibUnit.pas');
    var Want2: string:= EXPECTED.Replace('proj_q=5', 'proj_q=4');
    FRec.Add('X11 incremental reindex after the edit: proj_q is undefined-only (4), the rest unchanged', (RA2.ExitCode = 0) and (SA2 = Want2), 'got ' + SA2);

    // --no-preprocess stores no header and no fingerprint
    var DbN: string:= Fx.P('nopp.sqlite');
    var RN: TDLProcResult:= TT3.Go(Fx, ['index', TPath.Combine(Work, 'lib'), '--db', DbN, '--no-preprocess']);
    var NC: TTwinRows:= TT4.Q(Fx, DbN, 'SELECT COUNT(*) AS n FROM file_conditionals');
    var NB: TTwinRows:= TT4.Q(Fx, DbN, 'SELECT COUNT(*) AS n FROM file_build');
    FRec.Add('X12 an index without the preprocessor writes neither header nor fingerprint rows (tables present)',
      (RN.ExitCode = 0) and (NC.Count = 1) and (NC.Cell(0, 'n') = '0') and (NB.Count = 1) and (NB.Cell(0, 'n') = '0'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds1CondExtTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1CondExtTest.T1CondExtCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CondExtCheck', ['I1 folder index of lib\ (built-ins) built', 'I2 ProjA (PROJ_X;PROJ_Q) index built', 'I3 ProjB (no extra define) index built',
    'I4 ProjC (PROJ_Y) index built', 'I5 ProjA index holds the lib units (LibUnit, LibPlain, LibUser)',
    'X0 file_build, file_conditionals, project_copies exist (folder + project DB)',
    'X1 LibUnit header (built-ins) = every symbol with its roles (include, inactive include, Defined(), numeric)',
    'X2 LibUnit header is the same under every profile (ProjA, ProjB, ProjC)',
    'X3 a Declared() argument is never stored (tlibmarker absent; extra_sym from the same inactive branch present)',
    'X4 LibPlain = mswindows=1, LibUser has no row, no .inc carries a header (host files only)',
    'X5 every lib unit has one file_build row with a 16-hex active_fp in all four DBs',
    'X6 LibUnit active_fp: ProjA (PROJ_X) differs from the library; ProjC (PROJ_Y, via the include) differs; ProjB equals it',
    'X7 LibPlain and LibUser active_fp are the same under every profile',
    'X8 profile_digest: '''' for the built-ins folder run, the project''s 8-hex define digest for ProjA / ProjB (and they differ)',
    'X10 project_copies exists and the indexer writes no row of it (COND-SEL does)', 'P2 the fixture edit applies (both PROJ_Q tests removed)',
    'X11 incremental reindex after the edit: proj_q is undefined-only (4), the rest unchanged',
    'X12 an index without the preprocessor writes neither header nor fingerprint rows (tables present)']);
  TDUnitX.RegisterTestFixture(TDLT4ds1CondExtTest);

end.
