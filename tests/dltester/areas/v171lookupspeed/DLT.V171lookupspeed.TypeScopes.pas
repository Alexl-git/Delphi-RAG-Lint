unit DLT.V171lookupspeed.TypeScopes;

/// <summary>A type name binds by the scope and the uses list of ITS unit: one name, several units, several answers.
/// Guards the parent-indexed lookup and the row memo of the calls stage (1.71), which must never carry an answer
/// from one scope or file to another.</summary>
/// <remarks>The speed change alters no answer, so every check is green on the engine before it as well; the checks go
/// red on an engine whose lookup ignores the parent scope. Category v171lookupspeed.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Type mentions of one name in units that see different declarations of it.</summary>
  [TestFixture]
  [Category('v171lookupspeed')]
  TDLV171TypeScopesTest = class
  strict private
    FDir : string;
    FJson: string;
    FErr : string;
    procedure WriteUnit(const pName: string; const pLines: array of string);
    function LineOf(const pUnit, pMarker: string): Integer;
    function BoundTo(const pUnit, pMarker, pType: string): string;
  public
    /// <summary>Writes the fixture units, indexes them and reads every type mention with its binding.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Two users of two units that both declare TShared each bind to the unit they use.</summary>
    [Test] procedure UsedUnitDecides;
    /// <summary>A unit that uses none of them binds to nothing, whether the name is declared often or once.</summary>
    [Test] procedure UnseenTypeStaysUnbound;
    /// <summary>A unit's own TShared wins over the used unit's.</summary>
    [Test] procedure OwnUnitShadowsUsedUnit;
    /// <summary>A nested TShared answers inside its class and in a descendant of another unit, not outside.</summary>
    [Test] procedure NestedTypeIsSeenFromItsClassAndDescendantsOnly;
    /// <summary>With a forward and its completion the completing declaration is the answer.</summary>
    [Test] procedure ForwardYieldsToItsCompletion;
    /// <summary>Every type of a unit with many types binds to itself, before and after the memo reads the whole file.</summary>
    [Test] procedure ManyTypesOfOneUnitEachBindToThemselves;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.WorkDir,
  DLT.Engine;

const
  MANY_TYPES = 40; // past the single-row reads the pass memo does per file

  BINDINGS_SQL = 'SELECT f.path, r.start_line, r.name_text, COALESCE(s.qualified_name, ''-'') || ''@'' || COALESCE(s.start_line, 0) ' +
                 'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
                 'WHERE r.kind = ''type_use'' ORDER BY r.id';

