unit DLT.T4fs16.DfmGrammarCorpusAb;

/// <summary>Twin of run_dfm_grammar_corpus_ab.ps1 (150 row DF-F1): a corpus A/B for the tree-sitter-DFM grammar DLL. Every text .dfm / .fmx of a corpus (roots or manifest) plus the control files is parsed with two tree-sitter-dfm.dll builds -- A (base) and B (candidate) -- through tree-sitter.dll loaded by FULL PATH, and the verdicts OK / ERR / NOTREE / BIN / UNREAD are compared: C1 both sides classified the SAME non-empty file set, C2 POSITIVE CONTROL (each control file is ERR on A and OK on B, skipped with NoControl), C3 NO REGRESSION (every corpus file B fails, A fails too). Without a base DLL the runner is a manual harness and SKIPs.</summary>
/// <remarks>Twin of run_dfm_grammar_corpus_ab.ps1. Same arms as the runner (1:1): the SKIP arm, C1, C2 (once per control, 2 by default) and C3. The runner's child-pwsh C# worker (NativeLibrary + ts_* exports + DRagLint.Core.Encoding.EnsureUtf8Bytes rules) is ported natively: LoadLibraryEx by full path, the same exports, UTF-8 BOM stripped / UTF-16 transcoded / valid BOM-less UTF-8 unchanged / else Windows-1252, binary TPF0 (bare or behind FF 0A 00) is BIN. The runner's parameters are the environment variables DLTESTER_DFMAB_BASEDLL / _LANEDLL / _COREDLL / _ROOTS (; separated) / _MANIFEST / _CONTROLS (; separated) / _NOCONTROL (1); with no base DLL every check passes as a SKIP exactly as the runner exits 77. A missing DLL or an empty corpus fails the whole fixture (the runner's FATAL exit 2). No dcc, node or pwsh is run. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_dfm_grammar_corpus_ab.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16DfmCorpusAbTest = class
  strict private
    FRec: TC4Rec;
    FSkip: Boolean;
  public
    /// <summary>Runs the A/B once (or records the SKIP).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S16DfmAbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  Winapi.Windows,
  DLT.Paths;

const
  SkipId = 'SKIP: manual A/B harness, pass -BaseDll <A\tree-sitter-dfm.dll>';
  C1Id = 'C1 both sides classified the same * files';
  C2Id = 'C2 control *: ERR on A, OK on B';
  C3Id = 'C3 no regression: files B fails that A parsed = *';
  BomLen = 3;
  Utf8Max4 = $10FFFF;
  LoadAlteredSearchPath = $00000008;

type
  TTSNode = record
    C0, C1, C2, C3: UInt32;
    Id, Tree: Pointer;
  end;

  TFnNew = function: Pointer; cdecl;
  TFnSetLang = function(pParser, pLang: Pointer): ByteBool; cdecl;
  TFnParse = function(pParser, pOld: Pointer; pStr: PAnsiChar; pLen: UInt32): Pointer; cdecl;
  TFnRoot = function(pTree: Pointer): TTSNode; cdecl;
  TFnHasErr = function(pNode: TTSNode): ByteBool; cdecl;
  TFnDel = procedure(pTree: Pointer); cdecl;
  TFnLang = function: Pointer; cdecl;

  TVerdicts = TDictionary<string, string>;

function Export_(pLib: HMODULE; const pName: string): Pointer;  // dl:ok method-pascalcase@8580 -- REVIEWED 2026-12-09 DTEST4F: name follows the runner export helper for label parity
begin
  Result:= GetProcAddress(pLib, PChar(pName));
  if Result = nil then
    raise EArgumentException.Create('export not found: ' + pName);
end;

function LoadFull(const pPath: string): HMODULE;
begin
  Result:= LoadLibraryEx(PChar(ExpandFileName(pPath)), 0, LOAD_WITH_ALTERED_SEARCH_PATH);
  if Result = 0 then
    raise EArgumentException.Create('cannot load ' + pPath);
end;

