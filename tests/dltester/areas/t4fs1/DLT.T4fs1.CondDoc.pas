unit DLT.T4fs1.CondDoc;

/// <summary>Twin of run_cond_doc.ps1 (1.67 COND-DOC, SPEC-COND-INDEX section 4): per-project notes in hover / help and the divergence line for a unit that two or more indexes compile DIFFERENTLY. I1 / I2 the instrument (a private library index + ProjA with PROJ_X + ProjB; the builds really differ), H1-H7 hover (json / md; the copied library unit and a common unit, from ProjA and from ProjB), P1 / P2 --project narrows the ANSWER, never the notes, M1 / M2 MCP get_symbol_doc, L1 LSP hover, N1-N4 controls (identical builds, one index, plain format, A/B with an old engine), W1 / W2 `document --apply` never writes the copied vendor unit but does write the common unit, R1 the real platform libraries are untouched.</summary>
/// <remarks>Same 21 checks as the runner (1:1; N4 is SKIP-ONLY without DRAGLINT_COND_OLD_EXE, as the runner). The runner was listed as realdb-blocked by a keyword match: its "library" is a scratch index of lib\ named library-Win32.sqlite, a registry fixture (DRAGLINT_TEST_BDS_REGISTRY) makes lib\ a library root, and R1 only stats the real library files (never opens them). Fixture tests\fixtures\cond_doc copied into a TC4Fx folder (DLT.T4fs1.CondCommon TCondWorld); every call is a spawned engine; the MCP / LSP probes are scripted sessions (stdin from a file). Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cond_doc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1CondDocTest = class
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
    procedure T1CondDocCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.RegularExpressions,
  DLT.Paths,  // dl:ok unused-unit-in-uses@334f -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs1.CondCommon;

const
  DivLib = 'Conditional code differs: ProjA (proj_x) | ProjB = library';
  Hover = 'hover';
  Qn = '--qname';
  FooQ = 'LibUnit.TLibThing.Foo';
  WorkQ = 'SharedUnit.TShared.Work';
  Fmt = '--format';
  DbOpt = '--db';
  AutoManifest = '{ "settings": { "conditionalCopies": "auto" } }';

