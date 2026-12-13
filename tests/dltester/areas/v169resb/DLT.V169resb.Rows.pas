unit DLT.V169resb.Rows;

/// <summary>1.69 EXT169-RES-B, index route: twins of the EXT169-PREP runners for the RES-B library binding rows,
/// read back from a fresh lib + proj folder index of the prep fixtures (engine in-process).</summary>
/// <remarks>Restates run_v169_EXT_150_RB2_C.ps1 (branch lane/v169-ext-prep; the runners stay there, no PowerShell
/// test is added here). P* = positive controls green on 1.68.3, X* = the contract (CONTRACT.txt rows), RED on
/// 1.68.3. Category v169resb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>150-RB2-c: a bare routine, const or var two used LIBRARY units declare binds to the unit used LAST
  /// at the site (interface uses, then the implementation uses above the site), whatever the spelling -- the
  /// compiler's rule (X10 / X11 pin it over the 1.67 exact-spelling tier; REV-EXT may overrule).</summary>
  [TestFixture]
  [Category('v169resb')]
  TDLV169ResB150Rb2cTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FRefs: TTwinRows;
    function Got(const pUnit: string; pLine: Integer; const pKind, pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\v169\150_rb2_c\lib as the library and \proj against it, once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1-P4: the tied TYPE follows the uses order (green since 1.67); P5 / P6: a name one unit declares.</summary>
    [Test] procedure R150_P_Controls;
    /// <summary>X1-X3: bare Beep (call) -> the last used unit's Beep, implementation uses included.</summary>
    [Test] procedure R150_X1_Routine;
    /// <summary>X4-X9: IDYes / GMode reads -> the last used unit's, an interface site sees no implementation uses.</summary>
    [Test] procedure R150_X4_Values;
    /// <summary>X10 / X11: the uses order beats the spelling at the site.</summary>
    [Test] procedure R150_X10_UsesOrderBeatsSpelling;
  end;

  /// <summary>149-RB2 residue: (a) a class / record CONST through its type (`TBox.Limit`, `uVals.TBox.Limit`,
  /// `TRec.R_MAX`) binds the member with a member_accesses read row; (b) a LIBRARY enum value (bare, type- or
  /// unit-qualified) and a unit-qualified library const carry refs.external_target.</summary>
  [TestFixture]
  [Category('v169resb')]
  TDLV169ResB149Rb2Test = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FRefs: TTwinRows;
    function Use(pLine: Integer; const pKind, pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\v169\149_rb2\lib as the library and \proj against it, once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1-P6: enum values, a unit const, a class var through its type, a bare library const.</summary>
    [Test] procedure R149_P_Controls;
    /// <summary>X1-X3: class / record const through its type -> symbol + member_accesses read, receiver the type.</summary>
    [Test] procedure R149_X1_ClassConst;
    /// <summary>X4-X7: library enum value bare / qualified and LibEnum.LIB_MAX -> external_target.</summary>
    [Test] procedure R149_X4_LibraryValues;
  end;

  /// <summary>B1018-B-31 (library half): a type_use of a LIBRARY enum, set, subrange, `type string` or plain alias
  /// type, and of a unit-qualified library type `LibTy.TLibCls`, carries external_target with external_kind type.</summary>
  [TestFixture]
  [Category('v169resb')]
  TDLV169ResBB1018B31Test = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FRefs: TTwinRows;
    function Use(pLine: Integer; const pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\v169\b1018_b_31\lib as the library and \proj against it, once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1-P10: project types bind by symbol; System.TObject and the library class answered.</summary>
    [Test] procedure B31_P_Controls;
    /// <summary>X1-X5: library subrange / set / enum / `type string` / alias type_use -> external_target.</summary>
    [Test] procedure B31_X1_LibraryKinds;
    /// <summary>X6: unit-qualified library class `LibTy.TLibCls` -> external_target.</summary>
    [Test] procedure B31_X6_QualifiedLibraryType;
  end;

implementation

uses
  System.SysUtils;

const
  SQL_LIMIT_ALL = '0';
  R150_TA = 14;       // fixture line numbers (uOrderA/B/C.pas), as the prep runner's `// <tag>` markers pin them
  R150_TB = 14;
  R150_TC1 = 11;
  R150_TC2 = 25;
  R150_UA = 22;
  R150_UB = 23;
  R150_RA = 17;
  R150_RB = 17;
  R150_RC = 29;
  R150_VA = 18;
  R150_VB = 18;
  R150_VC = 30;
  R150_VC0 = 16;
  R150_WA = 20;
  R150_WB = 20;
  R149_P1 = 18;       // uUser.pas markers
  R149_Q1 = 19;
  R149_Q2 = 20;
  R149_Q3 = 21;
  R149_Q4 = 22;
  R149_Q5 = 23;
  R149_L1 = 26;
  R149_L2 = 27;
  R149_L3 = 28;
  R149_L4 = 29;
  R149_L5 = 30;
  R149_Q6 = 31;
  R149_Q7 = 32;
  B31_T1 = 12;        // uSite.pas markers
  B31_T2 = 13;
  B31_T3 = 14;
  B31_T4 = 15;
  B31_T5 = 16;
  B31_T6 = 17;
  B31_T7 = 18;
  B31_T8 = 19;
  B31_T9 = 20;
  B31_T10 = 21;
  B31_T11 = 22;
  B31_T12 = 23;
  B31_T13 = 24;
  B31_T14 = 25;
  B31_T17 = 26;
  B31_T15 = 41;

/// <summary>Indexes pFx's lib\ as a library DB and proj\ against it.</summary>
function IndexLibProj(pFx: TC4Fx): Integer;
begin
  var Lib:= pFx.P('lib.sqlite');
  Result:= TTwinKit.Eng(pFx, ['index', pFx.P('lib'), '--db', Lib, '--library-db', 'none']).ExitCode;
  Result:= Result + TTwinKit.Eng(pFx, ['index', pFx.P('proj'), '--db', pFx.Db, '--library-db', Lib]).ExitCode;
end;

/// <summary>Every call / read / member-access / type_use ref of the project DB: unit stem u, line l, kind k,
/// name n, external target xt, external kind xk, bound symbol sym.</summary>
function ReadRefs(pFx: TC4Fx): TTwinRows;
begin
  Result:= TTwinKit.Sql(pFx, pFx.Db,
    'SELECT lower(replace(replace(f.path, rtrim(f.path, replace(f.path, ''\'', '''')), ''''), ''.pas'', '''')) AS u, ' +
    'r.start_line AS l, r.kind AS k, r.name_text AS n, COALESCE(r.external_target, '''') AS xt, ' +
    'COALESCE(r.external_kind, '''') AS xk, COALESCE(s.qualified_name, '''') AS sym ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind IN (''call'', ''read'', ''member-access'', ''type_use'')', SQL_LIMIT_ALL);
end;

/// <summary>"xt|xk|sym" of the single ref at pUnit:pLine of pKind named pName, or "&lt;n rows&gt;".</summary>
function RefCell(const pRefs: TTwinRows; const pUnit: string; pLine: Integer; const pKind, pName: string): string;
begin
  var Rows:= pRefs.Idx(['u', LowerCase(pUnit), 'l', IntToStr(pLine), 'k', pKind, 'n', pName]);
  Result:= if Length(Rows) = 1
           then pRefs.Cell(Rows[0], 'xt') + '|' + pRefs.Cell(Rows[0], 'xk') + '|' + pRefs.Cell(Rows[0], 'sym')
           else '<' + IntToStr(Length(Rows)) + ' rows>';
end;

{ TDLV169ResB150Rb2cTest }

procedure TDLV169ResB150Rb2cTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169resb-150');
  FFx.CopyFixture('tests\fixtures\v169\150_rb2_c');
  FRc:= IndexLibProj(FFx);
  FRefs:= ReadRefs(FFx);
end;

procedure TDLV169ResB150Rb2cTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169ResB150Rb2cTest.Got(const pUnit: string; pLine: Integer; const pKind, pName: string): string;
begin
  Result:= RefCell(FRefs, pUnit, pLine, pKind, pName);
end;

procedure TDLV169ResB150Rb2cTest.R150_P_Controls;
begin
  Assert.AreEqual(0, FRc, 'index exit codes');
  Assert.AreEqual('LibGfx.TBitmap|type|', Got('uOrderA', R150_TA, 'type_use', 'TBitmap'), 'P1 uOrderA TBitmap');
  Assert.AreEqual('LibWin.TBitmap|type|', Got('uOrderB', R150_TB, 'type_use', 'TBitmap'), 'P2 uOrderB TBitmap');
  Assert.AreEqual('LibGfx.TBitmap|type|', Got('uOrderC', R150_TC1, 'type_use', 'TBitmap'), 'P3 interface FBmp');
  Assert.AreEqual('LibWin.TBitmap|type|', Got('uOrderC', R150_TC2, 'type_use', 'TBitmap'), 'P4 implementation L');
  Assert.AreEqual('LibGfx.GFX_ONLY|value|', Got('uOrderA', R150_UA, 'read', 'GFX_ONLY'), 'P5 GFX_ONLY');
  Assert.AreEqual('LibGfx.GfxOnly||', Got('uOrderA', R150_UB, 'call', 'GfxOnly'), 'P6 GfxOnly');
end;

procedure TDLV169ResB150Rb2cTest.R150_X1_Routine;
begin
  Assert.AreEqual('LibGfx.Beep||', Got('uOrderA', R150_RA, 'call', 'Beep'), 'X1 uOrderA Beep');
  Assert.AreEqual('LibWin.Beep||', Got('uOrderB', R150_RB, 'call', 'Beep'), 'X2 uOrderB Beep');
  Assert.AreEqual('LibWin.Beep||', Got('uOrderC', R150_RC, 'call', 'Beep'), 'X3 uOrderC implementation Beep');
end;

procedure TDLV169ResB150Rb2cTest.R150_X4_Values;
begin
  Assert.AreEqual('LibGfx.idYes|value|', Got('uOrderA', R150_VA, 'read', 'IDYes'), 'X4 uOrderA IDYes');
  Assert.AreEqual('LibWin.IDYES|value|', Got('uOrderB', R150_VB, 'read', 'IDYes'), 'X5 uOrderB IDYes');
  Assert.AreEqual('LibWin.IDYES|value|', Got('uOrderC', R150_VC, 'read', 'IDYes'), 'X6 uOrderC implementation IDYes');
  Assert.AreEqual('LibGfx.idYes|value|', Got('uOrderC', R150_VC0, 'read', 'IDYes'), 'X7 uOrderC interface const');
  Assert.AreEqual('LibGfx.GMode|value|', Got('uOrderA', R150_VA, 'read', 'GMode'), 'X8 uOrderA GMode');
  Assert.AreEqual('LibWin.GMode|value|', Got('uOrderB', R150_VB, 'read', 'GMode'), 'X9 uOrderB GMode');
end;

procedure TDLV169ResB150Rb2cTest.R150_X10_UsesOrderBeatsSpelling;
begin
  Assert.AreEqual('LibGfx.idYes|value|', Got('uOrderA', R150_WA, 'read', 'IDYES'), 'X10 IDYES after uses LibWin, LibGfx');
  Assert.AreEqual('LibWin.IDYES|value|', Got('uOrderB', R150_WB, 'read', 'idYes'), 'X11 idYes after uses LibGfx, LibWin');
end;

{ TDLV169ResB149Rb2Test }

procedure TDLV169ResB149Rb2Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169resb-149');
  FFx.CopyFixture('tests\fixtures\v169\149_rb2');
  FRc:= IndexLibProj(FFx);
  FRefs:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, r.kind AS k, r.name_text AS n, COALESCE(s.qualified_name, '''') AS sym, ' +
    'COALESCE(r.external_target, '''') AS xt, COALESCE(r.external_kind, '''') AS xk, ' +
    'COALESCE(ma.mode, '''') AS mode, COALESCE(rt.qualified_name, '''') AS rtype ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'LEFT JOIN member_accesses ma ON ma.ref_id = r.id LEFT JOIN symbols rt ON rt.id = ma.receiver_type_symbol_id ' +
    'WHERE r.kind IN (''read'', ''member-access'') AND f.path LIKE ''%uUser.pas''', SQL_LIMIT_ALL);
end;

procedure TDLV169ResB149Rb2Test.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169ResB149Rb2Test.Use(pLine: Integer; const pKind, pName: string): string;
begin
  var Rows:= FRefs.Idx(['l', IntToStr(pLine), 'k', pKind, 'n', pName]);
  Result:= if Length(Rows) = 1
           then FRefs.Cell(Rows[0], 'sym') + '|' + FRefs.Cell(Rows[0], 'mode') + '|' + FRefs.Cell(Rows[0], 'rtype') + '|' +
                FRefs.Cell(Rows[0], 'xt') + '|' + FRefs.Cell(Rows[0], 'xk')
           else '<' + IntToStr(Length(Rows)) + ' rows>';
end;

procedure TDLV169ResB149Rb2Test.R149_P_Controls;
begin
  Assert.AreEqual(0, FRc, 'index exit codes');
  Assert.AreEqual('uVals.TCmd.cmdLoad|read|uVals.TCmd||', Use(R149_P1, 'read', 'cmdLoad'), 'P1 bare cmdLoad');
  Assert.AreEqual('uVals.TCmd.cmdSave|read|uVals.TCmd||', Use(R149_Q1, 'member-access', 'cmdSave'), 'P2 TCmd.cmdSave');
  Assert.AreEqual('uVals.TCmd.cmdLoad|read|uVals.TCmd||', Use(R149_Q2, 'member-access', 'cmdLoad'), 'P3 uVals.TCmd.cmdLoad');
  Assert.AreEqual('uVals.MAX_N|read|||', Use(R149_Q3, 'member-access', 'MAX_N'), 'P4 uVals.MAX_N');
  Assert.AreEqual('uVals.TBox.Count|read|uVals.TBox||', Use(R149_Q6, 'member-access', 'Count'), 'P5 TBox.Count');
  Assert.AreEqual('|||LibEnum.LIB_MAX|value', Use(R149_L5, 'read', 'LIB_MAX'), 'P6 bare LIB_MAX');
end;

procedure TDLV169ResB149Rb2Test.R149_X1_ClassConst;
begin
  Assert.AreEqual('uVals.TBox.Limit|read|uVals.TBox||', Use(R149_Q4, 'member-access', 'Limit'), 'X1 TBox.Limit');
  Assert.AreEqual('uVals.TBox.Limit|read|uVals.TBox||', Use(R149_Q5, 'member-access', 'Limit'), 'X2 uVals.TBox.Limit');
  Assert.AreEqual('uVals.TRec.R_MAX|read|uVals.TRec||', Use(R149_Q7, 'member-access', 'R_MAX'), 'X3 TRec.R_MAX');
end;

procedure TDLV169ResB149Rb2Test.R149_X4_LibraryValues;
begin
  Assert.AreEqual('|||LibEnum.TAlignK.akTop|value', Use(R149_L1, 'read', 'akTop'), 'X4 bare akTop');
  Assert.StartsWith('|||LibEnum.TAlignK.akTop|', Use(R149_L2, 'member-access', 'akTop'), 'X5 TAlignK.akTop');
  Assert.StartsWith('|||LibEnum.TAlignK.akNone|', Use(R149_L3, 'member-access', 'akNone'), 'X6 LibEnum.TAlignK.akNone');
  Assert.StartsWith('|||LibEnum.LIB_MAX|', Use(R149_L4, 'member-access', 'LIB_MAX'), 'X7 LibEnum.LIB_MAX');
end;

{ TDLV169ResBB1018B31Test }

procedure TDLV169ResBB1018B31Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169resb-b31');
  FFx.CopyFixture('tests\fixtures\v169\b1018_b_31');
  FRc:= IndexLibProj(FFx);
  FRefs:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, r.name_text AS n, COALESCE(r.external_target, '''') AS xt, ' +
    'COALESCE(r.external_kind, '''') AS xk, COALESCE(s.qualified_name, '''') AS sym ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''type_use'' AND f.path LIKE ''%uSite.pas''', SQL_LIMIT_ALL);
end;

procedure TDLV169ResBB1018B31Test.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169ResBB1018B31Test.Use(pLine: Integer; const pName: string): string;
begin
  var Rows:= FRefs.Idx(['l', IntToStr(pLine), 'n', pName]);
  Result:= if Length(Rows) = 1
           then FRefs.Cell(Rows[0], 'sym') + '|' + FRefs.Cell(Rows[0], 'xt') + '|' + FRefs.Cell(Rows[0], 'xk')
           else '<' + IntToStr(Length(Rows)) + ' rows>';
end;

procedure TDLV169ResBB1018B31Test.B31_P_Controls;
begin
  Assert.AreEqual(0, FRc, 'index exit codes');
  Assert.AreEqual('uSite.TLate||', Use(B31_T1, 'TLate'), 'P1 forward TLate');
  Assert.AreEqual('uTypes.TShared||', Use(B31_T2, 'TShared'), 'P2 TShared');
  Assert.AreEqual('uTypes.TShared||', Use(B31_T3, 'TShared'), 'P3 uTypes.TShared');
  Assert.AreEqual('uTypes.TAlias||', Use(B31_T4, 'TAlias'), 'P4 project alias');
  Assert.AreEqual('uTypes.TKinds||', Use(B31_T5, 'TKinds'), 'P5 project set');
  Assert.AreEqual('uTypes.TKind||', Use(B31_T6, 'TKind'), 'P6 project enum');
  Assert.AreEqual('uTypes.TCount||', Use(B31_T7, 'TCount'), 'P7 project subrange');
  Assert.AreEqual('uSite.TImplOnly||', Use(B31_T15, 'TImplOnly'), 'P8 implementation type');
  Assert.AreEqual('|System.TObject|type', Use(B31_T8, 'TObject'), 'P9 System.TObject');
  Assert.AreEqual('|LibTy.TLibCls|type', Use(B31_T14, 'TLibCls'), 'P10 library class');
end;

procedure TDLV169ResBB1018B31Test.B31_X1_LibraryKinds;
begin
  Assert.AreEqual('|LibTy.TColorX|type', Use(B31_T9, 'TColorX'), 'X1 library subrange');
  Assert.AreEqual('|LibTy.TFontStyles|type', Use(B31_T10, 'TFontStyles'), 'X2 library set');
  Assert.AreEqual('|LibTy.TFontStyle|type', Use(B31_T11, 'TFontStyle'), 'X3 library enum');
  Assert.AreEqual('|LibTy.TFileNameX|type', Use(B31_T12, 'TFileNameX'), 'X4 library type string');
  Assert.AreEqual('|LibTy.TCaptionX|type', Use(B31_T13, 'TCaptionX'), 'X5 library alias');
end;

procedure TDLV169ResBB1018B31Test.B31_X6_QualifiedLibraryType;
begin
  Assert.AreEqual('|LibTy.TLibCls|type', Use(B31_T17, 'TLibCls'), 'X6 LibTy.TLibCls');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ResB150Rb2cTest);
  TDUnitX.RegisterTestFixture(TDLV169ResB149Rb2Test);
  TDUnitX.RegisterTestFixture(TDLV169ResBB1018B31Test);

end.