/// <summary>DRagLint.Core.Encoding.EnsureUtf8Bytes' validity test (the runner's ValidUtf8).</summary>
function ValidUtf8(const pB: TBytes; pStart: Integer): Boolean;
begin
  var I: Integer:= pStart;  // dl:ok index-possibly-out-of-range@1c05 -- REVIEWED 2026-12-09 DTEST4F: the while loop bounds I below N and each pB[I+J] is guarded by the I + Extra >= N test before it
  var N: Integer:= Length(pB);
  while I < N do
  begin
    var B0: Integer:= pB[I];
    var Extra: Integer;
    var Cp, Min: UInt32;
    if B0 < $80 then  // dl:ok magic-literal@af24 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
    begin
      Inc(I);
      Continue;
    end
    else if (B0 >= $C2) and (B0 <= $DF) then  // dl:ok manual-inrange@7b2c, magic-literal@7b2c -- REVIEWED 2026-12-09 DTEST4F: byte-range test written as in the runner UTF-8 decode, bounds kept literal for parity; REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
    begin
      Extra:= 1;
      Cp:= B0 and $1F;  // dl:ok magic-literal@6994 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
      Min:= $80;  // dl:ok magic-literal@48de -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
    end
    else if (B0 >= $E0) and (B0 <= $EF) then  // dl:ok manual-inrange@f8d1, magic-literal@f8d1 -- REVIEWED 2026-12-09 DTEST4F: byte-range test written as in the runner UTF-8 decode, bounds kept literal for parity; REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
    begin
      Extra:= 2;
      Cp:= B0 and $0F;  // dl:ok magic-literal@0dc1 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
      Min:= $800;  // dl:ok magic-literal@9723 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
    end
    else if (B0 >= $F0) and (B0 <= $F4) then  // dl:ok manual-inrange@97e6, magic-literal@97e6 -- REVIEWED 2026-12-09 DTEST4F: byte-range test written as in the runner UTF-8 decode, bounds kept literal for parity; REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
    begin
      Extra:= 3;  // dl:ok magic-literal@5a1c -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
      Cp:= B0 and $07;  // dl:ok magic-literal@8581 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
      Min:= $10000;  // dl:ok magic-literal@bb40 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
    end
    else
      Exit(False);
    if I + Extra >= N then
      Exit(False);
    for var J: Integer:= 1 to Extra do
    begin
      var C: Integer:= pB[I + J];
      if (C and $C0) <> $80 then  // dl:ok magic-literal@035d -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
        Exit(False);
      Cp:= (Cp shl 6) or UInt32(C and $3F);  // dl:ok magic-literal@3ff3 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
    end;
    if (Cp < Min) or ((Cp >= $D800) and (Cp <= $DFFF)) or (Cp > Utf8Max4) then  // dl:ok manual-inrange@1692, magic-literal@1692 -- REVIEWED 2026-12-09 DTEST4F: byte-range test written as in the runner UTF-8 decode, bounds kept literal for parity; REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
      Exit(False);
    I:= I + Extra + 1;
  end;
  Result:= True;
end;

function ToUtf8(const pB: TBytes): TBytes;
begin
  var Ansi: TEncoding:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@73df, magic-literal@73df -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the runner literal; same value as the PowerShell runner; REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
  try
    if (Length(pB) >= BomLen) and (pB[0] = $EF) and (pB[1] = $BB) and (pB[2] = $BF) then  // dl:ok magic-literal@e227 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
    begin
      var R: TBytes:= Copy(pB, BomLen, Length(pB) - BomLen);
      Exit(if ValidUtf8(R, 0) then R else TEncoding.UTF8.GetBytes(Ansi.GetString(R)));
    end;
    if (Length(pB) >= 2) and (pB[0] = $FF) and (pB[1] = $FE) then  // dl:ok magic-literal@9a39 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
      Exit(TEncoding.UTF8.GetBytes(TEncoding.Unicode.GetString(pB, 2, Length(pB) - 2)));
    if (Length(pB) >= 2) and (pB[0] = $FE) and (pB[1] = $FF) then  // dl:ok magic-literal@0c37 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
      Exit(TEncoding.UTF8.GetBytes(TEncoding.BigEndianUnicode.GetString(pB, 2, Length(pB) - 2)));
    Result:= (if ValidUtf8(pB, 0) then pB else TEncoding.UTF8.GetBytes(Ansi.GetString(pB)));
  finally
    Ansi.Free;
  end;
end;