/// <summary>A string array from an open array (nested array literals need typed elements).</summary>
function StrArr(const pA: array of string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pA do
    Result:= Result + [S];
end;

/// <summary>The runners' ActiveFp: the first 16-hex word of `sql` over file_build for a unit leaf.</summary>
function ActiveFp(pW: TCondWorld; const pDb, pLeaf: string): string;
begin
  var O: string:= pW.Run(['sql', '--query', 'select b.active_fp from file_build b join files f on f.id = b.file_id where f.path like ''%\' + pLeaf + '''', DbOpt, pDb]).Out;  // dl:ok sql-injection-concat@443f -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
  var M: TMatch:= TRegEx.Match(O, '\b[0-9a-f]{16}\b');
  Result:= (if M.Success then M.Value else '');
end;

/// <summary>Number of facts that start with pPrefix and (when pContains is not '') contain it (the runners' -like 'Prefix*Contains*').</summary>
function FactsLike(const pFacts: TArray<TJSONValue>; const pPrefix, pContains: string): Integer;
begin
  Result:= 0;
  for var F: TJSONValue in pFacts do
    if F.Value.StartsWith(pPrefix) and ((pContains = '') or F.Value.Substring(Length(pPrefix)).Contains(pContains)) then
      Inc(Result);
end;

/// <summary>The symbols of a note joined by ','.</summary>
function SymbolsOf(pNote: TJSONValue): string;
begin
  Result:= '';
  for var S: TJSONValue in TT4s1.Arr(pNote, 'symbols') do
    Result:= Result + (if Result = '' then '' else ',') + S.Value;
end;

/// <summary>The hover json of pArgs parsed (nil when it does not parse).</summary>
function HoverJson(pW: TCondWorld; const pArgs: array of string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pW.Run(pArgs).Out);
end;

procedure TDLT4fs1CondDocTest.SetupFixture;  // dl:ok cyclomatic-complexity@30a2 -- REVIEWED 2026-12-06 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var W: TCondWorld:= TCondWorld.Create('cond_doc');
  try
    var Root: string:= W.Root;
    W.SetManifest(AutoManifest);
    var LibDb: string:= TPath.Combine(Root, 'library-Win32.sqlite');
    var DbA: string:= TPath.Combine(Root, 'ProjA.sqlite');
    var DbB: string:= TPath.Combine(Root, 'ProjB.sqlite');
    var RL: TCondRun:= W.Run(['index', W.Lib, DbOpt, TT4fDb.Guard(LibDb)]);
    var RA: TCondRun:= W.Run(['index', '--project', TPath.Combine(W.Work, 'ProjA\ProjA.dproj'), DbOpt, TT4fDb.Guard(DbA), '--library-db', LibDb]);
    var RB: TCondRun:= W.Run(['index', '--project', TPath.Combine(W.Work, 'ProjB\ProjB.dproj'), DbOpt, TT4fDb.Guard(DbB), '--library-db', LibDb]);
    FRec.Add('I1 library + ProjA (copies=1: LibUnit) + ProjB (copies=0) indexed', (RL.Code = 0) and TRegEx.IsMatch(RA.Out, '(?m)copies=1\s*$') and TRegEx.IsMatch(RB.Out, '(?m)copies=0\s*$'),
      RL.Out + #10 + RA.Out + #10 + RB.Out);
    var FpSA: string:= ActiveFp(W, DbA, 'SharedUnit.pas');
    var FpSB: string:= ActiveFp(W, DbB, 'SharedUnit.pas');
    var FpPA: string:= ActiveFp(W, DbA, 'SharedPlain.pas');
    var FpPB: string:= ActiveFp(W, DbB, 'SharedPlain.pas');
    var FpLA: string:= ActiveFp(W, DbA, 'LibUnit.pas');
    var FpLL: string:= ActiveFp(W, LibDb, 'LibUnit.pas');
    FRec.Add('I2 the fixture builds differ: SharedUnit + LibUnit fingerprints differ, SharedPlain equal',
      (FpSA <> '') and (FpSB <> '') and (FpSA <> FpSB) and (FpPA <> '') and (FpPA = FpPB) and (FpLA <> '') and (FpLL <> '') and (FpLA <> FpLL),  // dl:ok boolean-expression-complexity@067c -- REVIEWED 2026-12-06 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
      'Shared A=' + FpSA + ' B=' + FpSB + ' Plain A=' + FpPA + ' B=' + FpPB + ' Lib A=' + FpLA + ' L=' + FpLL);
    // ---- H: hover on the copied library unit, from ProjA
    var HJ: TJSONValue:= HoverJson(W, [Hover, Qn, FooQ, Fmt, 'json', DbOpt, DbA, DbOpt, DbB, DbOpt, LibDb]);
    var HS: TJSONValue:= nil;
    var NJ: TJSONValue:= nil;
    var ShJ: TJSONValue:= nil;
    try
      FRec.Add('H1 json: conditional_divergence names ProjA (proj_x) and ProjB on the library build', TT4s1.Str(HJ, 'conditional_divergence') = DivLib);
      var PN: TArray<TJSONValue>:= TT4s1.Arr(HJ, 'project_notes');
      FRec.Add('H2 json: project_notes = ProjA (copy, current) then ProjB (library), each with its facts',
        (Length(PN) = 2) and (TT4s1.Str(PN[0], 'label') = 'ProjA') and (TT4s1.Str(PN[0], 'build') = 'copy') and SameText(TT4s1.Str(PN[0], 'current'), 'true') and  // dl:ok boolean-expression-complexity@d6f6 -- REVIEWED 2026-12-06 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
        (SymbolsOf(PN[0]) = 'proj_x') and (TT4s1.Str(PN[1], 'label') = 'ProjB') and (TT4s1.Str(PN[1], 'build') = 'library') and
        (FactsLike(TT4s1.Arr(PN[1], 'facts'), 'Called from:', 'LibRun') = 1));
      var Facts: TArray<TJSONValue>:= TT4s1.Arr(HJ, 'facts');
      FRec.Add('H3 json facts: the divergence line first, then [ProjA] / [ProjB] labelled lines',
        (HJ <> nil) and (Length(Facts) >= 3) and (Facts[0].Value = DivLib) and (FactsLike(Facts, '[ProjA] ', '') >= 1) and (FactsLike(Facts, '[ProjB] Called from:', '') = 1));  // dl:ok magic-literal@05f4 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
      var HM: string:= W.Run([Hover, Qn, FooQ, Fmt, 'md', DbOpt, DbA, DbOpt, DbB, DbOpt, LibDb]).Out;
      var CfA: string:= CondFactLine(HM, '[ProjA] Called from:');
      var CfB: string:= CondFactLine(HM, '[ProjB] Called from:');
      FRec.Add('H4 md: divergence line first; [ProjA] callers are the copy''s (XOnly, ProjA.dpr), [ProjB] the library build''s (LibRun, ProjB.dpr)',
        HM.Contains('**Analysis facts:**'#10'- ' + DivLib) and TRegEx.IsMatch(CfA, 'XOnly') and TRegEx.IsMatch(CfA, 'ProjA\.dpr') and not TRegEx.IsMatch(CfA, 'ProjB\.dpr') and  // dl:ok boolean-expression-complexity@6f80 -- REVIEWED 2026-12-06 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
        TRegEx.IsMatch(CfB, 'LibRun') and TRegEx.IsMatch(CfB, 'ProjB\.dpr') and not TRegEx.IsMatch(CfB, 'XOnly'), HM);
      var HMB: string:= W.Run([Hover, Qn, FooQ, Fmt, 'md', DbOpt, DbB, DbOpt, LibDb, DbOpt, DbA]).Out;
      FRec.Add('H5 md from ProjB: own build first (ProjB = library), ProjA''s copy listed with its define',
        HMB.Contains('- Conditional code differs: ProjB = library | ProjA (proj_x)') and TRegEx.IsMatch(CondFactLine(HMB, '[ProjB] Called from:'), 'ProjB\.dpr') and
        TRegEx.IsMatch(CondFactLine(HMB, '[ProjA] Called from:'), 'XOnly'), HMB);
      var HSm: string:= W.Run([Hover, Qn, WorkQ, Fmt, 'md', DbOpt, DbB, DbOpt, DbA]).Out;
      var SB: string:= CondFactLine(HSm, '[ProjB] Called from:');
      var SA: string:= CondFactLine(HSm, '[ProjA] Called from:');
      FRec.Add('H6 md common unit: "ProjB | ProjA (proj_x)", each project''s callers under its own label only',
        HSm.Contains('- Conditional code differs: ProjB | ProjA (proj_x)') and TRegEx.IsMatch(SB, 'ProjB\.dpr') and not TRegEx.IsMatch(SB, 'ProjA\.dpr|XWork') and
        TRegEx.IsMatch(SA, 'ProjA\.dpr') and TRegEx.IsMatch(SA, 'XWork'), HSm);
      HS:= HoverJson(W, [Hover, Qn, WorkQ, Fmt, 'json', DbOpt, DbB, DbOpt, DbA]);
      var SPN: TArray<TJSONValue>:= TT4s1.Arr(HS, 'project_notes');
      FRec.Add('H7 json common unit: project_notes ProjB (project, current) + ProjA (project, symbols proj_x)',
        (Length(SPN) = 2) and (TT4s1.Str(SPN[0], 'label') = 'ProjB') and (TT4s1.Str(SPN[0], 'build') = 'project') and (TT4s1.Str(SPN[1], 'label') = 'ProjA') and  // dl:ok boolean-expression-complexity@35a2 -- REVIEWED 2026-12-06 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
        (SymbolsOf(SPN[1]) = 'proj_x') and (TT4s1.Str(SPN[1], 'active_fp') = FpSA));
      // ---- P: --project narrows the answer, never the notes
      var DbLibEsc: string:= LibDb.Replace('\', '\\');
      W.SetManifest('{ "settings": { "conditionalCopies": "auto" }, "indexes": { "sections": [ { "name": "Library", "db": "' + DbLibEsc +
        '", "source": "registry-libraries", "platforms": ["Win32"], "include": ["lib"] }, { "name": "ProjA", "db": "' + DbA.Replace('\', '\\') +
        '", "include": ["ProjA\\ProjA.dproj"] }, { "name": "ProjB", "db": "' + DbB.Replace('\', '\\') + '", "include": ["ProjB\\ProjB.dproj"] } ] } }');
      var HP: string:= W.Run([Hover, '--project', TPath.Combine(W.Work, 'ProjB\ProjB.dproj'), Qn, WorkQ, Fmt, 'md', '--no-create']).Out;
      FRec.Add('P1 hover --project ProjB: answers from ProjB, and still lists ProjA''s notes (manifest project DB, notes only)',
        HP.Contains('- Conditional code differs: ProjB | ProjA (proj_x)') and TRegEx.IsMatch(CondFactLine(HP, '[ProjB] Called from:'), 'ProjB\.dpr') and
        TRegEx.IsMatch(CondFactLine(HP, '[ProjA] Called from:'), 'XWork'), HP);
      var QP: string:= W.Run(['query', '--name', 'XWork', '--project', TPath.Combine(W.Work, 'ProjB\ProjB.dproj'), '--no-create']).Out;
      FRec.Add('P2 control: the --project ANSWER stays narrowed (ProjB has no XWork)', not TRegEx.IsMatch(QP, 'SharedUnit\.TShared\.XWork'), QP);
      W.SetManifest(AutoManifest);
      // ---- M: MCP get_symbol_doc (help)
      var Md: string:= W.McpText([DbA, DbB, LibDb], 'get_symbol_doc', '{"qname":"' + FooQ + '"}');
      var MJ: TJSONValue:= TJSONObject.ParseJSONValue(Md);
      try
        var MPN: TArray<TJSONValue>:= TT4s1.Arr(MJ, 'project_notes');
        FRec.Add('M1 get_symbol_doc: the doc plus conditional_divergence and project_notes (ProjA copy, ProjB library) with facts',
          (TT4s1.Str(MJ, 'summary') = 'Does the library work.') and (TT4s1.Str(MJ, 'conditional_divergence') = DivLib) and (Length(MPN) = 2) and
          (FactsLike(TT4s1.Arr(MPN[0], 'facts'), 'Called from:', 'XOnly') = 1) and (FactsLike(TT4s1.Arr(MPN[1], 'facts'), 'Called from:', 'LibRun') = 1), Md);
      finally
        MJ.Free;
      end;
      var MdP: string:= W.McpText([DbA, DbB, LibDb], 'get_symbol_doc', '{"qname":"SharedPlain.PlainWork"}');
      var MJP: TJSONValue:= TJSONObject.ParseJSONValue(MdP);
      try
        FRec.Add('M2 control get_symbol_doc on a unit both builds agree on: no project_notes, no divergence key',
          (TT4s1.Str(MJP, 'summary') = 'Plain shared work, identical in every build.') and (MJP <> nil) and (MJP.FindValue('project_notes') = nil) and
          (MJP.FindValue('conditional_divergence') = nil), MdP);
      finally
        MJP.Free;
      end;
      // ---- L: LSP textDocument/hover on `S.Work` in ProjB.dpr (line 21, col 7)
      var BFile: string:= TPath.Combine(W.Work, 'ProjB\ProjB.dpr');
      var BUri: string:= 'file:///' + BFile.Replace('\', '/');
      var LR: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, W.Work, DbB, [TT4fLspReq.Note('textDocument/didOpen',
        '{"textDocument":{"uri":' + TT4fRpc.JStr(BUri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(TFile.ReadAllText(BFile)) + '}}'),
        TT4fLspReq.Req('textDocument/hover', TT4fRpc.PosParams(BUri, 20, 7))], [DbOpt, DbA, DbOpt, LibDb]);  // dl:ok magic-literal@744b -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
      try
        var LH: string:= '';
        var LV: TJSONValue:= LR.ResultOf(T4F_LSP_ID_FIRST);
        if LV is TJSONObject then
          LH:= TT4s1.Str(TJSONObject(LV).GetValue('contents'), 'value');
        FRec.Add('L1 LSP hover (md) from ProjB on S.Work: divergence line and both projects'' labelled callers',
          LH.Contains('Conditional code differs: ProjB | ProjA (proj_x)') and TRegEx.IsMatch(LH, '\[ProjB\] Called from:[^\n]*ProjB\.dpr') and
          TRegEx.IsMatch(LH, '\[ProjA\] Called from:[^\n]*XWork'), LH);
      finally
        LR.Free;
      end;
      // ---- N: controls
      var NPlain: TCondRun:= W.Run([Hover, Qn, 'SharedPlain.PlainWork', Fmt, 'json', DbOpt, DbA, DbOpt, DbB, DbOpt, LibDb]);
      NJ:= TJSONObject.ParseJSONValue(NPlain.Out);
      FRec.Add('N1 identical builds: no conditional_divergence, no project_notes, no labelled line',
        (NJ <> nil) and (NJ.FindValue('conditional_divergence') = nil) and (NJ.FindValue('project_notes') = nil) and not TRegEx.IsMatch(NPlain.Out, '\[Proj[AB]\]'), NPlain.Out);
      var NOne: TCondRun:= W.Run([Hover, Qn, FooQ, Fmt, 'md', DbOpt, DbA]);
      FRec.Add('N2 one index only: no divergence line (nothing to compare)', TRegEx.IsMatch(NOne.Out, 'Does the library work') and not TRegEx.IsMatch(NOne.Out, 'Conditional code differs'), NOne.Out);
      var NPl: TCondRun:= W.Run([Hover, Qn, FooQ, Fmt, 'plain', DbOpt, DbA, DbOpt, DbB, DbOpt, LibDb]);
      FRec.Add('N3 --format plain carries no notes (plain never builds facts)', TRegEx.IsMatch(NPl.Out, 'Foo') and not TRegEx.IsMatch(NPl.Out, 'Conditional code differs|\[Proj'), NPl.Out);
      var OldExe: string:= GetEnvironmentVariable('DRAGLINT_COND_OLD_EXE');
      if (OldExe <> '') and TFile.Exists(OldExe) then
      begin
        var Same: Boolean:= True;
        var Diff: string:= '';
        var Cmds: TArray<TArray<string>>:= [StrArr([Hover, Qn, 'SharedPlain.PlainWork', Fmt, 'json', DbOpt, DbA, DbOpt, DbB, DbOpt, LibDb]),
          StrArr([Hover, Qn, 'SharedPlain.PlainWork', Fmt, 'md', DbOpt, DbA, DbOpt, DbB, DbOpt, LibDb]), StrArr([Hover, Qn, FooQ, Fmt, 'md', DbOpt, DbA]),
          StrArr([Hover, Qn, FooQ, Fmt, 'plain', DbOpt, DbA, DbOpt, DbB, DbOpt, LibDb]), StrArr([Hover, Qn, WorkQ, Fmt, 'plain', DbOpt, DbA, DbOpt, DbB, DbOpt, LibDb])];
        for var C: TArray<string> in Cmds do
        begin
          var N: TCondRun:= W.Run(C);
          var O: TCondRun:= W.RunWith(OldExe, C);
          if (N.Out <> O.Out) or (N.Out = '') then
          begin
            Same:= False;
            Diff:= Diff + #10 + string.Join(' ', C) + #10' NEW: ' + N.Out + #10' OLD: ' + O.Out;
          end;
        end;
        FRec.Add('N4 A/B: 5 no-divergence hovers byte-identical to the pre-COND-DOC engine (and not empty)', Same, Diff);
      end
      else
        FRec.Add('N4 A/B: 5 no-divergence hovers byte-identical to the pre-COND-DOC engine (and not empty)', True, 'SKIP: no DRAGLINT_COND_OLD_EXE');
      // ---- W: document never writes the copied vendor unit
      var LibSha: string:= THashSHA2.GetHashStringFromFile(TPath.Combine(W.Lib, 'LibUnit.pas'));
      var ShSha: string:= THashSHA2.GetHashStringFromFile(TPath.Combine(W.Work, 'shared\SharedUnit.pas'));
      var WA: TCondRun:= W.Run(['document', '--project', TPath.Combine(W.Work, 'ProjA\ProjA.dproj'), DbOpt, DbA, '--apply', '--no-backup', '--document-third-party']);
      FRec.Add('W1 document --apply --document-third-party ProjA: lib\LibUnit.pas (a copy of a library unit) is byte-identical',
        THashSHA2.GetHashStringFromFile(TPath.Combine(W.Lib, 'LibUnit.pas')) = LibSha, WA.Out);
      var ShText: string:= TFile.ReadAllText(TPath.Combine(W.Work, 'shared\SharedUnit.pas'));
      FRec.Add('W2 positive control: the same run DID write the common unit (managed block with ProjA''s callers)',
        (THashSHA2.GetHashStringFromFile(TPath.Combine(W.Work, 'shared\SharedUnit.pas')) <> ShSha) and TRegEx.IsMatch(ShText, 'drag-lint:auto BEGIN') and
        TRegEx.IsMatch(ShText, 'main block \(ProjA\.dpr\)'), WA.Out);
      FRec.Add('R1 the real platform libraries are untouched (size + mtime)', W.RealLibsUntouched);
    finally
      ShJ.Free;
      NJ.Free;
      HS.Free;
      HJ.Free;
    end;
  finally
    W.Free;
  end;
end;

procedure TDLT4fs1CondDocTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1CondDocTest.T1CondDocCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CondDocCheck', ['I1 library + ProjA (copies=1: LibUnit) + ProjB (copies=0) indexed',
    'I2 the fixture builds differ: SharedUnit + LibUnit fingerprints differ, SharedPlain equal',
    'H1 json: conditional_divergence names ProjA (proj_x) and ProjB on the library build',
    'H2 json: project_notes = ProjA (copy, current) then ProjB (library), each with its facts',
    'H3 json facts: the divergence line first, then [ProjA] / [ProjB] labelled lines',
    'H4 md: divergence line first; [ProjA] callers are the copy''s (XOnly, ProjA.dpr), [ProjB] the library build''s (LibRun, ProjB.dpr)',
    'H5 md from ProjB: own build first (ProjB = library), ProjA''s copy listed with its define',
    'H6 md common unit: "ProjB | ProjA (proj_x)", each project''s callers under its own label only',
    'H7 json common unit: project_notes ProjB (project, current) + ProjA (project, symbols proj_x)',
    'P1 hover --project ProjB: answers from ProjB, and still lists ProjA''s notes (manifest project DB, notes only)',
    'P2 control: the --project ANSWER stays narrowed (ProjB has no XWork)',
    'M1 get_symbol_doc: the doc plus conditional_divergence and project_notes (ProjA copy, ProjB library) with facts',
    'M2 control get_symbol_doc on a unit both builds agree on: no project_notes, no divergence key',
    'L1 LSP hover (md) from ProjB on S.Work: divergence line and both projects'' labelled callers',
    'N1 identical builds: no conditional_divergence, no project_notes, no labelled line', 'N2 one index only: no divergence line (nothing to compare)',
    'N3 --format plain carries no notes (plain never builds facts)', 'N4 A/B: 5 no-divergence hovers byte-identical to the pre-COND-DOC engine (and not empty)',
    'W1 document --apply --document-third-party ProjA: lib\LibUnit.pas (a copy of a library unit) is byte-identical',
    'W2 positive control: the same run DID write the common unit (managed block with ProjA''s callers)', 'R1 the real platform libraries are untouched (size + mtime)']);
  TDUnitX.RegisterTestFixture(TDLT4fs1CondDocTest);

end.
