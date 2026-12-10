unit DLT.T4fs4.LspRenameGuard;

/// <summary>Twin of run_lsp_rename_guard.ps1 (B3, spec 2026-05-29-v024-rename-design.md): `textDocument/prepareRename` and `textDocument/rename`
/// are answered and initialize advertises renameProvider.prepareProvider; a rename is a WorkspaceEdit with 5 TextEdits in one uri (declaration
/// NAME token, 3 calls, implementation header; same count as the CLI `rename --json`), a case-only and a lower-case new name are not errors, a
/// zero-ref field gets 1 edit; refusals reply -32803 (reserved word, existing sibling, non-identifier, whitespace), malformed params -32602 /
/// null; the server writes nothing; a declaration or reference moved on disk after indexing is refused "out of date"; S7 a non-ASCII character
/// earlier on the line must not make rename refuse and the UTF-16 column maps to the byte column.</summary>
/// <remarks>42 tests, 1:1 with the runner's Check lines (the runner's three -32602 checks differ by id). Scripted `lsp --db` sessions through
/// TT4fRpc.LspSession (ids 11.. / 2); DRAGLINT_RENAME_TEST_UNGATED=1 around the whole fixture as the runner (no library in these fixtures). The
/// cp1252 fixture is written as bytes. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_rename_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspRenameGuardTest = class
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
    procedure T1LspRenameGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_IDX = 'fixture indexed';
  ID_CAPS = 'initialize advertises renameProvider.prepareProvider';
  ID_ANS = 'the methods answered (not -32601)';
  ID_PR0 = 'prepareRename on whitespace answers null';
  ID_PR1 = 'prepareRename on Compute: placeholder Compute';
  ID_PR2 = 'prepareRename range is the Compute token';
  ID_FIELD = 'rename of a zero-ref field: exactly 1 edit at its declaration';
  ID_BEGIN = 'rename to begin: error -32803 naming reserved';
  ID_INIT = 'rename to an existing sibling (Init): error -32803';
  ID_BAD = 'rename to a non-identifier (1bad): error -32803';
  ID_WS = 'rename on whitespace: error -32803';
  ID_MAL = 'rename with a non-object textDocument/position or none: error -32602 (id %d)';
  ID_PRMAL = 'prepareRename with malformed params answers null';
  ID_APPLY = 'applying the edits back-to-front yields the fixture with Compute renamed to Calc';
  ID_RO1 = 'server wrote nothing: fixture bytes unchanged';
  ID_RO2 = 'server wrote nothing: no .bak file';
  ID_STALE1 = 'rename after the declaration moved sideways on disk: refused -32803 "out of date"';
  ID_STALE2 = 'rename after a ref moved on disk: refused -32803 "out of date"';
  ID_S7A = 'S7: rename succeeds when a non-ASCII char precedes the name on a call line';
  ID_S7B = 'S7: the call-line edit is at the UTF-16 column of Foo';
  ID_S7C = 'S7: prepareRename with the cursor on the last letter after non-ASCII chars answers the Foo token';
  ID_S7D = 'S7: rename with the cursor on the last letter after non-ASCII chars succeeds';
  CODE_REFUSED = -32803;
  CODE_PARAMS = -32602;
  NAME_LEN = 7;
  FIXTURE = '''
    unit Calls;

    interface

    type
      TWidget = class
      private
        FUnused: Integer;
      public
        procedure Init;
        function Compute(AValue: Integer): Integer;
      end;

    implementation

    procedure TWidget.Init;
    begin
      Compute(10);
      Self.Compute(20);
    end;

    function TWidget.Compute(AValue: Integer): Integer;
    var
      Tmp: Integer;
    begin
      Tmp := AValue * 2;
      WriteLn('hi');
      Result := Tmp + Compute(0);
    end;

    end.
    ''';