/// <summary>One worker run of the runner: every path of pList parsed with the grammar at pGrammar, verdict per path.</summary>
function Classify(const pCore, pGrammar: string; pList: TStrings): TVerdicts;
begin
  Result:= TVerdicts.Create(TIStringComparer.Ordinal);
  var C: HMODULE:= LoadFull(pCore);
  var G: HMODULE:= LoadFull(pGrammar);
  var NewParser: TFnNew:= TFnNew(Export_(C, 'ts_parser_new'));
  var SetLang: TFnSetLang:= Export_(C, 'ts_parser_set_language');
  var Parse: TFnParse:= Export_(C, 'ts_parser_parse_string');
  var Root: TFnRoot:= Export_(C, 'ts_tree_root_node');
  var HasErr: TFnHasErr:= Export_(C, 'ts_node_has_error');
  var DelTree: TFnDel:= Export_(C, 'ts_tree_delete');
  var Lang: TFnLang:= TFnLang(Export_(G, 'tree_sitter_dfm'));
  var P: Pointer:= NewParser();
  if not SetLang(P, Lang()) then
    raise EArgumentException.Create('ts_parser_set_language refused ' + pGrammar + ' (ABI mismatch with ' + pCore + ')');
  for var Path: string in pList do
  begin
    if Path.Trim = '' then
      Continue;
    var Verdict: string;
    try
      var Raw: TBytes:= TFile.ReadAllBytes(Path);
      if ((Length(Raw) >= 4) and (Raw[0] = Ord('T')) and (Raw[1] = Ord('P')) and (Raw[2] = Ord('F')) and (Raw[3] = Ord('0'))) or  // dl:ok boolean-expression-complexity@031a, magic-literal@031a -- REVIEWED 2026-12-09 DTEST4F: single runner condition kept as one expression for check-for-check parity; REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
        ((Length(Raw) >= 3) and (Raw[0] = $FF) and (Raw[1] = $0A) and (Raw[2] = 0)) then  // dl:ok magic-literal@7aa8 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
        Verdict:= 'BIN'
      else
      begin
        var U: TBytes:= ToUtf8(Raw);
        var T: Pointer:= Parse(P, nil, PAnsiChar(@U[0]), Length(U));
        if T = nil then
          Verdict:= 'NOTREE'
        else
        begin
          Verdict:= (if HasErr(Root(T)) then 'ERR' else 'OK');
          DelTree(T);
        end;
      end;
    except
      on EInOutError do Verdict:= 'UNREAD';
      on EFOpenError do Verdict:= 'UNREAD';
      on EReadError do Verdict:= 'UNREAD';
    end;
    Result.AddOrSetValue(Path, Verdict);
  end;
end;

function Env(const pName: string): string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_DFMAB_' + pName);
end;

function IsBad(const pVerdict: string): Boolean;
begin
  Result:= (pVerdict = 'ERR') or (pVerdict = 'NOTREE');
end;

function Verdict(pMap: TVerdicts; const pPath: string): string;
begin
  if not pMap.TryGetValue(pPath, Result) then
    Result:= '';
end;

