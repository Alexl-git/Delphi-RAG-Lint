unit DLT.T4fs3.LspHoverExceptionsGuard;

/// <summary>Twin of run_lsp_hover_exceptions_guard.ps1: the exception fact in the editor (default ON, `lsp --no-exception-facts` the way back): hover and hoverBundle carry one 'Raises:' line (no-doc and doc paths), codeLens titles 'raises 2 types' / 'raises 1 type, handles 2 types' beside the caller lenses, draglint/callerCounts carries the same titles, draglint.exceptionFacts is advertised and answers the Safe sites / [] on Plain; with the switch the hover minus its Raises: line is byte for byte the OFF hover, no exception lens, and the capability is withdrawn.</summary>
/// <remarks>Same checks as the runner (1:1). Two scripted sessions (ON, and OFF with the extra argument) against a spawned private engine on a scratch fixture DB; the nine requests of each run in the runner's order (ids 11..19 here; the runner used 2..8, 10). Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_hover_exceptions_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspHoverExceptionsGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspHoverExceptionsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs3.Common;

const
  Src =
    'unit uExc;'#10#10'interface'#10#10'uses System.SysUtils;'#10#10'type'#10'  EFoo = class(Exception);'#10#10'  TWorker = class'#10'  public'#10'    procedure Risky;'#10 +
    '    /// <summary>Calls Risky and absorbs what it may raise.</summary>'#10'    procedure Safe;'#10'    procedure Plain;'#10'  end;'#10#10'implementation'#10#10 +
    'procedure TWorker.Risky;'#10'begin'#10'  if Now < 0 then raise EFoo.Create(''a'');'#10'  raise EArgumentException.Create(''b'');'#10'end;'#10#10 +
    'procedure TWorker.Safe;'#10'begin'#10'  try'#10'    Risky;'#10'  except'#10'    on E: EFoo do raise;'#10'    on EConvertError do ;'#10'  end;'#10'end;'#10#10 +
    'procedure TWorker.Plain;'#10'begin'#10'end;'#10#10'end.'#10;
  RaisesBound = 'Raises: EFoo (bound), EArgumentException (spelled)';
  IdRisky = 11;
  IdSafe = 12;
  IdPlain = 13;
  IdBundle = 14;
  IdLens = 15;
  IdCounts = 16;
  IdFactsSafe = 17;
  IdFactsPlain = 18;

/// <summary>The request params: the textDocument of pUri, plus a position at the first line matching pPattern (character = index of pWord + 1) when pPattern is not empty.</summary>
function Params(const pUri, pPattern, pWord: string): string;
begin
  Result:= '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + '}';
  if pPattern <> '' then
  begin
    var Ln: Integer:= TT4s3.LineRx(Src, pPattern);
    Result:= Result + ',"position":{"line":' + IntToStr(Ln) + ',"character":' + IntToStr(TT4s1.LineAt(Src, Ln).IndexOf(pWord) + 1) + '}';
  end;
  Result:= Result + '}';
end;

/// <summary>The scripted session: three hovers, hoverBundle, codeLens, callerCounts and two exceptionFacts commands.</summary>
function Run(pFx: TC4Fx; const pUri: string; const pExtra: array of string): TT4fRpcResult;
begin
  var LnSafe: Integer:= TT4s3.LineRx(Src, '^\s*procedure Safe;');
  var LnPlain: Integer:= TT4s3.LineRx(Src, '^\s*procedure Plain;');
  Result:= TT4fRpc.LspSession(TT3.Exe, pFx.Work, pFx.Db, [
    TT4fLspReq.Req('textDocument/hover', Params(pUri, '^procedure TWorker\.Risky;', 'Risky')),
    TT4fLspReq.Req('textDocument/hover', Params(pUri, '^procedure TWorker\.Safe;', 'Safe')),
    TT4fLspReq.Req('textDocument/hover', Params(pUri, '^procedure TWorker\.Plain;', 'Plain')),
    TT4fLspReq.Req('draglint/hoverBundle', Params(pUri, '^procedure TWorker\.Risky;', 'Risky')),
    TT4fLspReq.Req('textDocument/codeLens', Params(pUri, '', '')),
    TT4fLspReq.Req('draglint/callerCounts', Params(pUri, '', '')),
    TT4fLspReq.Req('workspace/executeCommand', '{"command":"draglint.exceptionFacts","arguments":[' + TT4fRpc.JStr(pUri) + ',' + IntToStr(LnSafe) + ']}'),
    TT4fLspReq.Req('workspace/executeCommand', '{"command":"draglint.exceptionFacts","arguments":[' + TT4fRpc.JStr(pUri) + ',' + IntToStr(LnPlain) + ']}')], pExtra);