/// <summary>The runners' LineOf: first line index (0-based) at or after pFrom whose text matches pPattern (case-insensitive), -1 when none.</summary>
function LineOf(const pLines: TArray<string>; const pPattern: string; pFrom: Integer = 0): Integer;
begin
  Result:= -1;
  for var I: Integer:= pFrom to High(pLines) do
    if TS2.Rx(pLines[I], pPattern) then
      Exit(I);
end;

/// <summary>The runners' ColOf: 0-based character of the WHOLE word pWord on line pLn, searching from pFrom; -1 when absent.</summary>
function ColOf(const pLines: TArray<string>; pLn: Integer; const pWord: string; pFrom: Integer = 0): Integer;
begin
  var M: TMatch:= TRegEx.Match(pLines[pLn].Substring(pFrom), '\b' + pWord + '\b', [roIgnoreCase]);  // dl:ok index-possibly-out-of-range@55c7 -- REVIEWED 2026-12-08 DTEST4F: the index comes from the fixture lines the same routine just located
  Result:= (if M.Success then pFrom + M.Index - 1 else -1);  // TMatch.Index is 1-based
end;

/// <summary>The textDocument/rename or prepareRename request for a position (newName '' = none).</summary>
function PosReq(const pMethod, pUri: string; pLine, pCol: Integer; const pNewName: string): TT4fLspReq;
begin
  var P: string:= TT4fRpc.PosParams(pUri, pLine, pCol);
  if pNewName <> '' then
    P:= P.Substring(0, P.Length - 1) + ',"newName":' + TT4fRpc.JStr(pNewName) + '}';
  Result:= TT4fLspReq.Req(pMethod, P);
end;

/// <summary>The edits of a WorkspaceEdit (pUris receives the changed uris).</summary>
function EditsOf(pWe: TJSONValue; out pUris: TArray<string>): TArray<TJSONObject>;
begin
  Result:= nil;
  pUris:= nil;
  if pWe is not TJSONObject then
    Exit;
  var Ch: TJSONObject:= TJSONObject(pWe).GetValue<TJSONObject>('changes', nil);
  if Ch = nil then
    Exit;
  for var P: TJSONPair in Ch do
  begin
    pUris:= pUris + [P.JsonString.Value];
    for var V: TJSONValue in (P.JsonValue as TJSONArray) do
      Result:= Result + [V as TJSONObject];
  end;
end;

/// <summary>True when request pId was answered with an error of pCode.</summary>
function IsErr(pR: TT4fRpcResult; pId, pCode: Integer): Boolean;
begin
  var E: TJSONObject:= pR.ErrorOf(pId);
  Result:= (E <> nil) and (E.GetValue<Integer>('code', 0) = pCode);
end;

/// <summary>The error message of request pId, 'no error' when none.</summary>
function ErrMsg(pR: TT4fRpcResult; pId: Integer): string;
begin
  var E: TJSONObject:= pR.ErrorOf(pId);
  Result:= (if E = nil then 'no error' else E.GetValue<string>('message', ''));
end;

/// <summary>True when request pId has a `result` member (null included).</summary>
function HasRes(pR: TT4fRpcResult; pId: Integer): Boolean;
begin
  var O: TJSONObject:= pR.Response(pId);
  Result:= (O <> nil) and (O.GetValue('result') <> nil);
end;

