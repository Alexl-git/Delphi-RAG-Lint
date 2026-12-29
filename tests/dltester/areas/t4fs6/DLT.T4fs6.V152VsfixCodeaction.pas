unit DLT.T4fs6.V152VsfixCodeaction;

/// <summary>Twin of run_v152_VSFIX_codeaction.ps1 (1.52 lane VSFIX): the "Fix with drag-lint" code actions. initialize lists the code action kind
/// source.fixAll.drag-lint; on a fixable finding the server offers "Fix: mixed-case-hex" (unchanged), "drag-lint: fix all mixed-case-hex in file"
/// (quickfix, only when the file holds 2+ of that rule) and "drag-lint: fix all fixable in file" (source.fixAll.drag-lint) whose edit fixes EVERY
/// fixable finding of the file (the client's context.diagnostics is range-filtered, so the server recomputes file-wide); context.only
/// source.fixAll on a quiet line still offers it; positive controls: a single-instance rule has no "fix all <rule>" title and a quiet line without
/// `only` has no fix-all title. The extension side (package.json contributes.menus, command titles, registerCommand in extension.js) is checked as
/// static text.</summary>
/// <remarks>25 tests (the runner's Check lines; the per-menu-item "command is declared" checks are one id per menu command of the current
/// package.json: editor/context fixFinding + fixAllInFile, problems/context fixFinding). Scripted `lsp --db --full-rules` sessions on a scratch
/// fixture; the edits are applied in Delphi exactly as the runner's ApplyAll; the re-lint is `lint --json`. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_VSFIX_codeaction.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6V152VsfixCodeactionTest = class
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
    procedure T1V152VsfixCodeactionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common;

const
  ID_IDX = 'fixture indexed';
  ID_KIND = 'initialize lists source.fixAll.drag-lint';
  ID_TWO = 'fixture: two mixed-case-hex findings published';
  ID_FIX = 'Fix: mixed-case-hex still offered (unchanged title)';
  ID_RULE = 'fix all <rule> in file offered (2 findings)';
  ID_RULEK = 'fix all <rule>: kind quickfix';
  ID_POSSIBLE = 'a possible fix says so in its title';
  ID_NOPOSSIBLE = 'a possible fix is in no fix-all action, the certain one of the file is';
  ID_POSR = 'POSITIVE CONTROL: single-instance rule has no fix-all-rule title';
  ID_ALL = 'fix all fixable in file offered';
  ID_ALLK = 'fix all fixable: kind source.fixAll.drag-lint';
  ID_E3 = 'fix all fixable: edits cover every fixable finding (3)';
  ID_HEX = 'fix all fixable: both hex literals upper-cased';
  ID_LEN = 'fix all fixable: length compare rewritten';
  ID_ONLY = 'fix all <rule>: only that rule changed';
  ID_GONE = 're-lint: the three findings are gone';
  ID_QUIET = 'quiet line, no only: no fix-all action';
  ID_SRC = 'only=source.fixAll on a quiet line: fix-all source action offered';
  ID_SRCK = 'only=source.fixAll: kind source.fixAll.drag-lint';
  ID_MEC = 'menus.editor/context has a drag-lint fix entry';
  ID_MEC1 = 'menus.editor/context command dragLint.fixFinding is declared';
  ID_MEC2 = 'menus.editor/context command dragLint.fixAllInFile is declared';
  ID_MPC = 'menus.problems/context has a drag-lint fix entry';
  ID_MPC1 = 'menus.problems/context command dragLint.fixFinding is declared';
  ID_TITLE = 'command title is "Fix with drag-lint"';
  ID_NEG = 'POSITIVE CONTROL: a command that is not declared fails the declared check';
  ID_REG = 'extension.js registers both fix commands';
  PKG_PATH = 'editors\vscode\drag-lint\package.json';
  EXT_PATH = 'editors\vscode\drag-lint\extension.js';
  HEX_COUNT = 2;
  EDIT_COUNT = 3;
  FIX_ALL_TITLE = 'drag-lint: fix all fixable in file';
  RULE_ALL_TITLE = 'drag-lint: fix all mixed-case-hex in file';
  FIX_SRC = 'unit uFx;'#10#10'interface'#10#10'function Probe(const S: string): Integer;'#10#10'implementation'#10#10'function Probe(const S: string): Integer;'#10 +
    'begin'#10'  Result:= $Ff;'#10'  if Length(S) = 0 then Result:= $aB;'#10'end;'#10#10'end.'#10;

