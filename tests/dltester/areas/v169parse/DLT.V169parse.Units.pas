unit DLT.V169parse.Units;

/// <summary>1.69 EXT169-PARSE, white-box: the parse halves of the block rows COND-EXT-ENC, COND-SEL-INACT,
/// PP-INC, INC-QNAME and FWREC-3 (.fmx), called on the engine units directly (Preprocess, Parser.Delphi13,
/// Parser.DFM) over the prep fixtures tests\fixtures\v169\*.</summary>
/// <remarks>Contract: C:\TEMP\claude\lanes\v168\EXT169-PREP\CONTRACT.txt (rows of the same names); design:
/// C:\TEMP\claude\lanes\v169\EXT169-PARSE\DESIGN.md. P* are positive controls (green before and after the lane),
/// X* the contract, S* the "nothing else changed" guards. The store halves (file_includes inactive rows,
/// pp_regions per host, decl/impl pairing across includes, form_file_id) are EXT169-STORE's and are not
/// asserted here. Category v169parse.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Preprocess / parser unit-level checks of the 1.69 parse rows.</summary>
  [TestFixture]
  [Category('v169parse')]
  TDLV169ParseUnitsTest = class
  public
    /// <summary>CS_P1 (control): the active include act.inc of HostU.pas is a probe of the run.</summary>
    [Test] procedure CS_P1_ActiveIncludeIsProbe;
    /// <summary>CS_X1: the include in the inactive PROJ_W branch (inact.inc) is reported in ScannedIncludes; act.inc is not.</summary>
    [Test] procedure CS_X1_InactiveIncludeIsScanned;
    /// <summary>PI_P1 (control): the host's own region (IFDEF HAS_Y at line 12) is in Regions and active under PROJ_Y.</summary>
    [Test] procedure PI_P1_HostRegionKept;
    /// <summary>PI_X1: with CollectIncludeRegions and PROJ_Y, popts.inc reports IFDEF PROJ_Y lines 2-4 active and its ELSE lines 4-6 inactive.</summary>
    [Test] procedure PI_X1_IncludeRegionsInHostContext;
    /// <summary>PI_X2: without PROJ_Y the same include answers the other way round (the host's defines decide).</summary>
    [Test] procedure PI_X2_IncludeRegionsFollowDefines;
    /// <summary>PI_S1: with the option off no include region is reported and the host Regions are the same as with it on.</summary>
    [Test] procedure PI_S1_OffByDefault;
    /// <summary>CE_X1: an include holding bytes that are not UTF-8 (0x81, 0x8D) is decoded like a host: no exception,
    /// OPT_A from the include is seen, the ELSE branch (CA) is the active one.</summary>
    [Test] procedure CE_X1_NonUtf8IncludeDecoded;
    /// <summary>IQ_P1 (control): Parse of incDecl.inc alone keeps the unqualified names.</summary>
    [Test] procedure IQ_P1_ParseUnqualified;
    /// <summary>IQ_X1: ParseAsInclude of incDecl.inc under uInc / interface qualifies uInc.IncProc and uInc.IncConst, section interface.</summary>
    [Test] procedure IQ_X1_DeclHalfQualified;
    /// <summary>IQ_X2: ParseAsInclude of incImpl.inc under uInc / implementation gives uInc.IncProc, section implementation.</summary>
    [Test] procedure IQ_X2_ImplHalfQualified;
    /// <summary>IQ_S1: a unit-headed file keeps its own unit name whatever host is passed.</summary>
    [Test] procedure IQ_S1_UnitHeadedIgnoresHost;
    /// <summary>FW_P1 (control): uFwVcl.dfm parses into FwVclForm and its button.</summary>
    [Test] procedure FW_P1_DfmObjects;
    /// <summary>FW_X1: the form parser claims the .fmx extension.</summary>
    [Test] procedure FW_X1_FmxExtension;
    /// <summary>FW_X2: uFwFmx.fmx parses into FwFmxForm:TFwFmxForm and Button1:TButton.</summary>
    [Test] procedure FW_X2_FmxObjects;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Preprocess.Types,
  DRagLint.Preprocess,
  DRagLint.Parser.Delphi13,
  DRagLint.Parser.DFM,
  DLT.Paths,
  DLT.WorkDir;

const
  FX_ROOT = 'tests\fixtures\v169\';
  MODE_DEFINES_ONLY = 'defines-only';
  HOST_REGION_LINE = 12;  // HostP.pas: {$IFDEF HAS_Y}
  INC_IF_LINE = 2;        // popts.inc: {$IFDEF PROJ_Y}
  INC_ELSE_LINE = 4;      // popts.inc: {$ELSE}
  INC_ENDIF_LINE = 6;     // popts.inc: {$ENDIF}

