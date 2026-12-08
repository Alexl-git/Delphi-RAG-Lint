unit DLT.T4fs3.LspHoverUnindexedFile;

/// <summary>Twin of run_lsp_hover_unindexed_file.ps1: hover, definition, references and completion in a file NO configured index contains must be answered from that file's own text (an ephemeral store put in FRONT of the library), not by a same-named library symbol: positive controls in an INDEXED file, the library-only name still resolving to the library, the stdout protocol channel staying clean, the source tree untouched, labelled unowned answers, and the same-unit inherited field fact (Writes: FOwn, FBaseField).</summary>
/// <remarks>Same 36 checks as the runner (1:1). The runner was listed as realdb-blocked by a keyword match: its "library" is a scratch library-Win64.sqlite it indexes from a fixture (DRAGLINT_CONTEXT_DEFAULTS points at a missing file), the project is a second scratch DB; no real library DB is read. Every probe is one scripted LSP session (initialize, didOpen, request, shutdown; stdin from a file; `lsp --db proj --db lib`, spawned private engine) so the raw stdout of the very reply that builds the ephemeral index can be inspected. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_hover_unindexed_file.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspHoverUnindexedFileTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every probe once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspHoverUnindexedCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs3.Common;

const
  LibSrc =
    'unit FarAwayLib;'#10'interface'#10'type'#10'  TFarAwayThing = class'#10'  public'#10'    procedure Apply(AUpdateKind: Integer);'#10'  end;'#10 +
    'procedure LibraryOnlyRoutine(AValue: Integer);'#10'implementation'#10'procedure TFarAwayThing.Apply(AUpdateKind: Integer);'#10'begin'#10'end;'#10 +
    'procedure LibraryOnlyRoutine(AValue: Integer);'#10'begin'#10'end;'#10'end.'#10;
  ProjSrc =
    'unit ProjUnit;'#10'interface'#10'type'#10'  TProjectThing = class'#10'  public'#10'    procedure ProjectOwnMethod(ACount: Integer);'#10'  end;'#10'procedure DriveProject;'#10 +
    'implementation'#10'procedure TProjectThing.ProjectOwnMethod(ACount: Integer);'#10'begin'#10'end;'#10'procedure DriveProject;'#10'var'#10'  PThing: TProjectThing;'#10'begin'#10 +
    '  PThing := TProjectThing.Create;'#10'  PThing.ProjectOwnMethod(1);'#10'end;'#10'end.'#10;
  LooseSrc =
    'unit LooseUnit;'#10#10'interface'#10#10'type'#10'  TLooseThing = class'#10'  public'#10'    procedure Apply(ALooseArg: Integer);'#10'    procedure LooseOnlyMember(AZ: Integer);'#10 +
    '  end;'#10#10'procedure DriveLoose;'#10#10'implementation'#10#10'uses'#10'  FarAwayLib;'#10#10'procedure TLooseThing.Apply(ALooseArg: Integer);'#10'begin'#10'end;'#10#10 +
    'procedure TLooseThing.LooseOnlyMember(AZ: Integer);'#10'begin'#10'end;'#10#10'procedure DriveLoose;'#10'var'#10'  LThing: TLooseThing;'#10'begin'#10 +
    '  LThing := TLooseThing.Create;'#10'  LThing.Apply(1);'#10'  LibraryOnlyRoutine(2);'#10'end;'#10#10'end.'#10;
  InhSrc =
    'unit LooseInherit;'#10#10'interface'#10#10'type'#10'  TLooseBase = class'#10'  protected'#10'    FBaseField: Integer;'#10'  end;'#10#10'  TLooseChild = class(TLooseBase)'#10'  private'#10 +
    '    FOwn: Integer;'#10'  public'#10'    /// <summary>Assigns the own field and the inherited one.</summary>'#10'    procedure WriteInherited;'#10'  end;'#10#10 +
    'implementation'#10#10'procedure TLooseChild.WriteInherited;'#10'begin'#10'  FOwn := 1;'#10'  FBaseField := 2;'#10'end;'#10#10'end.'#10;

type
  /// <summary>One probe's answer: the request result and the raw stdout.</summary>
  TProbe = record
    Raw: string;
    Replied: Boolean;
    Json: TJSONValue;
  end;

  /// <summary>The fixture context (scratch folder and the two stores).</summary>
  TCtx = record
    Fx: TC4Fx;
    ProjDb: string;
    LibDb: string;
  end;

