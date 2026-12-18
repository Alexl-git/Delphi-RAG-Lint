unit DLT.T3s4.RenameElementType;

/// <summary>Twin of run_rename_element_type.ps1 (42 of its 42 checks). E-RENAME-ELEMENT-TYPE (wave 146): `A[i].X` is decided by the static type of the element (aliases of TList&lt;T&gt;, object lists, dictionaries, properties, fields, lists of arrays, a subscript on a call); what stays unbound gets a ref_element_types row; a generic parameter T never binds to a record spelled T.</summary>
/// <remarks>Full parity (1.70 TESTCONVBI): the fixture is built with msbuild (rsvars.bat, Win64 Debug; the runner SKIPs without RAD Studio), the four sound cases c1 c2 c3 p3 are applied THROUGH the compile gate and their rebuilt exe must print what the untouched build prints. Bindings, facts and refusals read the index of the untouched fixture copy. Spawned hermetic engine. Category t3s4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_element_type.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s4')]
  TDLT3s4RenameElementTypeTest = class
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
    procedure T1RenameElementTypeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s4.Common;

const
  TOK_KIND = 'ElemTypes.TTok.Kind';
  THING_KIND = 'ElemTypes.TThing.Kind';
  PING = 'ElemTypes.TThing.Ping';
  BINDINGS: array[0..11] of TBindRow = (
    (Name: 'alias param'; Literal: 'pTokens[i].Kind'; RefName: 'Kind'; Expected: TOK_KIND; FileName: 'ElemUse.pas'),
    (Name: 'unit var alias'; Literal: '''unit alias '', GToks[0]'; RefName: 'Kind'; Expected: TOK_KIND; FileName: 'ElemUse.pas'),
    (Name: 'unit var list'; Literal: '''unit direct '', GDirect'; RefName: 'Kind'; Expected: TOK_KIND; FileName: 'ElemUse.pas'),
    (Name: 'inline list'; Literal: '''other '', Others[0]'; RefName: 'Kind'; Expected: 'ElemTypes.TOtherRec.Kind'; FileName: 'ElemUse.pas'),
    (Name: 'object list'; Literal: 'Things[0].Kind:= 4'; RefName: 'Kind'; Expected: THING_KIND; FileName: 'ElemUse.pas'),
    (Name: 'method no parens'; Literal: 'Things[0].Ping;'; RefName: 'Ping'; Expected: PING; FileName: 'ElemUse.pas'),
    (Name: 'method parens'; Literal: 'Things[0].Ping();'; RefName: 'Ping'; Expected: PING; FileName: 'ElemUse.pas'),
    (Name: 'dictionary value'; Literal: 'Dict[''a''].Kind'; RefName: 'Kind'; Expected: THING_KIND; FileName: 'ElemUse.pas'),
    (Name: 'property'; Literal: 'Holder.Toks[0].Kind'; RefName: 'Kind'; Expected: TOK_KIND; FileName: 'ElemUse.pas'),
    (Name: 'field'; Literal: 'Holder.FToks[0].Kind'; RefName: 'Kind'; Expected: TOK_KIND; FileName: 'ElemUse.pas'),
    (Name: 'list then member'; Literal: 'Holders[0].Toks[0].Kind'; RefName: 'Kind'; Expected: TOK_KIND; FileName: 'ElemUse.pas'),
    (Name: 'list of arrays'; Literal: 'GNested[0][0].Kind'; RefName: 'Kind'; Expected: TOK_KIND; FileName: 'ElemUse.pas'));

procedure TDLT3s4RenameElementTypeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s4elementtype');
  try
    var Run: TRnRun:= Default(TRnRun);
    Run.Fx:= Fx;
    Run.Rec:= FRec;
    Run.FixtureRel:= 'tests\fixtures\refactor\rename_element';
    Run.Project:= 'ElemRen.dproj';
    Run.Lib:= TT3s4.MakeLib(Fx);
    var Base: TRnLab:= TT3s4.RunLab(Run);
    var Detail: string;
    FRec.Add('fixture compiles untouched', TT3s4.BuildLab(Base.Root, 'ElemRen.dproj', Detail), Detail);
    var Expected: string:= TT3s4.StdoutOf(Base.Root, 'ElemRen.exe');
    FRec.Add('fixture prints', Expected.Contains('nested 6'), Expected);
    var UseF: string:= Base.Root + '\ElemUse.pas';
    var TypesF: string:= Base.Root + '\ElemTypes.pas';
    TT3s4.BindChecks(Run, Base, BINDINGS);
    var Got: string:= TT3s4.BoundAt(Fx, Base.Db, TypesF, 'FL[0].Tally', 'Tally');
    FRec.Add('p2 TList<T> in TBox<T>: not the record spelled T', Got = '', 'got ''' + Got + '''');
    Got:= TT3s4.BoundAt(Fx, Base.Db, UseF, '''string '', Names[0]', 'Length');
    FRec.Add('string element: no project member binds', Got = '', 'got ''' + Got + '''');

    var Q: string:= 'SELECT e.type_qname AS q, e.type_symbol_id AS id FROM ref_element_types e JOIN refs r ON r.id = e.ref_id WHERE r.start_line = ' +
      IntToStr(TT3s4.LineHolding(UseF, '''string '', Names[0]')) + ' AND r.name_text = ''Length''';
    var Rows: TTwinRows:= TT3s4.Rows(Fx, Base.Db, Q);
    FRec.Add('library element: a row with the text and no symbol', (Rows.Count = 1) and (Rows.Cell(0, 'q') = 'string') and (Rows.Cell(0, 'id') = ''), 'rows=' + IntToStr(Rows.Count));
    Q:= 'SELECT s.qualified_name AS q FROM ref_element_types e JOIN refs r ON r.id = e.ref_id JOIN symbols s ON s.id = e.type_symbol_id WHERE r.start_line = ' +
      IntToStr(TT3s4.LineHolding(UseF, 'pTokens[i].Kind')) + ' AND r.name_text = ''Kind''';
    Rows:= TT3s4.Rows(Fx, Base.Db, Q);
    FRec.Add('project element: a row with the symbol', (Rows.Count = 1) and (Rows.Cell(0, 'q') = 'ElemTypes.TTok'), 'rows=' + IntToStr(Rows.Count));
    Q:= 'SELECT e.type_qname AS q FROM ref_element_types e JOIN refs r ON r.id = e.ref_id WHERE r.start_line = ' +
      IntToStr(TT3s4.LineHolding(TypesF, 'FL[0].Tally')) + ' AND r.name_text = ''Tally''';
    Rows:= TT3s4.Rows(Fx, Base.Db, Q);
    FRec.Add('p2 no row for a generic parameter', Rows.Count = 0, 'rows=' + IntToStr(Rows.Count));

    var L: TRnLab:= TT3s4.SoundBuilt(Run, 'c1 TTok.Kind', 'ElemTypes.TTok.Kind', 'KindX', 9, 'ElemRen.exe', Expected);
    var U: string:= TT3s4.Txt(L.Root + '\ElemUse.pas');
    FRec.Add('c1 the element reads are rewritten', U.Contains('pTokens[i].KindX') and U.Contains('GNested[0][0].KindX') and U.Contains('Holders[0].Toks[0].KindX') and U.Contains('GDirect[0].KindX'), U);
    FRec.Add('p1 c1 another TThing / TOtherRec / shadow Kind stays', U.Contains('Things[0].Kind:= 4') and U.Contains('Others[0].Kind') and U.Contains('Dict[''a''].Kind') and
      TT3s4.Txt(L.Root + '\ElemShadow.pas').Contains('Shadow.Kind:= '), U);
    L:= TT3s4.SoundBuilt(Run, 'c2 ElemShadow.TTok.Kind', 'ElemShadow.TTok.Kind', 'ShadowKind', 3, 'ElemRen.exe', Expected);
    U:= TT3s4.Txt(L.Root + '\ElemUse.pas');
    FRec.Add('p1 c2 only the shadow record moved', TT3s4.Txt(L.Root + '\ElemShadow.pas').Contains('Shadow.ShadowKind:= ') and U.Contains('pTokens[i].Kind') and U.Contains('GDirect[0].Kind'), U);
    L:= TT3s4.SoundBuilt(Run, 'c3 TThing.Length', 'ElemTypes.TThing.Length', 'Span', 2, 'ElemRen.exe', Expected);
    U:= TT3s4.Txt(L.Root + '\ElemUse.pas');
    FRec.Add('c3 the string element Length is decided, not touched', U.Contains('Names[0].Length') and U.Contains('Things[0].Span'), U);
    TT3s4.Refused(Run, 'p2 record T.Tally', 'ElemGeneric.T.Tally', 'Tally2', 'receiver-untyped', Run.Lib, False);
    TT3s4.Refused(Run, 'p2 TThing.Tally', 'ElemTypes.TThing.Tally', 'Tally2', 'receiver-untyped', Run.Lib, False);
    L:= TT3s4.SoundBuilt(Run, 'p3 a subscript on a call: TTok.Hard', 'ElemTypes.TTok.Hard', 'Hard2', 3, 'ElemRen.exe', Expected);
    FRec.Add('p3 the call-subscript read is rewritten', TT3s4.Txt(L.Root + '\ElemUse.pas').Contains('GetList()[0].Hard2'), TT3s4.Txt(L.Root + '\ElemUse.pas'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s4RenameElementTypeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s4RenameElementTypeTest.T1RenameElementTypeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameElementTypeCheck', TT3s4.BindIds(BINDINGS) + ['fixture compiles untouched', 'fixture prints', 'p2 TList<T> in TBox<T>: not the record spelled T', 'string element: no project member binds',
    'library element: a row with the text and no symbol', 'project element: a row with the symbol', 'p2 no row for a generic parameter',
    'c1 TTok.Kind plan: every occurrence decided', 'c1 TTok.Kind plan: at least 9 edits', 'c1 TTok.Kind apply: through the gate, exit 0', 'c1 TTok.Kind stdout identical to the untouched build', 'c1 the element reads are rewritten', 'p1 c1 another TThing / TOtherRec / shadow Kind stays',
    'c2 ElemShadow.TTok.Kind plan: every occurrence decided', 'c2 ElemShadow.TTok.Kind plan: at least 3 edits', 'c2 ElemShadow.TTok.Kind apply: through the gate, exit 0', 'c2 ElemShadow.TTok.Kind stdout identical to the untouched build', 'p1 c2 only the shadow record moved',
    'c3 TThing.Length plan: every occurrence decided', 'c3 TThing.Length plan: at least 2 edits', 'c3 TThing.Length apply: through the gate, exit 0', 'c3 TThing.Length stdout identical to the untouched build', 'c3 the string element Length is decided, not touched',
    'p2 record T.Tally plan names [receiver-untyped]', 'p2 TThing.Tally plan names [receiver-untyped]',
    'p3 a subscript on a call: TTok.Hard plan: every occurrence decided', 'p3 a subscript on a call: TTok.Hard plan: at least 3 edits', 'p3 a subscript on a call: TTok.Hard apply: through the gate, exit 0', 'p3 a subscript on a call: TTok.Hard stdout identical to the untouched build', 'p3 the call-subscript read is rewritten']);
  TDUnitX.RegisterTestFixture(TDLT3s4RenameElementTypeTest);

end.
