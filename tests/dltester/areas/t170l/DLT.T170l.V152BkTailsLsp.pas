unit DLT.T170l.V152BkTailsLsp;

/// <summary>Twin of run_v152_BK-TAILS-LSP.ps1 (1.52 lane BK-TAILS-LSP, three tails): A (B42) Inc/Dec and var / out arguments of a property whose READ accessor is
/// a field reach its SETTER (hover 'Used in (via property Count)' and usages --rw), the plain read in Look does not; B (INT8) the project usages scope excludes
/// library-*.sqlite rows on the CLI, in LSP textDocument/references (usagesScope=project) and in draglint/usages, while a library DB asked alone still answers;
/// C (INT8) menu-tree resolves a dotted call by its RECEIVER (Root.Remove does not walk the unrelated TBag.Remove; K.Fill walks the inherited THelper.Fill, not
/// TOther.Fill).</summary>
/// <remarks>All 17 checks of the runner, one test case each (the ids are the runner's messages). The LSP session is driven with a stdin file of framed
/// JSON-RPC messages, as the runner does. Only a scratch folder is written. Category t170l.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v152_BK-TAILS-LSP.ps1 twin.</summary>
  [TestFixture]
  [Category('t170l')]
  TDLT170lV152BkTailsLspTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152BkTailsLspCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CLibThing = 'unit uLibThing;'#10'interface'#10'type'#10'  TLibThing = class'#10'  public'#10'    procedure Run;'#10'  end;'#10'procedure LibGo;'#10'implementation'#10 +
    'procedure TLibThing.Run;'#10'begin'#10'end;'#10'procedure LibGo;'#10'var'#10'  T: TLibThing;'#10'begin'#10'  T := TLibThing.Create;'#10'  T.Run;'#10'end;'#10'end.'#10;
  CAlpha = 'unit uAlpha;'#10'interface'#10'type'#10'  TAlpha = class'#10'  public'#10'    procedure Run;'#10'  end;'#10'implementation'#10'procedure TAlpha.Run;'#10'begin'#10'end;'#10'end.'#10;
  CMain = 'unit uMain;'#10'interface'#10'uses uAlpha;'#10'procedure Go;'#10'implementation'#10'procedure Go;'#10'var'#10'  A: TAlpha;'#10'begin'#10'  A := TAlpha.Create;'#10'  A.Run;'#10'end;'#10'end.'#10;
  CAppOne = 'program AppOne;'#10'uses uAlpha in ''uAlpha.pas'', uMain in ''uMain.pas'';'#10'begin'#10'end.'#10;
  CMtDpr = 'program MtRecv;'#10#10'uses'#10'  Vcl.Menus,'#10'  uBag in ''uBag.pas'','#10'  uKid in ''uKid.pas'','#10'  uMenu in ''uMenu.pas'';'#10#10'begin'#10'  BuildIt(nil);'#10'end.'#10;
  CMtDproj = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10'    <MainSource>MtRecv.dpr</MainSource>'#10'  </PropertyGroup>'#10 +
    '  <ItemGroup>'#10'    <DCCReference Include="uBag.pas"/>'#10'    <DCCReference Include="uKid.pas"/>'#10'    <DCCReference Include="uMenu.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10;
  CLineOfA = 11;  // the line of "A.Run;" in uMain (1-based): the LSP position is zero-based, so 10
  CRunCol = 4;  // the character of the call "A.Run" the runner points the LSP at
  CLspShutdownId = 4;
  CRefsId = 2;  // the JSON-RPC id of the references request
  CUsagesId = 3;  // the JSON-RPC id of the draglint/usages request
  CUP =
    'unit uP;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'type'#10 +
    '  TCounter = class'#10 +
    '  private'#10 +
    '    FCount: Integer;'#10 +
    '    procedure SetCount(pValue: Integer);'#10 +
    '  public'#10 +
    '    property Count: Integer read FCount write SetCount;'#10 +
    '  end;'#10 +
    ''#10 +
    'procedure Take(out pV: Integer);'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'procedure TCounter.SetCount(pValue: Integer);'#10 +
    'begin'#10 +
    '  FCount := pValue;'#10 +
    'end;'#10 +
    ''#10 +
    'procedure Take(out pV: Integer);'#10 +
    'begin'#10 +
    '  pV := 0;'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  CUC =
    'unit uC;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'uses uP;'#10 +
    ''#10 +
    'procedure Assign(C: TCounter);'#10 +
    'procedure Bump(C: TCounter);'#10 +
    'procedure OutIt(C: TCounter);'#10 +
    'procedure Look(C: TCounter);'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'procedure Assign(C: TCounter);'#10 +
    'begin'#10 +
    '  C.Count := 5;'#10 +
    'end;'#10 +
    ''#10 +
    'procedure Bump(C: TCounter);'#10 +
    'begin'#10 +
    '  Inc(C.Count);'#10 +
    'end;'#10 +
    ''#10 +
    'procedure OutIt(C: TCounter);'#10 +
    'begin'#10 +
    '  Take(C.Count);'#10 +
    'end;'#10 +
    ''#10 +
    'procedure Look(C: TCounter);'#10 +
    'var'#10 +
    '  L: Integer;'#10 +
    'begin'#10 +
    '  L := C.Count;'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  CUBag =
    'unit uBag;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'uses Vcl.Menus;'#10 +
    ''#10 +
    'type'#10 +
    '  TBag = class'#10 +
    '  public'#10 +
    '    procedure Remove(pItem: TMenuItem);'#10 +
    '  end;'#10 +
    ''#10 +
    '  TOther = class'#10 +
    '  public'#10 +
    '    procedure Fill(pParent: TMenuItem);'#10 +
    '  end;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'procedure TBag.Remove(pItem: TMenuItem);'#10 +
    'var'#10 +
    '  X: TMenuItem;'#10 +
    'begin'#10 +
    '  X := TMenuItem.Create(pItem);'#10 +
    '  X.Caption := ''Bogus'';'#10 +
    '  pItem.Add(X);'#10 +
    'end;'#10 +
    ''#10 +
    'procedure TOther.Fill(pParent: TMenuItem);'#10 +
    'var'#10 +
    '  X: TMenuItem;'#10 +
    'begin'#10 +
    '  X := TMenuItem.Create(pParent);'#10 +
    '  X.Caption := ''Wrong'';'#10 +
    '  pParent.Add(X);'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  CUKid =
    'unit uKid;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'uses Vcl.Menus;'#10 +
    ''#10 +
    'type'#10 +
    '  THelper = class'#10 +
    '  public'#10 +
    '    procedure Fill(pParent: TMenuItem);'#10 +
    '  end;'#10 +
    ''#10 +
    '  TKid = class(THelper)'#10 +
    '  end;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'procedure THelper.Fill(pParent: TMenuItem);'#10 +
    'var'#10 +
    '  X: TMenuItem;'#10 +
    'begin'#10 +
    '  X := TMenuItem.Create(pParent);'#10 +
    '  X.Caption := ''Good'';'#10 +
    '  pParent.Add(X);'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  CUMenu =
    'unit uMenu;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'uses Vcl.Menus;'#10 +
    ''#10 +
    'procedure BuildIt(pMain: TMainMenu);'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'uses uBag, uKid;'#10 +
    ''#10 +
    'procedure BuildIt(pMain: TMainMenu);'#10 +
    'var'#10 +
    '  Root, Leaf: TMenuItem;'#10 +
    '  K: TKid;'#10 +
    'begin'#10 +
    '  Root := TMenuItem.Create(nil);'#10 +
    '  Root.Caption := ''Top'';'#10 +
    '  pMain.Items.Add(Root);'#10 +
    '  Leaf := TMenuItem.Create(Root);'#10 +
    '  Leaf.Caption := ''Leaf'';'#10 +
    '  Root.Add(Leaf);'#10 +
    '  Root.Remove(Leaf);'#10 +
    '  K := TKid.Create;'#10 +
    '  K.Fill(Root);'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;