type
  /// <summary>One fixture session: the uri, the text and the db.</summary>
  TCtx = record
    Fx: TC4Fx;
    Uri: string;
    Db: string;
    Body: string;
  end;

function OpenFrame(const pCtx: TCtx): string;
begin
  Result:= TS4.Open(pCtx.Uri, pCtx.Body);
end;

/// <summary>The runners' ActionFrame: a codeAction request frame for line pLine with the given diagnostics (raw JSON array) and optional only kind.</summary>
function ActionFrame(const pCtx: TCtx; pId, pLine: Integer; const pDiagsJson, pOnly: string): string;
begin
  var Cx: string:= '{"diagnostics":' + pDiagsJson + (if pOnly = '' then '' else ',"only":["' + pOnly + '"]') + '}';
  Result:= TT4fRpc.Frame(TT4fRpc.Msg(pId, 'textDocument/codeAction', '{"textDocument":{"uri":' + TT4fRpc.JStr(pCtx.Uri) +
    '},"range":{"start":{"line":' + IntToStr(pLine) + ',"character":0},"end":{"line":' + IntToStr(pLine) + ',"character":0}},"context":' + Cx + '}'));
end;

function Session(const pCtx: TCtx; const pFrames: array of string): TT4fRpcResult;
begin
  var S: string:= TS4.Hdr;
  for var F: string in pFrames do
    S:= S + F;  // dl:ok concat-in-loop@180e -- REVIEWED 2026-12-08 DTEST4F: a short failure-detail string, at most a few iterations
  S:= S + TS4.Tail(2);
  Result:= TS4.Lsp(pCtx.Fx, ['--db', TT4fDb.Guard(pCtx.Db), '--full-rules'], S);
end;

/// <summary>The action objects of reply pId (empty when none).</summary>
function Actions(pR: TT4fRpcResult; pId: Integer): TArray<TJSONObject>;
begin
  Result:= nil;
  var V: TJSONValue:= pR.ResultOf(pId);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if E is TJSONObject then
        Result:= Result + [TJSONObject(E)];
end;