function Fx(const pRow, pName: string): string;
begin
  Result:= TDLPaths.Repo(FX_ROOT + pRow + '\' + pName);
end;

function Opts(const pBaseDir: string; const pDefines: TArray<string>; pIncRegions: Boolean): TPPOptions;
begin
  Result:= Default(TPPOptions);
  Result.Profile.Defines      := pDefines;
  Result.IncludeMode          := MODE_DEFINES_ONLY;
  Result.BaseDir              := pBaseDir;
  Result.NearSearch           := True;
  Result.CollectConditionals  := True;
  Result.CollectIncludeRegions:= pIncRegions;
end;

function Report(const pFile: string; const pOpts: TPPOptions): TPPReport;
begin
  PreprocessReport(TFile.ReadAllBytes(pFile), pOpts, Result);
end;

function EndsWithFile(const pPath, pLeaf: string): Boolean;
begin
  Result:= SameText(ExtractFileName(pPath), pLeaf);
end;

function IncRegion(const pRep: TPPReport; const pLeaf: string; pBranch: Integer; out pReg: TPPIncludeRegion): Boolean;
begin
  pReg:= Default(TPPIncludeRegion);
  for var R: TPPIncludeRegion in pRep.IncludeRegions do
    if EndsWithFile(R.Path, pLeaf) and (R.Region.Branch = pBranch) then
    begin
      pReg:= R;
      Exit(True);
    end;
  Result:= False;
end;

function HasSymbol(const pRes: TParseResult; const pQName, pSection: string): Boolean;
begin
  for var S in pRes.Symbols do
    if (S.QualifiedName = pQName) and ((pSection = '') or (S.Section = pSection)) then Exit(True);
  Result:= False;
end;

function SymbolList(const pRes: TParseResult): string;
begin
  Result:= '';
  for var S in pRes.Symbols do
    Result:= Result + S.QualifiedName + '[' + S.Section + '] ';
end;

function HasDfmObject(const pRes: TParseResult; const pName, pClass: string): Boolean;
begin
  for var O in pRes.DfmObjects do
    if SameText(O.Name, pName) and SameText(O.ClassName, pClass) then Exit(True);
  Result:= False;
end;

{ Parses one inc_qname fixture file with a fresh Delphi parser: Parse when pPlain, else ParseAsInclude under
  pHost / pSection. The object is freed here (no interface reference is ever taken). }
function ParseInc(const pLeaf, pHost, pSection: string; pPlain: Boolean): TParseResult;
begin
  var P:= TDelphi13Parser.Create;
  try
    var Src:= TFile.ReadAllBytes(Fx('inc_qname', pLeaf));
    Result:= if pPlain then P.Parse(Src, Fx('inc_qname', pLeaf)) else P.ParseAsInclude(Src, Fx('inc_qname', pLeaf), pHost, pSection);
  finally
    P.Free;
  end;
end;

{ COND-SEL-INACT }

procedure TDLV169ParseUnitsTest.CS_P1_ActiveIncludeIsProbe;
begin
  var Rep:= Report(Fx('cond_sel_inact', 'HostU.pas'), Opts(TDLPaths.Repo(FX_ROOT + 'cond_sel_inact'), [], False));
  var Found:= False;
  for var P: TPPIncludeProbe in Rep.Probes do
    if EndsWithFile(P.Path, 'act.inc') then Found:= True;
  Assert.IsTrue(Found, 'act.inc was not resolved as an active include of HostU.pas');
end;

procedure TDLV169ParseUnitsTest.CS_X1_InactiveIncludeIsScanned;
begin
  var Rep:= Report(Fx('cond_sel_inact', 'HostU.pas'), Opts(TDLPaths.Repo(FX_ROOT + 'cond_sel_inact'), [], False));
  var Inact:= False;
  var Act:= False;
  for var S: string in Rep.ScannedIncludes do
  begin
    if EndsWithFile(S, 'inact.inc') then Inact:= True;
    if EndsWithFile(S, 'act.inc') then Act:= True;
  end;
  Assert.IsTrue(Inact, 'inact.inc missing from ScannedIncludes (' + string.Join(';', Rep.ScannedIncludes) + ')');
  Assert.IsFalse(Act, 'act.inc (entered) reported as scanned');
end;

{ PP-INC }

procedure TDLV169ParseUnitsTest.PI_P1_HostRegionKept;
begin
  var Rep:= Report(Fx('pp_inc', 'HostP.pas'), Opts(TDLPaths.Repo(FX_ROOT + 'pp_inc'), ['PROJ_Y'], True));
  var Found:= False;
  for var R: TPPRegion in Rep.Regions do
    if (R.StartLine = HOST_REGION_LINE) and SameText(R.Condition, 'HAS_Y') and R.Active then Found:= True;
  Assert.IsTrue(Found, 'host region IFDEF HAS_Y@12 active not in Regions');
end;

procedure TDLV169ParseUnitsTest.PI_X1_IncludeRegionsInHostContext;
var
  B0, B1: TPPIncludeRegion;
begin
  var Rep:= Report(Fx('pp_inc', 'HostP.pas'), Opts(TDLPaths.Repo(FX_ROOT + 'pp_inc'), ['PROJ_Y'], True));
  Assert.IsTrue(IncRegion(Rep, 'popts.inc', 0, B0), 'no branch 0 of popts.inc in IncludeRegions');
  Assert.IsTrue(IncRegion(Rep, 'popts.inc', 1, B1), 'no branch 1 (ELSE) of popts.inc in IncludeRegions');
  Assert.AreEqual('PROJ_Y', B0.Region.Condition);
  Assert.AreEqual(INC_IF_LINE, B0.Region.StartLine, 'branch 0 start');
  Assert.AreEqual(INC_ELSE_LINE, B0.Region.EndLine, 'branch 0 end');
  Assert.IsTrue(B0.Region.Active, 'PROJ_Y branch must be active under PROJ_Y');
  Assert.AreEqual(INC_ELSE_LINE, B1.Region.StartLine, 'ELSE start');
  Assert.AreEqual(INC_ENDIF_LINE, B1.Region.EndLine, 'ELSE end');
  Assert.IsFalse(B1.Region.Active, 'ELSE branch must be inactive under PROJ_Y');
  Assert.AreEqual(0, B0.Entry, 'first include directive of the run');
end;

procedure TDLV169ParseUnitsTest.PI_X2_IncludeRegionsFollowDefines;
var
  B0, B1: TPPIncludeRegion;
begin
  var Rep:= Report(Fx('pp_inc', 'HostP.pas'), Opts(TDLPaths.Repo(FX_ROOT + 'pp_inc'), [], True));
  Assert.IsTrue(IncRegion(Rep, 'popts.inc', 0, B0) and IncRegion(Rep, 'popts.inc', 1, B1), 'popts.inc branches missing');
  Assert.IsFalse(B0.Region.Active, 'PROJ_Y branch must be inactive without PROJ_Y');
  Assert.IsTrue(B1.Region.Active, 'ELSE branch must be active without PROJ_Y');
end;

procedure TDLV169ParseUnitsTest.PI_S1_OffByDefault;
begin
  var Off:= Report(Fx('pp_inc', 'HostP.pas'), Opts(TDLPaths.Repo(FX_ROOT + 'pp_inc'), ['PROJ_Y'], False));
  var OnR:= Report(Fx('pp_inc', 'HostP.pas'), Opts(TDLPaths.Repo(FX_ROOT + 'pp_inc'), ['PROJ_Y'], True));
  Assert.AreEqual(0, Integer(Length(Off.IncludeRegions)), 'include regions reported with the option off');
  Assert.AreEqual(Integer(Length(OnR.Regions)), Integer(Length(Off.Regions)), 'host Regions differ with the option on');
  for var I: Integer:= 0 to High(Off.Regions) do
  begin
    Assert.AreEqual(OnR.Regions[I].StartLine, Off.Regions[I].StartLine, 'host region start differs');
    Assert.IsTrue(OnR.Regions[I].Active = Off.Regions[I].Active, 'host region active differs');
  end;
end;

{ COND-EXT-ENC }

procedure TDLV169ParseUnitsTest.CE_X1_NonUtf8IncludeDecoded;
const
  BAD_1 = $81;
  BAD_2 = $8D;
  MARK = '{ X Y }';
begin
  var Dir:= TDLWorkDir.New('v169parse-enc');
  try
    var Inc:= TFile.ReadAllBytes(Fx('cond_ext_enc', 'goodopts.inc'));
    var At:= TEncoding.ASCII.GetString(Inc).IndexOf(MARK);
    Assert.IsTrue(At >= 0, 'fixture marker missing in goodopts.inc');
    Inc[At + 2]:= BAD_1;
    Inc[At + 4]:= BAD_2;
    TFile.WriteAllBytes(TPath.Combine(Dir, 'badopts.inc'), Inc);
    var Rep: TPPReport;
    try
      Rep:= Report(Fx('cond_ext_enc', 'HostBad.pas'), Opts(Dir, [], False));
    except
      on E: Exception do
      begin
        Assert.Fail('preprocess raised on a non-UTF-8 include: ' + E.ClassName + ': ' + E.Message);
        Exit;
      end;
    end;
    var Seen:= False;
    for var C: TPPConditional in Rep.Conditionals do
      if SameText(C.Symbol, 'opt_a') then Seen:= True;
    Assert.IsTrue(Seen, 'OPT_A from badopts.inc not among the conditionals');
    var ElseActive:= False;
    for var R: TPPRegion in Rep.Regions do
      if (R.Branch = 1) and R.Active then ElseActive:= True;
    Assert.IsTrue(ElseActive, 'the ELSE branch (CA) of IFNDEF OPT_A is not active: the include''s DEFINE was lost');
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

{ INC-QNAME }

procedure TDLV169ParseUnitsTest.IQ_P1_ParseUnqualified;
begin
  var Res:= ParseInc('incDecl.inc', '', '', True);
  Assert.IsTrue(HasSymbol(Res, 'IncConst', ''), 'Parse should keep IncConst unqualified: ' + SymbolList(Res));
end;

procedure TDLV169ParseUnitsTest.IQ_X1_DeclHalfQualified;
begin
  var Res:= ParseInc('incDecl.inc', 'uInc', 'interface', False);
  Assert.IsTrue(HasSymbol(Res, 'uInc.IncConst', 'interface'), 'uInc.IncConst [interface] missing: ' + SymbolList(Res));
  Assert.IsTrue(HasSymbol(Res, 'uInc.IncProc', 'interface'), 'uInc.IncProc [interface] missing: ' + SymbolList(Res));
  Assert.IsFalse(HasSymbol(Res, 'IncConst', ''), 'unqualified IncConst still emitted: ' + SymbolList(Res));
end;

procedure TDLV169ParseUnitsTest.IQ_X2_ImplHalfQualified;
begin
  var Res:= ParseInc('incImpl.inc', 'uInc', 'implementation', False);
  Assert.IsTrue(HasSymbol(Res, 'uInc.IncProc', 'implementation'), 'uInc.IncProc [implementation] missing: ' + SymbolList(Res));
end;

procedure TDLV169ParseUnitsTest.IQ_S1_UnitHeadedIgnoresHost;
begin
  var Res:= ParseInc('uInc.pas', 'Other', 'interface', False);
  Assert.IsTrue(HasSymbol(Res, 'uInc.Outer', ''), 'uInc.Outer missing: ' + SymbolList(Res));
  Assert.IsFalse(SymbolList(Res).Contains('Other.'), 'a unit-headed file took the host name: ' + SymbolList(Res));
end;

{ FWREC-3 (.fmx) }

procedure TDLV169ParseUnitsTest.FW_P1_DfmObjects;
begin
  var P: IParser:= TDFMParser.Create;
  var Res:= P.Parse(TFile.ReadAllBytes(Fx('fwrec_3', 'uFwVcl.dfm')), Fx('fwrec_3', 'uFwVcl.dfm'));
  Assert.IsTrue(Length(Res.DfmObjects) >= 2, 'uFwVcl.dfm gave fewer than 2 objects');
end;

procedure TDLV169ParseUnitsTest.FW_X1_FmxExtension;
begin
  var P: IParser:= TDFMParser.Create;
  var Has:= False;
  for var E: string in P.FileExtensions do
    if SameText(E, '.fmx') then Has:= True;
  Assert.IsTrue(Has, 'TDFMParser.FileExtensions has no .fmx');
end;

procedure TDLV169ParseUnitsTest.FW_X2_FmxObjects;
begin
  var P: IParser:= TDFMParser.Create;
  var Res:= P.Parse(TFile.ReadAllBytes(Fx('fwrec_3', 'uFwFmx.fmx')), Fx('fwrec_3', 'uFwFmx.fmx'));
  Assert.IsTrue(HasDfmObject(Res, 'FwFmxForm', 'TFwFmxForm'), 'FwFmxForm:TFwFmxForm missing');
  Assert.IsTrue(HasDfmObject(Res, 'Button1', 'TButton'), 'Button1:TButton missing');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ParseUnitsTest);

end.