procedure TDLT4fs16DfmCorpusAbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= Trim(Env('BASEDLL')) = '';
  if FSkip then
    Exit;
  var BaseDll: string:= Env('BASEDLL');
  var LaneDll: string:= (if Env('LANEDLL') <> '' then Env('LANEDLL') else TDLPaths.Repo('third_party\dll-win64\tree-sitter-dfm.dll'));
  var CoreDll: string:= (if Env('COREDLL') <> '' then Env('COREDLL') else TDLPaths.Repo('third_party\dll-win64\tree-sitter.dll'));
  for var Pair: TArray<string> in [['BaseDll', BaseDll], ['LaneDll', LaneDll], ['CoreDll', CoreDll]] do
    if (Trim(Pair[1]) = '') or not TFile.Exists(Pair[1]) then
      raise EFileNotFoundException.Create('FATAL: -' + Pair[0] + ' not found: ''' + Pair[1] + '''');
  var Corpus: TStringList:= TStringList.Create;
  var Controls: TStringList:= TStringList.Create;
  var Both: TStringList:= TStringList.Create;
  try
    if Env('MANIFEST') <> '' then
    begin
      for var L: string in TFile.ReadAllLines(Env('MANIFEST')) do
        if L.Trim <> '' then
          Corpus.Add(L);
    end
    else
    begin
      var Roots: TArray<string>;
      if Env('ROOTS') <> '' then  // dl:ok ifthen-to-if-expression@74b0 -- REVIEWED 2026-12-09 DTEST4F: both branches kept as in the runner so each arm maps to one runner statement
        Roots:= Env('ROOTS').Split([';'])
      else
        Roots:= TArray<string>.Create('C:\Program Files (x86)\Embarcadero\Studio\37.0\source', 'C:\Program Files (x86)\DevExpress\VCL', 'C:\Users\Public\Documents\Embarcadero\Studio\37.0\Samples');  // dl:ok hardcoded-absolute-path@d884 -- REVIEWED 2026-12-09 DTEST4F: the runner own default corpus roots, kept verbatim for parity; the twin only reads them when present
      for var R: string in Roots do
        if TDirectory.Exists(R) then
        begin
          try
            for var F: string in TDirectory.GetFiles(R, '*', TSearchOption.soAllDirectories) do
              if SameText(ExtractFileExt(F), '.dfm') or SameText(ExtractFileExt(F), '.fmx') then
                Corpus.Add(F);
          except  // dl:ok try-except-swallowed@376b -- REVIEWED 2026-12-09 DTEST4F: Get-ChildItem -ErrorAction SilentlyContinue parity: an unreadable corpus subtree is skipped exactly as the runner does
            on EInOutError do ;  // dl:ok empty-on-handler@59cd -- REVIEWED 2026-12-09 DTEST4F: Get-ChildItem -ErrorAction SilentlyContinue parity: an unreadable corpus subtree is skipped exactly as the runner does
            on EDirectoryNotFoundException do ;  // dl:ok empty-on-handler@eda5 -- REVIEWED 2026-12-09 DTEST4F: Get-ChildItem -ErrorAction SilentlyContinue parity: an unreadable corpus subtree is skipped exactly as the runner does
            on EPathTooLongException do ;  // dl:ok empty-on-handler@0b2c -- REVIEWED 2026-12-09 DTEST4F: Get-ChildItem -ErrorAction SilentlyContinue parity: an unreadable corpus subtree is skipped exactly as the runner does
          end;
        end;
    end;
    if Env('NOCONTROL') <> '1' then
    begin
      var Ctl: TArray<string>;
      if Env('CONTROLS') <> '' then  // dl:ok ifthen-to-if-expression@fccd -- REVIEWED 2026-12-09 DTEST4F: both branches kept as in the runner so each arm maps to one runner statement
        Ctl:= Env('CONTROLS').Split([';'])
      else
        Ctl:= TArray<string>.Create(TDLPaths.Repo('tests\fixtures\dfm-nonascii\FormAnsi.dfm'), TDLPaths.Repo('tests\fixtures\dfm-nonascii\FormUtf8.dfm'));
      for var C: string in Ctl do
        if C <> '' then
          Controls.Add(ExpandFileName(C));
    end;
    if Corpus.Count = 0 then
      raise EArgumentException.Create('FATAL: empty corpus (no root / manifest file found)');
    Both.AddStrings(Corpus);
    Both.AddStrings(Controls);
    var A: TVerdicts:= Classify(CoreDll, BaseDll, Both);
    var B: TVerdicts:= Classify(CoreDll, LaneDll, Both);
    try
      var Total: Integer:= Corpus.Count + Controls.Count;
      FRec.Add(C1Id, (A.Count = B.Count) and (A.Count = Total) and (Corpus.Count > 0),
        'C1 both sides classified the same ' + IntToStr(Total) + ' files: A=' + IntToStr(A.Count) + ' B=' + IntToStr(B.Count));
      var CtlOk: Boolean:= True;
      var CtlDetail: string:= '';
      for var C: string in Controls do
      begin
        var One: Boolean:= (Verdict(A, C) = 'ERR') and (Verdict(B, C) = 'OK');
        CtlOk:= CtlOk and One;
        if not One then
          CtlDetail:= CtlDetail + 'C2 control ' + ExtractFileName(C) + ': ERR on A, OK on B failed: A=' + Verdict(A, C) + ' B=' + Verdict(B, C) + '; ';
      end;
      FRec.Add(C2Id, CtlOk, CtlDetail);
      var NewFail: Integer:= 0;
      for var F: string in Corpus do
        if IsBad(Verdict(B, F)) and not IsBad(Verdict(A, F)) then
          Inc(NewFail);
      FRec.Add(C3Id, NewFail = 0, 'C3 no regression: files B fails that A parsed = ' + IntToStr(NewFail));
    finally
      A.Free;
      B.Free;
    end;
  finally
    Corpus.Free;
    Controls.Free;
    Both.Free;
  end;
end;

procedure TDLT4fs16DfmCorpusAbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16DfmCorpusAbTest.T1S16DfmAbCheck(const pId: string);
begin
  if FSkip then
  begin
    Assert.Pass('SKIP: manual A/B harness, set DLTESTER_DFMAB_BASEDLL <A\tree-sitter-dfm.dll>');
    Exit;
  end;
  if pId = SkipId then
  begin
    Assert.Pass('SKIP arm not taken: a base DLL was given');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16DfmAbCheck', [SkipId, C1Id, C2Id, C3Id]);
  TDUnitX.RegisterTestFixture(TDLT4fs16DfmCorpusAbTest);

end.