end;

/// <summary>The markdown of a hover answer ('' when none).</summary>
function HoverMd(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= TT4s1.Str(pR.ResultOf(pId), 'contents.value');
end;

/// <summary>The lines of pMd that contain 'Raises:'.</summary>
function RaisesLines(const pMd: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pMd.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('Raises:') then
      Result:= Result + [L];
end;

/// <summary>pMd without its 'Raises:' lines, joined by LF (the runners' Strip).</summary>
function Strip(const pMd: string): string;
begin
  Result:= '';
  var First: Boolean:= True;
  for var L: string in pMd.Replace(#13#10, #10).Split([#10]) do
    if not L.Contains('Raises:') then
    begin
      Result:= Result + (if First then '' else #10) + L;
      First:= False;
    end;
end;

/// <summary>pMd on one line, for failure details.</summary>
function Flat(const pMd: string): string;
begin
  Result:= 'md=' + pMd.Replace(#13#10, ' / ').Replace(#10, ' / ');
end;

/// <summary>The command titles of the lenses starting on line pLn.</summary>
function LensTitles(pLens: TJSONValue; pLn: Integer): TArray<string>;
begin
  Result:= nil;
  for var L: TJSONValue in TT4s3.Elems(pLens) do
    if TT4s1.Str(L, 'range.start.line') = IntToStr(pLn) then
      Result:= Result + [TT4s1.Str(L, 'command.title')];
end;

/// <summary>pTitle is one of pTitles.</summary>
function HasTitle(const pTitles: TArray<string>; const pTitle: string): Boolean;
begin
  Result:= False;
  for var T: string in pTitles do
    if T = pTitle then
      Exit(True);
end;

/// <summary>The number of titles that contain 'raises' or 'handles'.</summary>
function ExcTitleCount(const pTitles: TArray<string>): Integer;
begin
  Result:= 0;
  for var T: string in pTitles do
    if T.Contains('raises') or T.Contains('handles') then
      Inc(Result);
end;

/// <summary>The titles of the callerCounts exceptions entries on line pLn.</summary>
function ExcTitle(pR: TT4fRpcResult; pLn: Integer): TArray<string>;
begin
  Result:= nil;
  for var E: TJSONValue in TT4s3.Elems(TT4s3.Path(pR.ResultOf(IdCounts), 'exceptions')) do
    if TT4s1.Str(E, 'line') = IntToStr(pLn) then
      Result:= Result + [TT4s1.Str(E, 'title')];
end;

/// <summary>The commands advertised by executeCommandProvider, joined by ','.</summary>
function Commands(pR: TT4fRpcResult): string;
begin
  Result:= ',';
  for var V: TJSONValue in TT4s3.Elems(TT4s3.Path(pR.ResultOf(1), 'capabilities.executeCommandProvider.commands')) do
    Result:= Result + V.Value + ',';
end;

procedure TDLT4fs3LspHoverExceptionsGuardTest.SetupFixture;  // dl:ok cyclomatic-complexity@afc9 -- REVIEWED 2026-12-08 DTEST4F: one flat assertion per runner check (1:1 twin); no nested logic
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-hexc');
  try
    Fx.Put('src\uExc.pas', Src);
    FRec.Add('fixture indexed', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uExc.pas'));
    var LnRisky: Integer:= TT4s3.LineRx(Src, '^\s*procedure Risky;');
    var LnSafe: Integer:= TT4s3.LineRx(Src, '^\s*procedure Safe;');
    var LnPlain: Integer:= TT4s3.LineRx(Src, '^\s*procedure Plain;');
    var On_: TT4fRpcResult:= Run(Fx, Uri, []);
    try
      var MdRisky: string:= HoverMd(On_, IdRisky);
      var MdSafe: string:= HoverMd(On_, IdSafe);
      var MdPlain: string:= HoverMd(On_, IdPlain);
      var Rl: TArray<string>:= RaisesLines(MdRisky);
      FRec.Add('H1 hover Risky (no-doc path): exactly one Raises: line', Length(Rl) = 1, 'lines=' + string.Join(' | ', Rl));
      FRec.Add('H1 hover Risky: EFoo (bound), EArgumentException (spelled), source order', MdRisky.Contains(RaisesBound), string.Join(' | ', Rl));
      FRec.Add('H1 hover Safe (doc path): Raises: EFoo (handler) -- the reraise under on E: EFoo', (Length(RaisesLines(MdSafe)) = 1) and
        MdSafe.Contains('Raises: EFoo (handler)'), Flat(MdSafe));
      FRec.Add('H1 control: the doc path really is the doc path (summary text shown)', MdSafe.Contains('absorbs what it may raise'));
      FRec.Add('H3 hover Plain: no Raises: line', (MdPlain <> '') and (Length(RaisesLines(MdPlain)) = 0), Flat(MdPlain));
      var B: TJSONValue:= On_.ResultOf(IdBundle);
      FRec.Add('H2 hoverBundle markdown carries the line', (B <> nil) and TT4s1.Str(B, 'markdown').Contains(RaisesBound));
      var BfHits: Integer:= 0;
      if B <> nil then
        for var F: TJSONValue in TT4s3.Elems(B.FindValue('model.facts')) do
          if F.Value = RaisesBound then
            Inc(BfHits);
      FRec.Add('H2 hoverBundle model facts carry the line (the IDE popup renders these)', BfHits = 1);
      var Lens: TJSONValue:= On_.ResultOf(IdLens);
      var TR: TArray<string>:= LensTitles(Lens, LnRisky);
      var TS: TArray<string>:= LensTitles(Lens, LnSafe);
      var TP: TArray<string>:= LensTitles(Lens, LnPlain);
      FRec.Add('L1 lens on Risky: raises 2 types', HasTitle(TR, 'raises 2 types'), string.Join(' | ', TR));
      FRec.Add('L1 lens on Safe: raises 1 type, handles 2 types', HasTitle(TS, 'raises 1 type, handles 2 types'), string.Join(' | ', TS));
      FRec.Add('L1 no exception lens on Plain', ExcTitleCount(TP) = 0, string.Join(' | ', TP));
      FRec.Add('L1 caller lenses still there (Risky 1 caller)', HasTitle(TR, '1 caller'), string.Join(' | ', TR));
      var Cc: TJSONValue:= On_.ResultOf(IdCounts);
      FRec.Add('C1 callerCounts has an exceptions array', (Cc <> nil) and (Cc.FindValue('exceptions') is TJSONArray), 'raw=' + (if Cc = nil then '' else Cc.ToString));
      FRec.Add('C1 callerCounts exceptions: Risky line = raises 2 types', HasTitle(ExcTitle(On_, LnRisky), 'raises 2 types'), string.Join(' | ', ExcTitle(On_, LnRisky)));
      FRec.Add('C1 callerCounts exceptions: Safe line = raises 1 type, handles 2 types', HasTitle(ExcTitle(On_, LnSafe), 'raises 1 type, handles 2 types'));
      FRec.Add('C1 callerCounts exceptions: nothing on Plain', Length(ExcTitle(On_, LnPlain)) = 0);
      var Unchanged: Integer:= 0;
      if Cc <> nil then
        for var E: TJSONValue in TT4s3.Elems(Cc.FindValue('counts')) do
          if (TT4s1.Str(E, 'line') = IntToStr(LnRisky)) and (TT4s1.Str(E, 'count') = '1') then
            Inc(Unchanged);
      FRec.Add('C1 callerCounts counts unchanged (Risky 1)', Unchanged = 1);
      var Cmds: string:= Commands(On_);
      FRec.Add('X1 executeCommandProvider advertises draglint.exceptionFacts', Cmds.Contains(',draglint.exceptionFacts,'), Cmds);
      var ELens: Integer:= 0;
      var ELensOk: Boolean:= False;
      for var L: TJSONValue in TT4s3.Elems(Lens) do
        if (TT4s1.Str(L, 'range.start.line') = IntToStr(LnSafe)) and TT4s1.Str(L, 'command.title').Contains('raises') then
        begin
          Inc(ELens);
          ELensOk:= (TT4s1.Str(L, 'command.command') = 'draglint.exceptionFacts') and (Length(TT4s1.Arr(L.FindValue('command'), 'arguments')) = 2) and
            (TT4s1.Arr(L.FindValue('command'), 'arguments')[1].Value = IntToStr(LnSafe));
        end;
      FRec.Add('X1 the exception lens runs draglint.exceptionFacts with [uri, line]', (ELens = 1) and ELensOk);
      var Xs: TArray<TJSONValue>:= TT4s3.Elems(On_.ResultOf(IdFactsSafe));
      var LnReraise: Integer:= TT4s3.LineRx(Src, '^\s*on E: EFoo do raise;');
      FRec.Add('X2 exceptionFacts on Safe: 3 rows (reraise EFoo, handles EFoo, handles EConvertError)', Length(Xs) = 3, 'rows=' + IntToStr(Length(Xs)));  // dl:ok magic-literal@154a -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      var Reraise, Convert: Integer;
      Reraise:= 0;
      Convert:= 0;
      for var X: TJSONValue in Xs do
      begin
        if TT4s1.Str(X, 'uri').EndsWith('uExc.pas') and (TT4s1.Str(X, 'line') = IntToStr(LnReraise)) and (TT4s1.Str(X, 'type') = 'EFoo') then
          Inc(Reraise);
        if (TT4s1.Str(X, 'type') = 'EConvertError') and (TT4s1.Str(X, 'action') = 'handles') then
          Inc(Convert);
      end;
      FRec.Add('X2 rows carry uri/line/action/type/via and point into the fixture', (Reraise >= 1) and (Convert = 1));
      FRec.Add('X3 exceptionFacts on Plain (no raise): [] (negative)', (On_.ErrorOf(IdFactsPlain) = nil) and (On_.ResultOf(IdFactsPlain) is TJSONArray) and
        (TJSONArray(On_.ResultOf(IdFactsPlain)).Count = 0));
      var Off: TT4fRpcResult:= Run(Fx, Uri, ['--no-exception-facts']);
      try
        var ORisky: string:= HoverMd(Off, IdRisky);
        var OSafe: string:= HoverMd(Off, IdSafe);
        FRec.Add('O1 OFF: hover still answers', ORisky.Contains('Risky'), Flat(ORisky));
        FRec.Add('O1 OFF: no Raises: line', (Length(RaisesLines(ORisky)) = 0) and (Length(RaisesLines(OSafe)) = 0));
        var RiskyOnMinus: string:= Strip(MdRisky);
        FRec.Add('O1 OFF markdown == ON markdown minus its Raises: line (Risky, no-doc)', (ORisky <> '') and (RiskyOnMinus <> MdRisky) and (RiskyOnMinus = ORisky.Replace(#13#10, #10)));
        FRec.Add('O1 OFF markdown == ON markdown minus its Raises: line (Safe, doc)', (OSafe <> '') and (Strip(MdSafe) = OSafe.Replace(#13#10, #10)));
        var OFacts: Integer:= 0;
        for var F: TJSONValue in TT4s3.Elems(TT4s3.Path(Off.ResultOf(IdBundle), 'model.facts')) do
          if F.Value.Contains('Raises:') then
            Inc(OFacts);
        FRec.Add('O1 OFF: no Raises: in bundle facts', OFacts = 0);
        FRec.Add('O1 OFF: no exception lens', ExcTitleCount(LensTitles(Off.ResultOf(IdLens), LnRisky)) + ExcTitleCount(LensTitles(Off.ResultOf(IdLens), LnSafe)) +
          ExcTitleCount(LensTitles(Off.ResultOf(IdLens), LnPlain)) = 0);
        FRec.Add('O1 OFF: caller lenses unchanged', HasTitle(LensTitles(Off.ResultOf(IdLens), LnRisky), '1 caller'));
        var OCc: TJSONValue:= Off.ResultOf(IdCounts);
        FRec.Add('O1 OFF: callerCounts exceptions = [] (counts still there)', (OCc <> nil) and (Length(TT4s3.Elems(TT4s3.Path(OCc, 'exceptions'))) = 0) and
          (Length(TT4s3.Elems(TT4s3.Path(OCc, 'counts'))) > 0));
        FRec.Add('O1 OFF: exceptionFacts answers []', (Off.ResultOf(IdFactsSafe) is TJSONArray) and (TJSONArray(Off.ResultOf(IdFactsSafe)).Count = 0));
        var OffCmds: string:= Commands(Off);
        FRec.Add('O2 OFF: executeCommandProvider does NOT advertise draglint.exceptionFacts', (Length(OffCmds) > 2) and not OffCmds.Contains(',draglint.exceptionFacts,'), OffCmds);
        FRec.Add('O2 OFF: the other commands are still advertised (showCallers, setContext)', OffCmds.Contains(',draglint.showCallers,') and
          OffCmds.Contains(',draglint.setContext,'), OffCmds);
      finally
        Off.Free;
      end;
    finally
      On_.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspHoverExceptionsGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspHoverExceptionsGuardTest.T1LspHoverExceptionsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspHoverExceptionsCheck', ['fixture indexed', 'H1 hover Risky (no-doc path): exactly one Raises: line',
    'H1 hover Risky: EFoo (bound), EArgumentException (spelled), source order', 'H1 hover Safe (doc path): Raises: EFoo (handler) -- the reraise under on E: EFoo',
    'H1 control: the doc path really is the doc path (summary text shown)', 'H3 hover Plain: no Raises: line', 'H2 hoverBundle markdown carries the line',
    'H2 hoverBundle model facts carry the line (the IDE popup renders these)', 'L1 lens on Risky: raises 2 types', 'L1 lens on Safe: raises 1 type, handles 2 types',
    'L1 no exception lens on Plain', 'L1 caller lenses still there (Risky 1 caller)', 'C1 callerCounts has an exceptions array',
    'C1 callerCounts exceptions: Risky line = raises 2 types', 'C1 callerCounts exceptions: Safe line = raises 1 type, handles 2 types',
    'C1 callerCounts exceptions: nothing on Plain', 'C1 callerCounts counts unchanged (Risky 1)', 'X1 executeCommandProvider advertises draglint.exceptionFacts',
    'X1 the exception lens runs draglint.exceptionFacts with [uri, line]', 'X2 exceptionFacts on Safe: 3 rows (reraise EFoo, handles EFoo, handles EConvertError)',
    'X2 rows carry uri/line/action/type/via and point into the fixture', 'X3 exceptionFacts on Plain (no raise): [] (negative)', 'O1 OFF: hover still answers',
    'O1 OFF: no Raises: line', 'O1 OFF markdown == ON markdown minus its Raises: line (Risky, no-doc)', 'O1 OFF markdown == ON markdown minus its Raises: line (Safe, doc)',
    'O1 OFF: no Raises: in bundle facts', 'O1 OFF: no exception lens', 'O1 OFF: caller lenses unchanged', 'O1 OFF: callerCounts exceptions = [] (counts still there)',
    'O1 OFF: exceptionFacts answers []', 'O2 OFF: executeCommandProvider does NOT advertise draglint.exceptionFacts',
    'O2 OFF: the other commands are still advertised (showCallers, setContext)']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspHoverExceptionsGuardTest);

end.