/// <summary>One scripted session: didOpen of pFile, request (id 2) of pMethod with params pParams (a JSON object text, without the textDocument), shutdown.</summary>
function Probe(const pCtx: TCtx; const pFile, pMethod: string; const pExtra: string; pLine, pChar: Integer): TProbe;
begin
  var Uri: string:= TT4fRpc.FileUri(pFile);
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' +
      TT4fRpc.JStr(TFile.ReadAllText(pFile, TEncoding.ASCII)) + '}}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(2, pMethod, '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '},"position":{"line":' + IntToStr(pLine) + ',"character":' + IntToStr(pChar) + '}' + pExtra + '}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(3, 'shutdown', '{}'));
  var R: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, ['lsp', '--db', TT4fDb.Guard(pCtx.ProjDb), '--db', TT4fDb.Guard(pCtx.LibDb)], Stdin, pCtx.Fx.Work, True);
  try
    Result.Raw:= R.Proc.StdOut;
    Result.Replied:= R.Response(2) <> nil;
    Result.Json:= nil;
    if Result.Replied and (R.ResultOf(2) <> nil) and (R.ResultOf(2) is not TJSONNull) then
      Result.Json:= R.ResultOf(2).Clone as TJSONValue;
  finally
    R.Free;
  end;
end;

/// <summary>The hover markdown of a probe: '' for a null result, '&lt;NO REPLY&gt;' when nothing came.</summary>
function HoverMd(var pP: TProbe): string;
begin
  Result:= (if pP.Replied then TT4s1.Str(pP.Json, 'contents.value') else '<NO REPLY>');
end;

/// <summary>The uris of a Location / Location[] result.</summary>
function UriList(pJ: TJSONValue): TArray<string>;
begin
  Result:= nil;
  if pJ is TJSONArray then
    for var V: TJSONValue in TJSONArray(pJ) do
      Result:= Result + [TT4s1.Str(V, 'uri')]
  else if pJ is TJSONObject then
    Result:= [TT4s1.Str(pJ, 'uri')];
end;

/// <summary>How many of pUris end with pSuffix.</summary>
function CountLike(const pUris: TArray<string>; const pSuffix: string): Integer;
begin
  Result:= 0;
  for var U: string in pUris do
    if U.EndsWith(pSuffix) then
      Inc(Result);
end;

/// <summary>The completion item labels of a probe, ','-joined with leading/trailing commas.</summary>
function Labels(pJ: TJSONValue): string;
begin
  Result:= ',';
  if pJ is TJSONObject then
    for var V: TJSONValue in TT4s3.Elems(TJSONObject(pJ).GetValue('items')) do
      Result:= Result + TT4s1.Str(V, 'label') + ',';
end;

/// <summary>`query --name pName --db pDb --json` text.</summary>
function QueryName(pFx: TC4Fx; const pName, pDb: string): string;
begin
  Result:= TT3.Go(pFx, ['query', '--name', pName, '--db', TT4fDb.Guard(pDb), '--json']).Both;
end;