procedure TDLV171TypeScopesTest.WriteUnit(const pName: string; const pLines: array of string);
begin
  TFile.WriteAllText(TPath.Combine(FDir, 'src\' + pName + '.pas'),
    'unit ' + pName + ';' + sLineBreak + string.Join(sLineBreak, pLines) + sLineBreak + 'implementation' + sLineBreak + 'end.' + sLineBreak,
    TEncoding.ASCII);
end;

procedure TDLV171TypeScopesTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v171lookup');
  TDirectory.CreateDirectory(TPath.Combine(FDir, 'src'));
  WriteUnit('uKindA', ['interface', 'type', '  TShared = class end; { DECL }']);
  WriteUnit('uKindB', ['interface', 'type', '  TOther = class end;', '  TShared = class end; { DECL }']);
  WriteUnit('uUseA', ['interface', 'uses uKindA;', 'var', '  V: TShared; { MENTION }']);
  WriteUnit('uUseB', ['interface', 'uses uKindB;', 'var', '  V: TShared; { MENTION }']);
  WriteUnit('uUseNone', ['interface', 'var', '  V: TShared; { MENTION }', '  W: TOther; { SOLE }']);
  WriteUnit('uOwn', ['interface', 'uses uKindA;', 'type', '  TShared = class end; { DECL }', 'var', '  V: TShared; { MENTION }']);
  WriteUnit('uNested', ['interface', 'uses uKindA;', 'type', '  TOuter = class', '  public type',
    '    TShared = record X: Integer; end; { DECL }', '  public', '    FIn: TShared; { INSIDE }', '  end;',
    'var', '  V: TShared; { OUTSIDE }']);
  WriteUnit('uChild', ['interface', 'uses uKindB, uNested;', 'type', '  TChild = class(TOuter)', '  public',
    '    FIn: TShared; { INSIDE }', '  end;']);
  WriteUnit('uForward', ['interface', 'type', '  TLate = class;', '  TUser = class', '    F: TLate; { MENTION }', '  end;',
    '  TLate = class { DECL }', '    X: Integer;', '  end;']);
  var LDecls   : TArray<string>:= ['interface', 'type'];
  var LMentions: TArray<string>:= ['interface', 'uses uMany;', 'var'];
  for var I: Integer:= 1 to MANY_TYPES do
  begin
    LDecls   := LDecls + [Format('  TMany%d = class end; { D%d# }', [I, I])];
    LMentions:= LMentions + [Format('  V%d: TMany%d; { M%d# }', [I, I, I])];
  end;
  WriteUnit('uMany', LDecls);
  WriteUnit('uUseMany', LMentions);
  var LDb: string:= TPath.Combine(FDir, 'ts.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FDir, 'src'), '--db', LDb], FDir);
  FErr:= R.StdErr;
  R:= TDLEngine.Run(['sql', '--db', LDb, '--query', BINDINGS_SQL, '--json'], FDir);
  FErr := FErr + R.StdErr;
  FJson:= R.StdOut;
end;

procedure TDLV171TypeScopesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV171TypeScopesTest.LineOf(const pUnit, pMarker: string): Integer;
begin
  Result:= 0;
  var LText: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, 'src\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(LText) do
    if LText[I].Contains('{ ' + pMarker + ' }') then Result:= I + 1;
  Assert.IsTrue(Result > 0, 'marker ' + pMarker + ' is not in ' + pUnit);
end;

{ The binding of the mention of pType at the marker: 'unit.type@line', '-@0' unbound, '' when there is no such ref. }
function TDLV171TypeScopesTest.BoundTo(const pUnit, pMarker, pType: string): string;
begin
  Result:= '';
  var LLine: Integer:= LineOf(pUnit, pMarker);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(FJson);
  try
    Assert.IsTrue(LRoot is TJSONObject, 'sql gave no JSON object; stderr: ' + FErr);
    for var LRow: TJSONValue in LRoot.GetValue<TJSONArray>('rows') do
    begin
      var LCells: TJSONArray:= LRow as TJSONArray;
      if LCells[0].Value.EndsWith('\' + pUnit + '.pas', True) and (LCells[1].Value = LLine.ToString) and (LCells[2].Value = pType) then
        Result:= LCells[3].Value;
    end;
  finally
    LRoot.Free;
  end;
end;

procedure TDLV171TypeScopesTest.UsedUnitDecides;
begin
  Assert.AreEqual(Format('uKindA.TShared@%d', [LineOf('uKindA', 'DECL')]), BoundTo('uUseA', 'MENTION', 'TShared'));
  Assert.AreEqual(Format('uKindB.TShared@%d', [LineOf('uKindB', 'DECL')]), BoundTo('uUseB', 'MENTION', 'TShared'));
end;

procedure TDLV171TypeScopesTest.UnseenTypeStaysUnbound;
begin
  Assert.AreEqual('-@0', BoundTo('uUseNone', 'MENTION', 'TShared'), 'declared in four units');
  Assert.AreEqual('-@0', BoundTo('uUseNone', 'SOLE', 'TOther'), 'declared once, in a unit this one does not use');
end;

procedure TDLV171TypeScopesTest.OwnUnitShadowsUsedUnit;
begin
  Assert.AreEqual(Format('uOwn.TShared@%d', [LineOf('uOwn', 'DECL')]), BoundTo('uOwn', 'MENTION', 'TShared'));
end;

procedure TDLV171TypeScopesTest.NestedTypeIsSeenFromItsClassAndDescendantsOnly;
begin
  var LNested: string:= Format('uNested.TOuter.TShared@%d', [LineOf('uNested', 'DECL')]);
  Assert.AreEqual(LNested, BoundTo('uNested', 'INSIDE', 'TShared'), 'in its own class');
  Assert.AreEqual(LNested, BoundTo('uChild', 'INSIDE', 'TShared'), 'in a descendant, before the used unit');
  Assert.AreEqual(Format('uKindA.TShared@%d', [LineOf('uKindA', 'DECL')]), BoundTo('uNested', 'OUTSIDE', 'TShared'), 'outside the class');
end;

procedure TDLV171TypeScopesTest.ForwardYieldsToItsCompletion;
begin
  Assert.AreEqual(Format('uForward.TLate@%d', [LineOf('uForward', 'DECL')]), BoundTo('uForward', 'MENTION', 'TLate'));
end;

procedure TDLV171TypeScopesTest.ManyTypesOfOneUnitEachBindToThemselves;
begin
  for var I: Integer:= 1 to MANY_TYPES do
    Assert.AreEqual(Format('uMany.TMany%d@%d', [I, LineOf('uMany', Format('D%d#', [I]))]),
      BoundTo('uUseMany', Format('M%d#', [I]), Format('TMany%d', [I])));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171TypeScopesTest);

end.