/// <summary>A regular-expression match on the whole text, multi-line anchors on.</summary>
function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roMultiLine]);
end;

/// <summary>Parses the JSON object that spans the first { to the last } of a text (the runner's Json); nil when there is none.</summary>
function JsonOf(const pText: string): TJSONObject;
begin
  Result:= nil;
  var S: Integer:= pText.IndexOf('{');
  var E: Integer:= pText.LastIndexOf('}');
  if (S < 0) or (E <= S) then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(S, E - S + 1));
  if V is TJSONObject then
    Result:= TJSONObject(V)
  else
    V.Free;
end;

/// <summary>The "file" of every row of the reads / writes / calls / declarations arrays of a usages answer.</summary>
function RowFiles(pDoc: TJSONValue): TArray<string>;
begin
  Result:= nil;
  if pDoc = nil then
    Exit;
  for var K: string in ['reads', 'writes', 'calls', 'declarations'] do
  begin
    var A: TJSONValue:= pDoc.FindValue(K);
    if A is TJSONArray then
      for var I: TJSONValue in TJSONArray(A) do
        Result:= Result + [I.GetValue<string>('file', '')];
  end;
end;

/// <summary>How many strings end with a suffix (case-insensitive).</summary>
function CountEnding(const pList: TArray<string>; const pSuffix: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if EndsText(pSuffix, S) then
      Inc(Result);
end;

/// <summary>How many strings contain a part (case-insensitive).</summary>
function CountHaving(const pList: TArray<string>; const pPart: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if ContainsText(S, pPart) then
      Inc(Result);
end;

/// <summary>One framed JSON-RPC message.</summary>
function Frame(const pJson: string): string;
begin
  Result:= 'Content-Length: ' + IntToStr(TEncoding.UTF8.GetByteCount(pJson)) + #13#10#13#10 + pJson;
end;

/// <summary>The routine's mode letters from the setter's echo line: 'uC.Routine (uC.pas) [w]' gives 'w'; empty when the routine is not on the line.</summary>
function EchoMode(const pEcho, pRoutine: string): string;
begin
  var M: TMatch:= TRegEx.Match(pEcho, TRegEx.Escape('uC.' + pRoutine + ' (uC.pas) [') + '(r|w|rw)\]');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

procedure TDLT170lV152BkTailsLspTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1V152BkTailsLspCheck');
  var Fx: TC4Fx:= TC4Fx.Create('bktlsp');
  try
    var Exe: string:= TT3.Exe;
    // ---- A (B42)
    Fx.Put('a\uP.pas', CUP);
    Fx.Put('a\uC.pas', CUC);
    var DbA: string:= Fx.P('a.sqlite');
    if TTwinKit.Eng(Fx, ['index', Fx.P('a'), '--db', DbA]).ExitCode <> 0 then
      raise EInvalidOpException.Create('index A failed');
    var MdSet: string:= TTwinKit.Eng(Fx, ['hover', '--qname', 'uP.TCounter.SetCount', '--db', DbA, '--format', 'md']).StdOut;
    var Echo: string:= TRegEx.Match(MdSet, '^.*Used in \(via property Count\):.*$', [roMultiLine]).Value.TrimRight([#13]);
    FRec.Add('A0 control: Assign (C.Count := 5) on the setter line [w]', EchoMode(Echo, 'Assign') = 'w', 'echo=''' + Echo + '''');
    FRec.Add('A1 Inc(C.Count): Bump on the setter line [w]', EchoMode(Echo, 'Bump') = 'w', 'echo=''' + Echo + '''');
    FRec.Add('A2 Take(C.Count) out argument: OutIt on the setter line [w]', EchoMode(Echo, 'OutIt') = 'w', 'echo=''' + Echo + '''');
    FRec.Add('A3 NEGATIVE: the read in Look is not on the setter line', (Echo <> '') and (EchoMode(Echo, 'Look') = ''), 'echo=''' + Echo + '''');
    var Rw: TJSONObject:= JsonOf(TTwinKit.Eng(Fx, ['usages', '--name', 'SetCount', '--rw', '--db', DbA, '--json']).StdOut);
    var Writers: TList<string>:= TList<string>.Create;
    try
      var Readers: Integer:= 0;
      if (Rw <> nil) and (Rw.FindValue('targets') is TJSONArray) then
        for var T: TJSONValue in TJSONArray(Rw.FindValue('targets')) do
        begin
          if T.FindValue('writers') is TJSONArray then
            for var W: TJSONValue in TJSONArray(T.FindValue('writers')) do
            begin
              var Caller: TArray<string>:= W.GetValue<string>('caller', '').Split(['.']);
              if (Length(Caller) > 0) and not Writers.Contains(Caller[High(Caller)]) then
                Writers.Add(Caller[High(Caller)]);
            end;
          if T.FindValue('readers') is TJSONArray then
            Inc(Readers, TJSONArray(T.FindValue('readers')).Count);
        end;
      Writers.Sort(TStringComparer.Ordinal);
      var WStr: string:= string.Join(',', Writers.ToArray);
      FRec.Add('A4 usages --rw --name SetCount: writers Assign,Bump,OutIt; no reader', (WStr = 'Assign,Bump,OutIt') and (Readers = 0),
        'writers=[' + WStr + '] readers=' + IntToStr(Readers));
    finally
      Writers.Free;
      Rw.Free;
    end;
    var MdProp: string:= TTwinKit.Eng(Fx, ['hover', '--qname', 'uP.TCounter.Count', '--db', DbA, '--format', 'md']).StdOut;
    var Used: string:= TRegEx.Match(MdProp, '^.*Used in: .*$', [roMultiLine]).Value;
    FRec.Add('A5 control: property Count Used in: Bump [w], Look [r]', Used.Contains('uC.Bump (uC.pas) [w]') and Used.Contains('uC.Look (uC.pas) [r]'), 'used=''' + Used + '''');

    // ---- B (scope project vs library)
    Fx.Put('one\uAlpha.pas', CAlpha);
    Fx.Put('one\uMain.pas', CMain);
    Fx.Put('one\AppOne.dpr', CAppOne);
    Fx.Put('lib\uLibThing.pas', CLibThing);
    var DbOne: string:= Fx.P('one\_D-RAG\AppOne.sqlite');
    var DbLib: string:= Fx.P('library-Win64.sqlite');
    var E1: Integer:= TTwinKit.Eng(Fx, ['index', '--project', Fx.P('one\AppOne.dpr'), '--db', DbOne]).ExitCode;
    var E2: Integer:= TTwinKit.Eng(Fx, ['index', Fx.P('lib'), '--db', DbLib]).ExitCode;
    if (E1 <> 0) or (E2 <> 0) then
      raise EInvalidOpException.Create('index B failed');
    var Cli: TJSONObject:= JsonOf(TTwinKit.Eng(Fx, ['usages', '--name', 'Run', '--scope', 'project', '--db', DbOne, '--db', DbLib, '--json']).StdOut);
    var Files: TArray<string>:= RowFiles(Cli);
    var Dbs: TArray<string>:= nil;
    if (Cli <> nil) and (Cli.FindValue('databases') is TJSONArray) then
      for var D: TJSONValue in TJSONArray(Cli.FindValue('databases')) do
        Dbs:= Dbs + [D.Value];
    FRec.Add('B0 control: CLI scope project lists the project call (uMain)', CountEnding(Files, '\one\uMain.pas') >= 1, 'files=' + string.Join(';', Files));
    FRec.Add('B1 CLI scope project: no library row, library db not read', (CountHaving(Files, '\lib\') = 0) and (CountHaving(Dbs, 'library-') = 0),
      'files=' + string.Join(';', Files) + ' dbs=' + string.Join(';', Dbs));
    Cli.Free;
    var CliLib: TJSONObject:= JsonOf(TTwinKit.Eng(Fx, ['usages', '--name', 'Run', '--scope', 'project', '--db', DbLib, '--json']).StdOut);
    FRec.Add('B2 control: a library db asked alone still answers', CountHaving(RowFiles(CliLib), '\lib\') >= 1, 'library db asked alone');
    CliLib.Free;

    var Uri: string:= 'file:///' + Fx.P('one\uMain.pas').Replace('\', '/');
    var Msgs: string:= Frame('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":null,"capabilities":{}}}') +
      Frame('{"jsonrpc":"2.0","method":"initialized","params":{}}') +
      Frame('{"jsonrpc":"2.0","method":"workspace/didChangeConfiguration","params":{"settings":{"dragLint":{"usagesScope":"project"}}}}') +
      Frame('{"jsonrpc":"2.0","id":2,"method":"textDocument/references","params":{"textDocument":{"uri":"' + Uri + '"},"position":{"line":' + IntToStr(CLineOfA - 1) +
        ',"character":' + IntToStr(CRunCol) + '},"context":{"includeDeclaration":true}}}') +
      Frame('{"jsonrpc":"2.0","id":3,"method":"draglint/usages","params":{"name":"Run","scope":"project"}}') +
      Frame('{"jsonrpc":"2.0","id":' + IntToStr(CLspShutdownId) + ',"method":"shutdown","params":{}}');
    var InF: string:= Fx.P('in.txt');
    TFile.WriteAllBytes(InF, TEncoding.UTF8.GetBytes(Msgs));
    var Lsp: TDLProcResult:= TDLProcess.RunStdIn(Exe, ['lsp', '--db', DbOne, '--db', DbLib], InF, Fx.Work, CTimeoutMs);
    var Res: TDictionary<Integer, TJSONObject>:= TDictionary<Integer, TJSONObject>.Create;
    try
      for var M: TMatch in TRegEx.Matches(Lsp.StdOut, '\{"jsonrpc".*?(?=Content-Length:|$)', [roSingleLine]) do
      begin
        var J: TJSONObject:= JsonOf(M.Value.Trim);
        if J = nil then
          Continue;
        var Idv: TJSONValue:= J.FindValue('id');
        if (Idv <> nil) and (Idv is not TJSONNull) then
          Res.AddOrSetValue(StrToIntDef(Idv.Value, -1), J)
        else
          J.Free;
      end;
      var RefUris: TArray<string>:= nil;
      var R2: TJSONValue:= nil;
      var Obj: TJSONObject:= nil;
      if Res.TryGetValue(CRefsId, Obj) then
        R2:= Obj.FindValue('result');
      if R2 is TJSONArray then
        for var L: TJSONValue in TJSONArray(R2) do
          RefUris:= RefUris + [L.GetValue<string>('uri', '')];
      FRec.Add('B3 control: LSP references (usagesScope=project) list the project call', CountEnding(RefUris, '/one/uMain.pas') >= 1, 'uris=' + string.Join(';', RefUris));
      FRec.Add('B4 LSP references (usagesScope=project): no library location', CountHaving(RefUris, '/lib/') = 0, 'uris=' + string.Join(';', RefUris));
      var U3Files: TArray<string>:= nil;
      if Res.TryGetValue(CUsagesId, Obj) then
        U3Files:= RowFiles(Obj.FindValue('result'));
      FRec.Add('B5 control: draglint/usages scope project lists the project call', CountEnding(U3Files, '\one\uMain.pas') >= 1, 'files=' + string.Join(';', U3Files));
      FRec.Add('B6 draglint/usages scope project: no library row', CountHaving(U3Files, '\lib\') = 0, 'files=' + string.Join(';', U3Files));
    finally
      for var J: TJSONObject in Res.Values do
        J.Free;
      Res.Free;
    end;

    // ---- C (menu-tree receiver)
    Fx.Put('mt\uBag.pas', CUBag);
    Fx.Put('mt\uKid.pas', CUKid);
    Fx.Put('mt\uMenu.pas', CUMenu);
    Fx.Put('mt\MtRecv.dpr', CMtDpr);
    Fx.Put('mt\MtRecv.dproj', CMtDproj);
    var DbMt: string:= Fx.P('mt.sqlite');
    if TTwinKit.Eng(Fx, ['index', '--project', Fx.P('mt\MtRecv.dproj'), '--db', DbMt]).ExitCode <> 0 then
      raise EInvalidOpException.Create('index C failed');
    var Paths: string:= TTwinKit.Eng(Fx, ['menu-tree', '--project', Fx.P('mt\MtRecv.dproj'), '--db', DbMt]).StdOut;
    FRec.Add('C0 control: Top and Leaf present', Rx(Paths, '\] Top ') and Rx(Paths, '\] Leaf '), 'paths=' + Paths);
    FRec.Add('C1 Root.Remove(Leaf) does not walk TBag.Remove (no Bogus)', Paths.Contains('Top') and not Paths.Contains('Bogus'), 'paths=' + Paths);
    FRec.Add('C2 K.Fill(Root) walks the inherited THelper.Fill (Good)', Rx(Paths, '\] Good '), 'paths=' + Paths);
    FRec.Add('C3 K.Fill(Root) does not walk the unrelated TOther.Fill (no Wrong)', Paths.Contains('Top') and not Paths.Contains('Wrong'), 'paths=' + Paths);
  finally
    Fx.Free;
  end;
end;

procedure TDLT170lV152BkTailsLspTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170lV152BkTailsLspTest.T1V152BkTailsLspCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152BkTailsLspCheck', [    'A0 control: Assign (C.Count := 5) on the setter line [w]',
    'A1 Inc(C.Count): Bump on the setter line [w]',
    'A2 Take(C.Count) out argument: OutIt on the setter line [w]',
    'A3 NEGATIVE: the read in Look is not on the setter line',
    'A4 usages --rw --name SetCount: writers Assign,Bump,OutIt; no reader',
    'A5 control: property Count Used in: Bump [w], Look [r]',
    'B0 control: CLI scope project lists the project call (uMain)',
    'B1 CLI scope project: no library row, library db not read',
    'B2 control: a library db asked alone still answers',
    'B3 control: LSP references (usagesScope=project) list the project call',
    'B4 LSP references (usagesScope=project): no library location',
    'B5 control: draglint/usages scope project lists the project call',
    'B6 draglint/usages scope project: no library row',
    'C0 control: Top and Leaf present',
    'C1 Root.Remove(Leaf) does not walk TBag.Remove (no Bogus)',
    'C2 K.Fill(Root) walks the inherited THelper.Fill (Good)',
    'C3 K.Fill(Root) does not walk the unrelated TOther.Fill (no Wrong)']);

  TDUnitX.RegisterTestFixture(TDLT170lV152BkTailsLspTest);

end.