procedure TDLT4fs3LspHoverUnindexedFileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-unidx');
  SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', PChar(Fx.P('no-defaults.json')));
  try
    var Ctx: TCtx;
    Ctx.Fx:= Fx;
    Ctx.LibDb:= Fx.P('library-Win64.sqlite');
    Ctx.ProjDb:= Fx.P('proj.sqlite');
    Fx.Put('libsrc\FarAwayLib.pas', LibSrc);
    Fx.Put('projsrc\ProjUnit.pas', ProjSrc);
    Fx.Put('loose\LooseUnit.pas', LooseSrc);
    TT4s1.Idx(Fx, Fx.P('libsrc'), Ctx.LibDb);
    TT4s1.Idx(Fx, Fx.P('projsrc'), Ctx.ProjDb);
    FRec.Add('built both fixture indexes', TFile.Exists(Ctx.LibDb) and TFile.Exists(Ctx.ProjDb));
    // PC2: the premise -- the loose file is in NEITHER database
    FRec.Add('TLooseThing absent from the library index', not TRegEx.IsMatch(QueryName(Fx, 'TLooseThing', Ctx.LibDb), '"name"\s*:\s*"TLooseThing"'));
    FRec.Add('TLooseThing absent from the project index', not TRegEx.IsMatch(QueryName(Fx, 'TLooseThing', Ctx.ProjDb), '"name"\s*:\s*"TLooseThing"'));
    FRec.Add('Apply absent from the project index (as in the real report)', not TRegEx.IsMatch(QueryName(Fx, 'Apply', Ctx.ProjDb), '"name"\s*:\s*"Apply"'));
    var Loose: string:= Fx.P('loose\LooseUnit.pas');
    var CallLine: Integer:= TT4s1.Line0(LooseSrc, 'LThing.Apply(1);');
    var DeclLine: Integer:= TT4s1.Line0(LooseSrc, 'procedure TLooseThing.Apply(');
    var LibOnlyLn: Integer:= TT4s1.Line0(LooseSrc, 'LibraryOnlyRoutine(2);');
    FRec.Add('located all three probe positions', (CallLine >= 0) and (DeclLine >= 0) and (LibOnlyLn >= 0));
    var CallCol: Integer:= TT4s1.LineAt(LooseSrc, CallLine).IndexOf('Apply') + 2;
    var DeclCol: Integer:= TT4s1.LineAt(LooseSrc, DeclLine).IndexOf('.Apply') + 3;  // dl:ok magic-literal@3f6a -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    var LibOnlyCol: Integer:= TT4s1.LineAt(LooseSrc, LibOnlyLn).IndexOf('LibraryOnlyRoutine') + 4;  // dl:ok magic-literal@0a95 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    var ProjFile: string:= Fx.P('projsrc\ProjUnit.pas');
    var ProjLine: Integer:= TT4s1.Line0(ProjSrc, 'procedure TProjectThing.ProjectOwnMethod(');
    var ProjCol: Integer:= TT4s1.LineAt(ProjSrc, ProjLine).IndexOf('.ProjectOwnMethod') + 3;  // dl:ok magic-literal@c69e -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    // PC1: the owned path is untouched
    var P1: TProbe:= Probe(Ctx, ProjFile, 'textDocument/hover', '', ProjLine, ProjCol);
    var Pc1: string:= HoverMd(P1);
    FRec.Add('indexed-file hover resolves the project symbol', TRegEx.IsMatch(Pc1, 'ProjUnit\.TProjectThing\.ProjectOwnMethod'), 'got: [' + Pc1 + ']');
    FRec.Add('LSP-UNOWNED CONTROL: an owned file carries no not-in-this-project label', not Pc1.Contains('file not in this project'), 'got: [' + Pc1 + ']');
    // CASE 1: the reported shape -- a call site in the loose file
    var P2: TProbe:= Probe(Ctx, Loose, 'textDocument/hover', '', CallLine, CallCol);
    var C1: string:= HoverMd(P2);
    FRec.Add('does NOT name the far-away library class', not TRegEx.IsMatch(C1, 'FarAwayLib\.TFarAwayThing\.Apply'), 'got: [' + C1 + ']');
    FRec.Add('names the loose unit own Apply', TRegEx.IsMatch(C1, 'LooseUnit\.TLooseThing\.Apply'), 'got: [' + C1 + ']');
    FRec.Add('shows the loose parameter ALooseArg', C1.Contains('ALooseArg'), 'got: [' + C1 + ']');
    FRec.Add('LSP-UNOWNED (D2): the unowned answer is labelled (from <db>; file not in this project)', TRegEx.IsMatch(C1, '\(from [^;)]+; file not in this project\)'), 'got: [' + C1 + ']');
    // NC2: stdout hygiene, on the very reply that builds the index
    FRec.Add('no indexer progress line on the protocol channel', not TRegEx.IsMatch(P2.Raw, '->\s+\d+\s+symbols'), 'TIndexer.ReportProgress writes to stdout; stdout IS the LSP channel');
    FRec.Add('no SKIP/ERROR indexer line on the protocol channel', not TRegEx.IsMatch(P2.Raw, '(?m)^\s+(SKIP|ERROR indexing) '));
    FRec.Add('the reply was still a parseable frame', C1 <> '<NO REPLY>', 'got: [' + C1 + ']');
    // CASE 2: the declaration in the loose file
    var P3: TProbe:= Probe(Ctx, Loose, 'textDocument/hover', '', DeclLine, DeclCol);
    var C2: string:= HoverMd(P3);
    FRec.Add('declaration hover does NOT name the library class', not TRegEx.IsMatch(C2, 'FarAwayLib\.TFarAwayThing\.Apply'), 'got: [' + C2 + ']');
    FRec.Add('declaration hover names the loose Apply', TRegEx.IsMatch(C2, 'LooseUnit\.TLooseThing\.Apply'), 'got: [' + C2 + ']');
    // NC1: the library must remain reachable from the loose file
    var P4: TProbe:= Probe(Ctx, Loose, 'textDocument/hover', '', LibOnlyLn, LibOnlyCol);
    var Nc1: string:= HoverMd(P4);
    FRec.Add('library-only routine still resolves from an unindexed file', TRegEx.IsMatch(Nc1, 'FarAwayLib\.LibraryOnlyRoutine'), 'got: [' + Nc1 + ']');
    // CASE 3: nothing was written into the user's source tree
    FRec.Add('loose source byte-identical after hovering', TFile.ReadAllText(Loose, TEncoding.ASCII) = LooseSrc.Replace(#10, #13#10));
    var Strays: string:= '';
    for var F: string in TDirectory.GetFiles(Fx.P('loose')) do
      if not SameText(ExtractFileName(F), 'LooseUnit.pas') then
        Strays:= Strays + ExtractFileName(F) + ',';
    FRec.Add('no ephemeral database dropped beside the user source', Strays = '', 'found: ' + Strays);
    // DEFINITION in the unindexed file
    var Pd1: TProbe:= Probe(Ctx, ProjFile, 'textDocument/definition', '', ProjLine, ProjCol);
    var DPc: TArray<string>:= UriList(Pd1.Json);
    FRec.Add('PC: definition in an INDEXED file still resolves to that file', (Length(DPc) = 1) and DPc[0].EndsWith('ProjUnit.pas'), 'got: ' + string.Join(', ', DPc));
    var Pd2: TProbe:= Probe(Ctx, Loose, 'textDocument/definition', '', CallLine, CallCol);
    var DFix: TArray<string>:= UriList(Pd2.Json);
    FRec.Add('definition on the loose Apply resolves to the LOOSE file', (Length(DFix) > 0) and DFix[0].EndsWith('LooseUnit.pas'), 'got: ' + string.Join(', ', DFix));
    FRec.Add('definition on the loose Apply does NOT offer the library namesake', CountLike(DFix, 'FarAwayLib.pas') = 0, 'got: ' + string.Join(', ', DFix));
    FRec.Add('NC2: no indexer progress line on the protocol channel (definition path)', not TRegEx.IsMatch(Pd2.Raw, '->\s+\d+\s+symbols'),
      'a second entry point is a second chance to forget the stdout redirect');
    var Pd3: TProbe:= Probe(Ctx, Loose, 'textDocument/definition', '', LibOnlyLn, LibOnlyCol);
    var DNc: TArray<string>:= UriList(Pd3.Json);
    FRec.Add('NC: a LIBRARY-ONLY name still resolves to the library from a loose file', (Length(DNc) = 1) and DNc[0].EndsWith('FarAwayLib.pas'), 'got: ' + string.Join(', ', DNc));
    // REFERENCES in the unindexed file
    const RefCtx = ',"context":{"includeDeclaration":true}';
    var Pr1: TProbe:= Probe(Ctx, Loose, 'textDocument/references', RefCtx, CallLine, CallCol);
    var RFix: TArray<string>:= UriList(Pr1.Json);
    FRec.Add('references on the loose Apply include the LOOSE file', CountLike(RFix, 'LooseUnit.pas') >= 2, 'got: ' + string.Join(', ', RFix));
    FRec.Add('BREADTH CONTROL: references still reach the OTHER stores', CountLike(RFix, 'FarAwayLib.pas') >= 1, 'got: ' + string.Join(', ', RFix));
    var Pr2: TProbe:= Probe(Ctx, Loose, 'textDocument/references', RefCtx, LibOnlyLn, LibOnlyCol);
    var RNc: TArray<string>:= UriList(Pr2.Json);
    FRec.Add('NC: references on a library-only name keep BOTH the loose call site and the library declaration', (CountLike(RNc, 'LooseUnit.pas') >= 1) and (CountLike(RNc, 'FarAwayLib.pas') >= 1),
      'got: ' + string.Join(', ', RNc));
    // COMPLETION in the unindexed file
    var DotCol: Integer:= TT4s1.LineAt(LooseSrc, CallLine).IndexOf('.') + 1;
    var Pc2: TProbe:= Probe(Ctx, Loose, 'textDocument/completion', '', CallLine, DotCol);
    var CL: string:= Labels(Pc2.Json);
    FRec.Add('completion after the receiver dot offers the loose type members', CL.Contains(',Apply,') and CL.Contains(',LooseOnlyMember,'), 'got: ' + CL);
    var PDotLn: Integer:= TT4s1.Line0(ProjSrc, 'PThing.ProjectOwnMethod(1);');
    var Pc3: TProbe:= Probe(Ctx, ProjFile, 'textDocument/completion', '', PDotLn, TT4s1.LineAt(ProjSrc, PDotLn).IndexOf('.') + 1);
    FRec.Add('PC: completion in an INDEXED file is unaffected', Labels(Pc3.Json).Contains(',ProjectOwnMethod,'), 'got: ' + Labels(Pc3.Json));
    // INHERITED FIELD FACTS in the ephemeral store
    Fx.Put('loose2\LooseInherit.pas', InhSrc);
    var InhLine: Integer:= TT4s1.Line0(InhSrc, 'procedure TLooseChild.WriteInherited;');
    FRec.Add('located the inherited-write probe position', InhLine >= 0, 'decl=' + IntToStr(InhLine));
    var InhCol: Integer:= TT4s1.LineAt(InhSrc, InhLine).IndexOf('.WriteInherited') + 3;  // dl:ok magic-literal@452f -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    var Pi: TProbe:= Probe(Ctx, Fx.P('loose2\LooseInherit.pas'), 'textDocument/hover', '', InhLine, InhCol);
    var Inh: string:= HoverMd(Pi);
    FRec.Add('hover names the loose method itself', TRegEx.IsMatch(Inh, 'LooseInherit\.TLooseChild\.WriteInherited'), 'got: [' + Inh + ']');
    FRec.Add('PC: Writes names the OWN field FOwn', TRegEx.IsMatch(Inh, 'Writes:[^\r\n]*\bFOwn\b'), 'got: [' + Inh + ']');
    FRec.Add('Writes names the SAME-UNIT inherited field FBaseField (facts-inherited ran on the ephemeral store)', TRegEx.IsMatch(Inh, 'Writes:[^\r\n]*\bFBaseField\b'), 'got: [' + Inh + ']');
    FRec.Add('order: own field first, inherited after (spec F3)', Inh.Contains('Writes: FOwn, FBaseField'), 'got: [' + Inh + ']');
    FRec.Add('NC2: no indexer/post-pass line on the protocol channel (facts-inherited path)', not TRegEx.IsMatch(Pi.Raw, '->\s+\d+\s+symbols') and not Pi.Raw.Contains('facts-inherited'),
      'the fourth pass runs outside the stdout redirect; it must stay silent');
    var Strays2: string:= '';
    for var F: string in TDirectory.GetFiles(Fx.P('loose2')) do
      if not SameText(ExtractFileName(F), 'LooseInherit.pas') then
        Strays2:= Strays2 + ExtractFileName(F) + ',';
    FRec.Add('no ephemeral database dropped beside the second loose source', Strays2 = '', 'found: ' + Strays2);
    for var Pj: TProbe in [P1, P2, P3, P4, Pd1, Pd2, Pd3, Pr1, Pr2, Pc2, Pc3, Pi] do
      Pj.Json.Free;
  finally
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', nil);
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspHoverUnindexedFileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspHoverUnindexedFileTest.T1LspHoverUnindexedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspHoverUnindexedCheck', ['built both fixture indexes', 'TLooseThing absent from the library index', 'TLooseThing absent from the project index',
    'Apply absent from the project index (as in the real report)', 'located all three probe positions', 'indexed-file hover resolves the project symbol',
    'LSP-UNOWNED CONTROL: an owned file carries no not-in-this-project label', 'does NOT name the far-away library class', 'names the loose unit own Apply',
    'shows the loose parameter ALooseArg', 'LSP-UNOWNED (D2): the unowned answer is labelled (from <db>; file not in this project)',
    'no indexer progress line on the protocol channel', 'no SKIP/ERROR indexer line on the protocol channel', 'the reply was still a parseable frame',
    'declaration hover does NOT name the library class', 'declaration hover names the loose Apply', 'library-only routine still resolves from an unindexed file',
    'loose source byte-identical after hovering', 'no ephemeral database dropped beside the user source', 'PC: definition in an INDEXED file still resolves to that file',
    'definition on the loose Apply resolves to the LOOSE file', 'definition on the loose Apply does NOT offer the library namesake',
    'NC2: no indexer progress line on the protocol channel (definition path)', 'NC: a LIBRARY-ONLY name still resolves to the library from a loose file',
    'references on the loose Apply include the LOOSE file', 'BREADTH CONTROL: references still reach the OTHER stores',
    'NC: references on a library-only name keep BOTH the loose call site and the library declaration', 'completion after the receiver dot offers the loose type members',
    'PC: completion in an INDEXED file is unaffected', 'located the inherited-write probe position', 'hover names the loose method itself', 'PC: Writes names the OWN field FOwn',
    'Writes names the SAME-UNIT inherited field FBaseField (facts-inherited ran on the ephemeral store)', 'order: own field first, inherited after (spec F3)',
    'NC2: no indexer/post-pass line on the protocol channel (facts-inherited path)', 'no ephemeral database dropped beside the second loose source']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspHoverUnindexedFileTest);

end.
