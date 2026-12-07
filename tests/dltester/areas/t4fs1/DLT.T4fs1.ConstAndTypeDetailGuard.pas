unit DLT.T4fs1.ConstAndTypeDetailGuard;

/// <summary>Twin of run_const_and_type_detail_guard.ps1: a const carries its type and value in the index (10 shapes + a non-inferable expression that must carry the value and invent no type), the completion popup describes a class const, class ancestors, enum members and interface parents, absent facts stay absent (TBase / TRec), and draglint/hoverBundle reports the SAME strings as the popup (TState, TThing, IFoo, bare-class control).</summary>
/// <remarks>Same 32 checks as the runner (1:1). The runner used one LSP process per probe (3 completions, 4 hoverBundle requests); the twin sends the 7 requests in ONE scripted session (TT4fRpc via TT4s1.Lsp: ids 11..17, stdin from a file, spawned engine) -- every probe is stateless, so the answers are the same. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_const_and_type_detail_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1ConstAndTypeDetailGuardTest = class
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
    procedure T1ConstTypeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Src =
    'unit uConst;'#10#10'interface'#10#10'const'#10'  MaxItems = 100;'#10'  HexMask  = $FF;'#10'  Ratio    = 1.5;'#10'  AppName  = ''drag-lint'';'#10 +
    '  Enabled  = True;'#10'  NoThing  = nil;'#10'  Derived  = MaxItems * 2;'#10'  Scaled   : Double = 2.5;'#10 +
    '  Names    : array[0..1] of string = (''a'', ''b'');'#10#10'resourcestring'#10'  SGreeting = ''hello'';'#10#10'type'#10'  TBase = class'#10'  end;'#10#10 +
    '  TThing = class(TBase)'#10'  public'#10'    const Version = 3;'#10'    procedure DoIt;'#10'  end;'#10#10'  TRec = record'#10'    X: Integer;'#10'  end;'#10#10 +
    '  IFoo = interface(IInterface)'#10'  end;'#10#10'  TState = (sIdle, sBusy, sDone);'#10#10'procedure Go;'#10#10'implementation'#10#10 +
    'procedure TThing.DoIt; begin end;'#10#10'procedure Go;'#10'var'#10'  T: TThing;'#10'begin'#10'  T := TThing.Create;'#10'  T.DoIt;'#10 +
    '  if Supports(T, IFoo) then Exit;'#10'  Writeln(MaxItems);'#10'end;'#10#10'end.'#10;
  ConstNames: array[0..9] of string = ('MaxItems', 'HexMask', 'Ratio', 'AppName', 'Enabled', 'NoThing', 'Scaled', 'Names', 'SGreeting', 'Version');
  ConstNotes: array[0..9] of string = ('untyped integer literal', 'hex literal', 'untyped real literal', 'untyped string literal', 'untyped boolean',
    'untyped nil', 'DECLARED type wins', 'declared array type', 'resourcestring', 'class const');
  ConstWant: array[0..9] of string = ('Integer = 100', 'Integer = $FF', 'Extended = 1.5', 'string = ''drag-lint''', 'Boolean = True', 'Pointer = nil',
    'Double = 2.5', 'array[0..1] of string = (''a'', ''b'')', 'string = ''hello''', 'Integer = 3');
  IdA = 11;
  IdB = 12;
  IdC = 13;
  IdHover0 = 14;