procedure TDLT4fs4LspRenameGuardTest.SetupFixture;  // dl:ok cyclomatic-complexity@3911 -- REVIEWED 2026-12-08 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
const
  ID_FIRST = 11;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4rn');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  TS4.SetEnv('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    Fx.Put('src\Calls.pas', FIXTURE);
    var Fn: string:= Fx.P('src\Calls.pas');
    var Db: string:= Fx.P('calls.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add(ID_IDX, TFile.Exists(Db));
    var Before: TBytes:= TFile.ReadAllBytes(Fn);
    var Text: string:= Fx.Text('src\Calls.pas');
    var Lines: TArray<string>:= Text.Replace(#13#10, #10).Split([#10]);
    var Uri: string:= TS4.Uri(Fn);
    var LDecl: Integer:= LineOf(Lines, '^\s*function Compute\(');
    var LField: Integer:= LineOf(Lines, '^\s*FUnused:');
    var LCall1: Integer:= LineOf(Lines, '^\s*Compute\(10\);');
    var LCall2: Integer:= LineOf(Lines, '^\s*Self\.Compute\(20\);');
    var LHeader: Integer:= LineOf(Lines, '^function TWidget\.Compute\(');
    var LCall3: Integer:= LineOf(Lines, 'Result := Tmp \+ Compute\(0\);');
    var LBlank: Integer:= LineOf(Lines, '^$', 1);
    var CDecl: Integer:= ColOf(Lines, LDecl, 'Compute');
    var Want: TArray<string>:= [Format('%d:%d', [LDecl, CDecl]), Format('%d:%d', [LCall1, ColOf(Lines, LCall1, 'Compute')]),
      Format('%d:%d', [LCall2, ColOf(Lines, LCall2, 'Compute')]), Format('%d:%d', [LHeader, ColOf(Lines, LHeader, 'Compute', 10)]),
      Format('%d:%d', [LCall3, ColOf(Lines, LCall3, 'Compute')])];
    TArray.Sort<string>(Want);
    var Reqs: TArray<TT4fLspReq>:= [
      PosReq('textDocument/prepareRename', Uri, LBlank, 0, ''),                                              // 11
      PosReq('textDocument/prepareRename', Uri, LCall1, ColOf(Lines, LCall1, 'Compute') + 2, ''),            // 12
      PosReq('textDocument/rename', Uri, LDecl, CDecl, 'Calc'),                                              // 13
      PosReq('textDocument/rename', Uri, LDecl, CDecl, 'COMPUTE'),                                           // 14
      PosReq('textDocument/rename', Uri, LCall1, ColOf(Lines, LCall1, 'Compute'), 'calc'),                   // 15
      PosReq('textDocument/rename', Uri, LField, ColOf(Lines, LField, 'FUnused'), 'FGone'),                  // 16
      PosReq('textDocument/rename', Uri, LDecl, CDecl, 'begin'),                                             // 17
      PosReq('textDocument/rename', Uri, LDecl, CDecl, 'Init'),                                              // 18
      PosReq('textDocument/rename', Uri, LDecl, CDecl, '1bad'),                                              // 19
      PosReq('textDocument/rename', Uri, LBlank, 0, 'Calc'),                                                 // 20
      TT4fLspReq.Req('textDocument/rename', '{"textDocument":"x","position":{"line":0,"character":0},"newName":"Calc"}'),   // 21
      TT4fLspReq.Req('textDocument/rename', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '},"position":5,"newName":"Calc"}'),   // 22
      TT4fLspReq.Req('textDocument/rename', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '},"newName":"Calc"}'),   // 23
      TT4fLspReq.Req('textDocument/prepareRename', '{"textDocument":7,"position":"p"}')];                   // 24
    var R: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, Fx.Work, TT4fDb.Guard(Db), Reqs, []);
    try
      var Init: TJSONValue:= R.ResultOf(1);
      var Prov: TJSONValue:= (if Init is TJSONObject then TJSONObject(Init).FindValue('capabilities.renameProvider.prepareProvider') else nil);
      FRec.Add(ID_CAPS, (Prov <> nil) and (Prov is TJSONTrue));
      var Errs: string:= '';
      for var Id: Integer:= ID_FIRST to ID_FIRST + High(Reqs) do
        if R.ErrorOf(Id) <> nil then
          Errs:= Errs + (if Errs = '' then '' else ',') + IntToStr(R.ErrorOf(Id).GetValue<Integer>('code', 0));
      FRec.Add(ID_ANS, HasRes(R, 12) and HasRes(R, 13), (if Errs <> '' then 'errors=' + Errs else ''));  // dl:ok magic-literal@c9de -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      if not HasRes(R, 13) then  // dl:ok magic-literal@0f67 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        Exit;
      FRec.Add(ID_PR0, HasRes(R, 11) and R.IsNullResult(11) and (R.ErrorOf(11) = nil));  // dl:ok magic-literal@2605 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var Pr: TJSONValue:= R.ResultOf(12);  // dl:ok magic-literal@4df8 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var Ph: string:= (if Pr is TJSONObject then TJSONObject(Pr).GetValue<string>('placeholder', '') else '');
      FRec.Add(ID_PR1, Ph = 'Compute', 'got=' + Ph);
      var CC1: Integer:= ColOf(Lines, LCall1, 'Compute');
      FRec.Add(ID_PR2, (Pr is TJSONObject) and (TJSONObject(Pr).GetValue<Integer>('range.start.line', -1) = LCall1) and
        (TJSONObject(Pr).GetValue<Integer>('range.start.character', -1) = CC1) and (TJSONObject(Pr).GetValue<Integer>('range.end.character', -1) = CC1 + NAME_LEN));
      var CliJson: string:= '';
      var CliLines: string:= TS2.Txt(Fx, ['rename', '--kind', 'symbol', '--name', 'Calls.TWidget.Compute', '--to', 'Calc', '--db', TT4fDb.Guard(Db), '--json']);
      for var L: string in CliLines.Replace(#13#10, #10).Split([#10]) do
        if L.StartsWith('[') then
          CliJson:= CliJson + L;  // dl:ok concat-in-loop@13f8 -- REVIEWED 2026-12-08 DTEST4F: a short failure-detail string, at most a few iterations
      var CliCount: Integer:= 0;
      var CJ: TJSONValue:= TJSONObject.ParseJSONValue(CliJson);
      try
        if CJ is TJSONArray then
          CliCount:= TJSONArray(CJ).Count;
      finally
        CJ.Free;
      end;
      var CaseIds: TArray<Integer>:= [13, 14, 15];  // dl:ok magic-literal@b020 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var CaseNames: TArray<string>:= ['Calc', 'COMPUTE', 'calc'];
      for var K: Integer:= 0 to 2 do
      begin
        var Nn: string:= CaseNames[K];
        var Uris: TArray<string>;
        var Ed: TArray<TJSONObject>:= EditsOf(R.ResultOf(CaseIds[K]), Uris);
        FRec.Add('rename to ' + Nn + ' is not an error', R.ErrorOf(CaseIds[K]) = nil, ErrMsg(R, CaseIds[K]));
        FRec.Add('rename to ' + Nn + ': one uri, the fixture', (Length(Uris) = 1) and Uris[0].StartsWith('file:') and Uris[0].EndsWith('Calls.pas'), 'got=' + string.Join(',', Uris));
        FRec.Add('rename to ' + Nn + ': 5 TextEdits (= CLI rename --json count ' + IntToStr(CliCount) + ')', (Length(Ed) = 5) and (CliCount = 5), 'got=' + IntToStr(Length(Ed)));  // dl:ok magic-literal@2fbf -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        var BadText: Integer:= 0;
        var BadRange: Integer:= 0;
        var Got: TArray<string>:= nil;
        for var E: TJSONObject in Ed do
        begin
          if E.GetValue<string>('newText', '') <> Nn then
            Inc(BadText);
          if (E.GetValue<Integer>('range.start.line') <> E.GetValue<Integer>('range.end.line')) or
            (E.GetValue<Integer>('range.end.character') - E.GetValue<Integer>('range.start.character') <> NAME_LEN) then
            Inc(BadRange);
          Got:= Got + [Format('%d:%d', [E.GetValue<Integer>('range.start.line'), E.GetValue<Integer>('range.start.character')])];
        end;
        TArray.Sort<string>(Got);
        FRec.Add('rename to ' + Nn + ': every newText is ' + Nn, BadText = 0);
        FRec.Add('rename to ' + Nn + ': every range is one line, length 7', BadRange = 0);
        FRec.Add('rename to ' + Nn + ': positions = decl name token, 3 calls, impl header', string.Join(',', Got) = string.Join(',', Want),
          'got=' + string.Join(',', Got) + ' want=' + string.Join(',', Want));
      end;
      var U16: TArray<string>;
      var E16: TArray<TJSONObject>:= EditsOf(R.ResultOf(16), U16);  // dl:ok magic-literal@22bb -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_FIELD, (Length(E16) = 1) and (E16[0].GetValue<Integer>('range.start.line') = LField) and
        (E16[0].GetValue<Integer>('range.start.character') = ColOf(Lines, LField, 'FUnused')) and (E16[0].GetValue<string>('newText') = 'FGone'), 'got=' + IntToStr(Length(E16)));
      FRec.Add(ID_BEGIN, IsErr(R, 17, CODE_REFUSED) and TS2.Rx(ErrMsg(R, 17), 'reserved'), ErrMsg(R, 17));  // dl:ok large-magic-number@cc1f, magic-literal@cc1f -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_INIT, IsErr(R, 18, CODE_REFUSED), ErrMsg(R, 18));  // dl:ok large-magic-number@be4f, magic-literal@be4f -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_BAD, IsErr(R, 19, CODE_REFUSED), ErrMsg(R, 19));  // dl:ok large-magic-number@9673, magic-literal@9673 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_WS, IsErr(R, 20, CODE_REFUSED), ErrMsg(R, 20));  // dl:ok magic-literal@3557 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      for var Id: Integer in [21, 22, 23] do  // dl:ok large-magic-number@80d6, magic-literal@80d6 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        FRec.Add(Format(ID_MAL, [Id]), IsErr(R, Id, CODE_PARAMS), ErrMsg(R, Id));
      FRec.Add(ID_PRMAL, HasRes(R, 24) and R.IsNullResult(24) and (R.ErrorOf(24) = nil));  // dl:ok magic-literal@4d8a -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      // the returned edits, applied back-to-front to the fixture text, give the renamed text
      var TL: TArray<string>:= Text.Split([#13#10]);
      var U13: TArray<string>;
      var E13: TArray<TJSONObject>:= EditsOf(R.ResultOf(13), U13);  // dl:ok magic-literal@ec05 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      TArray.Sort<TJSONObject>(E13, TComparer<TJSONObject>.Construct(function(const A, B: TJSONObject): Integer
        begin
          Result:= B.GetValue<Integer>('range.start.line') - A.GetValue<Integer>('range.start.line');
          if Result = 0 then
            Result:= B.GetValue<Integer>('range.start.character') - A.GetValue<Integer>('range.start.character');
        end));
      for var Ed: TJSONObject in E13 do
      begin
        var Ln: Integer:= Ed.GetValue<Integer>('range.start.line');
        TL[Ln]:= TL[Ln].Substring(0, Ed.GetValue<Integer>('range.start.character')) + Ed.GetValue<string>('newText') + TL[Ln].Substring(Ed.GetValue<Integer>('range.end.character'));
      end;
      FRec.Add(ID_APPLY, string.Join(#13#10, TL) = TRegEx.Replace(Text, 'Compute', 'Calc'));
    finally
      R.Free;
    end;
    var After: TBytes:= TFile.ReadAllBytes(Fn);
    FRec.Add(ID_RO1, (Length(After) = Length(Before)) and CompareMem(@After[0], @Before[0], Length(After)));
    FRec.Add(ID_RO2, Length(TDirectory.GetFiles(Fx.P('src'), '*.bak')) = 0);
    // STALE DECLARATION: shift the declaration sideways on disk after indexing (the whole line indented, so Build cannot snap off the keyword)
    var DeclOrig: string:= TFile.ReadAllText(Fn, TEncoding.ASCII);
    var DeclLines: TArray<string>:= DeclOrig.Split([#13#10]);
    DeclLines[LDecl]:= '    ' + DeclLines[LDecl];
    TFile.WriteAllText(Fn, string.Join(#13#10, DeclLines), TEncoding.ASCII);
    var Rs: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, Fx.Work, TT4fDb.Guard(Db), [PosReq('textDocument/rename', Uri, LCall1, ColOf(Lines, LCall1, 'Compute'), 'Calc')], []);
    try
      FRec.Add(ID_STALE1, IsErr(Rs, ID_FIRST, CODE_REFUSED) and TS2.Rx(ErrMsg(Rs, ID_FIRST), 'out of date'), ErrMsg(Rs, ID_FIRST));
    finally
      Rs.Free;
    end;
    TFile.WriteAllText(Fn, DeclOrig, TEncoding.ASCII);
    // STALE INDEX: shift a call right on disk after indexing; the index still says col 2, a forward scan would silently retarget the later token
    var StaleLines: TArray<string>:= DeclOrig.Split([#13#10]);
    StaleLines[LCall1]:= '  Inc(Tmp); ' + StaleLines[LCall1].TrimLeft;
    TFile.WriteAllText(Fn, string.Join(#13#10, StaleLines), TEncoding.ASCII);
    Rs:= TT4fRpc.LspSession(TS2.Exe, Fx.Work, TT4fDb.Guard(Db), [PosReq('textDocument/rename', Uri, LDecl, CDecl, 'Calc')], []);
    try
      FRec.Add(ID_STALE2, IsErr(Rs, ID_FIRST, CODE_REFUSED) and TS2.Rx(ErrMsg(Rs, ID_FIRST), 'out of date'), ErrMsg(Rs, ID_FIRST));
    finally
      Rs.Free;
    end;
    // S7: a NON-ASCII character earlier on the line must not make rename refuse: the ANSI (cp1252) fixture has `{ caf<E9> } Foo(1);` (one UTF-16
    // column, two UTF-8 bytes) and the resolver counts BYTES
    var E9: string:= Char($E9);  // dl:ok magic-literal@3622 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var NonText: string:= 'unit uNon;'#13#10#13#10'interface'#13#10#13#10'procedure Foo(AValue: Integer);'#13#10#13#10'implementation'#13#10#13#10'procedure Foo(AValue: Integer);'#13#10 +
      'begin'#13#10'end;'#13#10#13#10'procedure Driver;'#13#10'begin'#13#10'  { caf' + E9 + ' } Foo(1);'#13#10'  { caf' + E9 + E9 + E9 + E9 + ' } Foo(2);'#13#10'end;'#13#10#13#10'end.'#13#10;
    TDirectory.CreateDirectory(Fx.P('src2'));
    var File2: string:= Fx.P('src2\uNon.pas');
    TFile.WriteAllBytes(File2, TEncoding.GetEncoding(1252).GetBytes(NonText));  // dl:ok large-magic-number@4329, magic-literal@4329 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Db2: string:= Fx.P('non.sqlite');
    TS2.Index(Fx, Fx.P('src2'), Db2);
    var Uri2: string:= TS4.Uri(File2);
    var L2: TArray<string>:= TEncoding.GetEncoding(1252).GetString(TFile.ReadAllBytes(File2)).Split([#13#10]);  // dl:ok large-magic-number@012b, magic-literal@012b -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var LNonCall: Integer:= LineOf(L2, '\} Foo\(1\);');
    var CNonCall: Integer:= ColOf(L2, LNonCall, 'Foo');
    var Rn: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, Fx.Work, TT4fDb.Guard(Db2), [PosReq('textDocument/rename', Uri2, LNonCall, CNonCall + 1, 'Bar')], []);
    try
      var OkN: Boolean:= HasRes(Rn, ID_FIRST) and (Rn.ErrorOf(ID_FIRST) = nil);
      FRec.Add(ID_S7A, OkN, (if Rn.ErrorOf(ID_FIRST) <> nil then ErrMsg(Rn, ID_FIRST) else ''));
      if OkN then
      begin
        var UU: TArray<string>;
        var Hits: Integer:= 0;
        var Col: Integer:= -1;
        for var E: TJSONObject in EditsOf(Rn.ResultOf(ID_FIRST), UU) do
          if E.GetValue<Integer>('range.start.line') = LNonCall then
          begin
            Inc(Hits);
            Col:= E.GetValue<Integer>('range.start.character');
          end;
        FRec.Add(ID_S7B, (Hits = 1) and (Col = CNonCall), 'want=' + IntToStr(CNonCall) + ' got=' + IntToStr(Col));
      end;
    finally
      Rn.Free;
    end;
    // S7 cursor half: the cursor on the LAST letter of Foo after FOUR non-ASCII chars on its line (client column UTF-16, resolver wants a byte column)
    var LNon2: Integer:= LineOf(L2, '\} Foo\(2\);');
    var CLast: Integer:= ColOf(L2, LNon2, 'Foo') + 2;
    var R2: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, Fx.Work, TT4fDb.Guard(Db2), [PosReq('textDocument/prepareRename', Uri2, LNon2, CLast, ''),
      PosReq('textDocument/rename', Uri2, LNon2, CLast, 'Bar')], []);
    try
      var P2: TJSONValue:= R2.ResultOf(ID_FIRST);
      FRec.Add(ID_S7C, HasRes(R2, ID_FIRST) and (P2 is TJSONObject) and (TJSONObject(P2).GetValue<string>('placeholder', '') = 'Foo') and
        (TJSONObject(P2).GetValue<Integer>('range.start.character', -1) = ColOf(L2, LNon2, 'Foo')), (if P2 <> nil then P2.ToJSON else 'no reply'));
      FRec.Add(ID_S7D, HasRes(R2, ID_FIRST + 1) and (R2.ErrorOf(ID_FIRST + 1) = nil), ErrMsg(R2, ID_FIRST + 1));
    finally
      R2.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_RENAME_TEST_UNGATED', '');
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspRenameGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspRenameGuardTest.T1LspRenameGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspRenameGuardCheck', [ID_IDX, ID_CAPS, ID_ANS, ID_PR0, ID_PR1, ID_PR2,
    'rename to Calc is not an error', 'rename to Calc: one uri, the fixture', 'rename to Calc: 5 TextEdits (= CLI rename --json count 5)', 'rename to Calc: every newText is Calc',
    'rename to Calc: every range is one line, length 7', 'rename to Calc: positions = decl name token, 3 calls, impl header',
    'rename to COMPUTE is not an error', 'rename to COMPUTE: one uri, the fixture', 'rename to COMPUTE: 5 TextEdits (= CLI rename --json count 5)', 'rename to COMPUTE: every newText is COMPUTE',
    'rename to COMPUTE: every range is one line, length 7', 'rename to COMPUTE: positions = decl name token, 3 calls, impl header',
    'rename to calc is not an error', 'rename to calc: one uri, the fixture', 'rename to calc: 5 TextEdits (= CLI rename --json count 5)', 'rename to calc: every newText is calc',
    'rename to calc: every range is one line, length 7', 'rename to calc: positions = decl name token, 3 calls, impl header',
    ID_FIELD, ID_BEGIN, ID_INIT, ID_BAD, ID_WS,
    'rename with a non-object textDocument/position or none: error -32602 (id 21)', 'rename with a non-object textDocument/position or none: error -32602 (id 22)',
    'rename with a non-object textDocument/position or none: error -32602 (id 23)', ID_PRMAL, ID_APPLY, ID_RO1, ID_RO2, ID_STALE1, ID_STALE2, ID_S7A, ID_S7B, ID_S7C, ID_S7D]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspRenameGuardTest);

end.