function Titles(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '';
  for var A: TJSONObject in Actions(pR, pId) do
    Result:= Result + (if Result = '' then '' else ' | ') + A.GetValue<string>('title', '');
end;

function ActOf(pR: TT4fRpcResult; pId: Integer; const pTitle: string): TJSONObject;
begin
  Result:= nil;
  for var A: TJSONObject in Actions(pR, pId) do
    if A.GetValue<string>('title', '') = pTitle then
      Exit(A);
end;

function KindOf(pA: TJSONObject): string;
begin
  Result:= (if pA = nil then '' else pA.GetValue<string>('kind', ''));
end;

/// <summary>The edits (objects) of an action for the document uri.</summary>
function EditsOf(pA: TJSONObject; const pUri: string): TArray<TJSONObject>;
begin
  Result:= nil;
  if pA = nil then
    Exit;
  var Ch: TJSONValue:= pA.GetValue<TJSONValue>('edit.changes', nil);
  var Arr: TJSONValue:= (if Ch is TJSONObject then TJSONObject(Ch).GetValue(pUri) else nil);
  if Arr is TJSONArray then
    for var E: TJSONValue in TJSONArray(Arr) do
      Result:= Result + [TJSONObject(E)];
end;

/// <summary>The runners' ApplyAll: the edits applied from the last line / column backwards onto the CRLF lines of pText.</summary>
function ApplyAll(const pText: string; const pEdits: TArray<TJSONObject>): string;
begin
  var Ls: TArray<string>:= pText.Split([#13#10]);
  var L: TList<TJSONObject>:= TList<TJSONObject>.Create;
  try
    L.AddRange(pEdits);
    L.Sort(TComparer<TJSONObject>.Construct(
      function(const pA, pB: TJSONObject): Integer
      begin
        var LA: Integer:= pA.GetValue<Integer>('range.start.line');
        var LB: Integer:= pB.GetValue<Integer>('range.start.line');
        Result:= (if LA <> LB then LB - LA else pB.GetValue<Integer>('range.start.character') - pA.GetValue<Integer>('range.start.character'));
      end));
    for var E: TJSONObject in L do
    begin
      var Ln: Integer:= E.GetValue<Integer>('range.start.line');
      Ls[Ln]:= Ls[Ln].Substring(0, E.GetValue<Integer>('range.start.character')) + E.GetValue<string>('newText', '') +
        Ls[Ln].Substring(E.GetValue<Integer>('range.end.character'));
    end;
  finally
    L.Free;
  end;
  Result:= string.Join(#13#10, Ls);
end;

function LineOf(const pText, pNeedle: string): Integer;
begin
  Result:= -1;
  var Ls: TArray<string>:= pText.Split([#13#10]);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pNeedle) then
      Exit(I);
end;

/// <summary>True when the declared command list of package.json holds pCmd.</summary>
function Declared(pPkg: TJSONObject; const pCmd: string): Boolean;
begin
  Result:= False;
  var C: TJSONArray:= pPkg.GetValue<TJSONArray>('contributes.commands', nil);
  if C <> nil then
    for var E: TJSONValue in C do
      if E.GetValue<string>('command', '') = pCmd then
        Exit(True);
end;

procedure MenuChecks(pRec: TC4Rec; pPkg: TJSONObject; const pMenu, pIdHas: string);
begin
  var Items: TJSONArray:= pPkg.GetValue<TJSONArray>('contributes.menus.' + pMenu, nil);
  var Fix: Boolean:= False;
  if Items <> nil then
    for var E: TJSONValue in Items do
      if E.GetValue<string>('command', '').StartsWith('dragLint.fix') then
        Fix:= True;
  pRec.Add(pIdHas, Fix);
  if Items <> nil then
    for var E: TJSONValue in Items do
    begin
      var Cmd: string:= E.GetValue<string>('command', '');
      pRec.Add('menus.' + pMenu + ' command ' + Cmd + ' is declared', Declared(pPkg, Cmd));
    end;
end;

{ 2.7: the light bulb offers a possible fix as such, and no fix-all writes it. }
procedure PossibleFixChecks(pRec: TC4Rec; const pCtx: TCtx);
const
  SRC = 'unit uFy;'#13#10'interface'#13#10'function One(P, Q: PChar): string;'#13#10'implementation'#13#10'uses System.SysUtils;'#13#10
    + 'function One(P, Q: PChar): string;'#13#10'begin'#13#10'  Result:= StrPas(P);'#13#10'  Result:= Result + StrPas(Q) + IntToStr($Ff);'#13#10
    + 'end;'#13#10'end.'#13#10;
  RULE = 'deprecated-rtl-function';
begin
  pCtx.Fx.Put('src\uFy.pas', SRC);
  pCtx.Fx.Put('drag-lint-lint.json', '{ "enabled": ["' + RULE + '"] }'); { OFF by default since 2.12 }
  var Ctx: TCtx:= pCtx;
  Ctx.Body:= SRC;
  Ctx.Uri:= TS4.Uri(Ctx.Fx.P('src\uFy.pas'));
  TS2.Index(Ctx.Fx, Ctx.Fx.P('src'), Ctx.Db);
  var First: TT4fRpcResult:= Session(Ctx, [OpenFrame(Ctx)]);
  var Hit: string:= '';
  try
    var Diags: TArray<TJSONObject>:= TS4.LastDiags(First, '');
    for var D: TJSONObject in Diags do
      if (Hit = '') and (D.GetValue<string>('code', '') = RULE) then Hit:= D.ToJSON;
    TS4.FreeAll(Diags);
  finally
    First.Free;
  end;
  var R: TT4fRpcResult:= Session(Ctx, [OpenFrame(Ctx), ActionFrame(Ctx, 11, LineOf(SRC, 'StrPas(P)'), '[' + Hit + ']', '')]);
  try
    var Seen: string:= Titles(R, 11);
    pRec.Add(ID_POSSIBLE, Seen.Contains('Fix: ' + RULE + ' (possible fix: '), Seen);
    var All: string:= ApplyAll(SRC, EditsOf(ActOf(R, 11, FIX_ALL_TITLE), Ctx.Uri));
    pRec.Add(ID_NOPOSSIBLE, (not Seen.Contains('fix all ' + RULE)) and All.Contains('$FF') and All.Contains('StrPas(P)') and All.Contains('StrPas(Q)'),
      Seen + ' ' + All);
  finally
    R.Free;
  end;
end;

procedure TDLT4fs6V152VsfixCodeactionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6vf');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('src\uFx.pas', FIX_SRC);
    Fx.Put('drag-lint-lint.json', '{ "enabled": ["length-zero-compare"] }'); { OFF by default since 2.12 }
    var Ctx: TCtx;
    Ctx.Fx:= Fx;
    Ctx.Db:= TT4fDb.Guard(Fx.P('fx.sqlite'));
    Ctx.Body:= TFile.ReadAllText(Fx.P('src\uFx.pas'), TEncoding.ASCII);
    Ctx.Uri:= TS4.Uri(Fx.P('src\uFx.pas'));
    TS2.Index(Fx, Fx.P('src'), Ctx.Db);
    FRec.Add(ID_IDX, FileExists(Ctx.Db));
    var First: TT4fRpcResult:= Session(Ctx, [OpenFrame(Ctx)]);
    try
      var Caps: TJSONValue:= First.ResultOf(1);
      FRec.Add(ID_KIND, (Caps is TJSONObject) and (Caps.GetValue<TJSONValue>('capabilities.codeActionProvider.codeActionKinds') <> nil) and
        Caps.GetValue<TJSONValue>('capabilities.codeActionProvider.codeActionKinds').ToJSON.Contains('source.fixAll.drag-lint'));
      var Diags: TArray<TJSONObject>:= TS4.LastDiags(First, '');
      var HexLine: Integer:= LineOf(Ctx.Body, 'Result:= $Ff');
      var Hex: Integer:= 0;
      var One: string:= '[';
      for var D: TJSONObject in Diags do
        if D.GetValue<string>('code', '') = 'mixed-case-hex' then
        begin
          Inc(Hex);
          // the client range-filters context.diagnostics: only the finding on the requested line
          if D.GetValue<Integer>('range.start.line') = HexLine then
            One:= One + (if One = '[' then '' else ',') + D.ToJSON;
        end;
      One:= One + ']';
      TS4.FreeAll(Diags);
      FRec.Add(ID_TWO, Hex = HEX_COUNT, 'count=' + IntToStr(Hex));
      var R: TT4fRpcResult:= Session(Ctx, [OpenFrame(Ctx), ActionFrame(Ctx, 11, HexLine, One, '')]);
      try
        FRec.Add(ID_FIX, ActOf(R, 11, 'Fix: mixed-case-hex') <> nil, Titles(R, 11));  // dl:ok magic-literal@b08b -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        var RuleAll: TJSONObject:= ActOf(R, 11, RULE_ALL_TITLE);  // dl:ok magic-literal@16b9 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        FRec.Add(ID_RULE, RuleAll <> nil);
        FRec.Add(ID_RULEK, (RuleAll <> nil) and (KindOf(RuleAll) = 'quickfix'));
        FRec.Add(ID_POSR, not Titles(R, 11).Contains('drag-lint: fix all length-zero-compare in file'));  // dl:ok magic-literal@e6ee -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        var All: TJSONObject:= ActOf(R, 11, FIX_ALL_TITLE);  // dl:ok magic-literal@834c -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        FRec.Add(ID_ALL, All <> nil);
        FRec.Add(ID_ALLK, (All <> nil) and (KindOf(All) = 'source.fixAll.drag-lint'));
        if All <> nil then
        begin
          var Edits: TArray<TJSONObject>:= EditsOf(All, Ctx.Uri);
          FRec.Add(ID_E3, Length(Edits) = EDIT_COUNT, 'edits=' + IntToStr(Length(Edits)));
          var Applied: string:= ApplyAll(Ctx.Body, Edits);
          FRec.Add(ID_HEX, Applied.Contains('$FF') and Applied.Contains('$AB'), Applied);
          FRec.Add(ID_LEN, Applied.Contains('if S = '''''), Applied);
          if RuleAll <> nil then
          begin
            var HexOnly: string:= ApplyAll(Ctx.Body, EditsOf(RuleAll, Ctx.Uri));
            FRec.Add(ID_ONLY, HexOnly.Contains('$FF') and HexOnly.Contains('$AB') and HexOnly.Contains('Length(S) = 0'), HexOnly);
          end;
          // fixed means gone: re-lint of the applied text
          var Copy: string:= Fx.P('src2\applied.pas');
          TDirectory.CreateDirectory(Fx.P('src2'));
          TFile.WriteAllText(Copy, Applied, TEncoding.ASCII);
          var Rel: string:= TS2.Txt(Fx, ['lint', Copy, '--db', Ctx.Db, '--json']);
          var Left: Integer:= TS6.Count(Rel, '"rule"\s*:\s*"(mixed-case-hex|length-zero-compare)"');
          FRec.Add(ID_GONE, Left = 0, 'left=' + IntToStr(Left));
        end;
      finally
        R.Free;
      end;
      var Quiet: Integer:= LineOf(Ctx.Body, 'begin');
      var Rq: TT4fRpcResult:= Session(Ctx, [OpenFrame(Ctx), ActionFrame(Ctx, 12, Quiet, '[]', '')]);
      try
        FRec.Add(ID_QUIET, not Titles(Rq, 12).Contains('fix all'), Titles(Rq, 12));  // dl:ok magic-literal@5037 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      finally
        Rq.Free;
      end;
      PossibleFixChecks(FRec, Ctx);
      var Ro: TT4fRpcResult:= Session(Ctx, [OpenFrame(Ctx), ActionFrame(Ctx, 13, Quiet, '[]', 'source.fixAll')]);
      try
        var Src: TJSONObject:= ActOf(Ro, 13, FIX_ALL_TITLE);  // dl:ok magic-literal@32bf -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        FRec.Add(ID_SRC, Src <> nil, Titles(Ro, 13));  // dl:ok magic-literal@31dd -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        FRec.Add(ID_SRCK, KindOf(Src) = 'source.fixAll.drag-lint');
      finally
        Ro.Free;
      end;
    finally
      First.Free;
    end;
    // (extension) package.json contributes.menus
    var Pkg: TJSONObject:= TJSONObject.ParseJSONValue(TS6.Repo(PKG_PATH)) as TJSONObject;
    try
      if Pkg <> nil then
      begin
        MenuChecks(FRec, Pkg, 'editor/context', ID_MEC);
        MenuChecks(FRec, Pkg, 'problems/context', ID_MPC);
        var Cmds: TJSONArray:= Pkg.GetValue<TJSONArray>('contributes.commands', nil);
        var Title: string:= '';
        if Cmds <> nil then
          for var E: TJSONValue in Cmds do
            if E.GetValue<string>('command', '') = 'dragLint.fixFinding' then
              Title:= E.GetValue<string>('title', '');
        FRec.Add(ID_TITLE, Title = 'Fix with drag-lint', Title);
        FRec.Add(ID_NEG, not Declared(Pkg, 'dragLint.noSuchCommand'));
      end;
    finally
      Pkg.Free;
    end;
    var Ext: string:= TS6.Repo(EXT_PATH);
    FRec.Add(ID_REG, Ext.Contains('registerCommand(''dragLint.fixFinding''') and Ext.Contains('registerCommand(''dragLint.fixAllInFile'''));
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6V152VsfixCodeactionTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6V152VsfixCodeactionTest.T1V152VsfixCodeactionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1V152VsfixCodeactionCheck', [ID_IDX, ID_KIND, ID_TWO, ID_FIX, ID_RULE, ID_RULEK, ID_POSR, ID_ALL, ID_ALLK, ID_E3, ID_HEX, ID_LEN, ID_ONLY, ID_GONE,
    ID_QUIET, ID_SRC, ID_SRCK, ID_MEC, ID_MEC1, ID_MEC2, ID_MPC, ID_MPC1, ID_TITLE, ID_NEG, ID_REG, ID_POSSIBLE,
    ID_NOPOSSIBLE]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6V152VsfixCodeactionTest);

end.