/// <summary>The hoverBundle model signature of request pId: '&lt;no model&gt;' when there is no model object.</summary>
function HoverSig(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '<no model>';
  var V: TJSONValue:= pR.ResultOf(pId);
  if V is TJSONObject then
  begin
    var M: TJSONValue:= TJSONObject(V).GetValue('model');
    if M is TJSONObject then
      Result:= TT4s1.Str(M, 'signature');
  end;
end;

procedure TDLT4fs1ConstAndTypeDetailGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs1-ctd');
  try
    Fx.Put('src\uConst.pas', Src);
    FRec.Add('built the fixture index', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    for var I: Integer:= 0 to High(ConstNames) do
    begin
      var Got: string:= TT4s1.SigOf(Fx, ConstNames[I], 'const');
      FRec.Add(ConstNames[I] + ' (' + ConstNotes[I] + ')', Got = ConstWant[I], 'want=''' + ConstWant[I] + ''' got=''' + Got + '''');
    end;
    var Derived: string:= TT4s1.SigOf(Fx, 'Derived', 'const');
    FRec.Add('Derived (non-inferable expression) carries its value', Derived = '= MaxItems * 2', 'got=''' + Derived + '''');
    FRec.Add('Derived does not invent a type', not TRegEx.IsMatch(Derived, '^\s*\w+\s*='), 'got=''' + Derived + '''');
    var LnA: Integer:= TT4s1.Line0(Src, 'T.DoIt;');
    var LnB: Integer:= TT4s1.Line0(Src, 'T := TThing.Create');
    var LnC: Integer:= TT4s1.Line0(Src, 'Supports(T, IFoo)');
    var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uConst.pas'));
    var HoverSyms: TArray<string>:= ['TState', 'TThing', 'IFoo', 'TBase'];
    var HoverDecl: TArray<string>:= ['TState = (', 'TThing = class(', 'IFoo = interface(', 'TBase = class'];
    var HoverLn: TArray<Integer>;
    SetLength(HoverLn, 4);  // dl:ok magic-literal@f6d1 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    var Reqs: TArray<TT4fLspReq>:= nil;
    Reqs:= Reqs + [TT4fLspReq.Req('textDocument/completion', TT4fRpc.PosParams(Uri, Max(LnA, 0), TT4s1.LineAt(Src, Max(LnA, 0)).IndexOf('.') + 1))];
    Reqs:= Reqs + [TT4fLspReq.Req('textDocument/completion', TT4fRpc.PosParams(Uri, Max(LnB, 0), TT4s1.LineAt(Src, Max(LnB, 0)).IndexOf('TThing') + 1))];
    Reqs:= Reqs + [TT4fLspReq.Req('textDocument/completion', TT4fRpc.PosParams(Uri, Max(LnC, 0), TT4s1.LineAt(Src, Max(LnC, 0)).IndexOf('IFoo') + 1))];
    for var I: Integer:= 0 to High(HoverSyms) do
    begin
      HoverLn[I]:= TT4s1.Line0(Src, HoverDecl[I]);
      Reqs:= Reqs + [TT4fLspReq.Req('draglint/hoverBundle', TT4fRpc.PosParams(Uri, Max(HoverLn[I], 0),
        TT4s1.LineAt(Src, Max(HoverLn[I], 0)).IndexOf(HoverSyms[I]) + 1))];
    end;
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, Reqs);
    try
      var ItemsA: TJSONArray:= TT4s1.ItemsOf(R, IdA);
      var ItemsB: TJSONArray:= TT4s1.ItemsOf(R, IdB);
      var ItemsC: TJSONArray:= TT4s1.ItemsOf(R, IdC);
      FRec.Add('located the member probe', LnA >= 0, 'line0=' + IntToStr(LnA));
      FRec.Add('the member completion answered', (ItemsA <> nil) and (ItemsA.Count > 0));
      var V: string:= TT4s1.DetailIn(ItemsA, 'Version');
      FRec.Add('a class const reaches the popup with type and value', V = 'Integer = 3', 'detail=''' + V + '''');
      FRec.Add('located the T-prefix probe', LnB >= 0, 'line0=' + IntToStr(LnB));
      FRec.Add('the T-prefix completion answered', (ItemsB <> nil) and (ItemsB.Count > 0));
      FRec.Add('located the I-prefix probe', LnC >= 0, 'line0=' + IntToStr(LnC));
      FRec.Add('the I-prefix completion answered', (ItemsC <> nil) and (ItemsC.Count > 0));
      FRec.Add('TThing (class with an ancestor)', TT4s1.DetailIn(ItemsB, 'TThing') = 'TBase', 'got=''' + TT4s1.DetailIn(ItemsB, 'TThing') + '''');
      FRec.Add('TState (enum members)', TT4s1.DetailIn(ItemsB, 'TState') = 'sIdle, sBusy, sDone', 'got=''' + TT4s1.DetailIn(ItemsB, 'TState') + '''');
      FRec.Add('IFoo (interface parent)', TT4s1.DetailIn(ItemsC, 'IFoo') = 'IInterface', 'got=''' + TT4s1.DetailIn(ItemsC, 'IFoo') + '''');
      FRec.Add('CONTROL: TBase was offered at all', TT4s1.DetailIn(ItemsB, 'TBase') <> '<absent>');
      FRec.Add('CONTROL: TBase invents no ancestor', TT4s1.DetailIn(ItemsB, 'TBase') = '', 'detail=''' + TT4s1.DetailIn(ItemsB, 'TBase') + '''');
      FRec.Add('CONTROL: TRec was offered at all', TT4s1.DetailIn(ItemsB, 'TRec') <> '<absent>');
      FRec.Add('CONTROL: TRec invents no ancestor', TT4s1.DetailIn(ItemsB, 'TRec') = '', 'detail=''' + TT4s1.DetailIn(ItemsB, 'TRec') + '''');
      FRec.Add('HOVER: TState (enum members)', HoverSig(R, IdHover0) = 'sIdle, sBusy, sDone', 'got=''' + HoverSig(R, IdHover0) + '''');
      FRec.Add('HOVER: TThing (class ancestor)', HoverSig(R, IdHover0 + 1) = 'TBase', 'got=''' + HoverSig(R, IdHover0 + 1) + '''');
      FRec.Add('HOVER: IFoo (interface parent)', HoverSig(R, IdHover0 + 2) = 'IInterface', 'got=''' + HoverSig(R, IdHover0 + 2) + '''');
      FRec.Add('CONTROL: HOVER invents no ancestor for a bare class', HoverSig(R, IdHover0 + 3) = '', 'signature=''' + HoverSig(R, IdHover0 + 3) + '''');  // dl:ok magic-literal@b0ed -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
      FRec.Add('CONTROL: a parameterless procedure still reports no qualified name', not TRegEx.IsMatch(TT4s1.DetailIn(ItemsA, 'DoIt'), '\.DoIt'),
        'detail=''' + TT4s1.DetailIn(ItemsA, 'DoIt') + '''');
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs1ConstAndTypeDetailGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1ConstAndTypeDetailGuardTest.T1ConstTypeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ConstTypeCheck', ['built the fixture index', 'MaxItems (untyped integer literal)', 'HexMask (hex literal)',
    'Ratio (untyped real literal)', 'AppName (untyped string literal)', 'Enabled (untyped boolean)', 'NoThing (untyped nil)',
    'Scaled (DECLARED type wins)', 'Names (declared array type)', 'SGreeting (resourcestring)', 'Version (class const)',
    'Derived (non-inferable expression) carries its value', 'Derived does not invent a type', 'located the member probe',
    'the member completion answered', 'a class const reaches the popup with type and value', 'located the T-prefix probe',
    'the T-prefix completion answered', 'located the I-prefix probe', 'the I-prefix completion answered', 'TThing (class with an ancestor)',
    'TState (enum members)', 'IFoo (interface parent)', 'CONTROL: TBase was offered at all', 'CONTROL: TBase invents no ancestor',
    'CONTROL: TRec was offered at all', 'CONTROL: TRec invents no ancestor', 'HOVER: TState (enum members)', 'HOVER: TThing (class ancestor)',
    'HOVER: IFoo (interface parent)', 'CONTROL: HOVER invents no ancestor for a bare class',
    'CONTROL: a parameterless procedure still reports no qualified name']);
  TDUnitX.RegisterTestFixture(TDLT4fs1ConstAndTypeDetailGuardTest);

end.
