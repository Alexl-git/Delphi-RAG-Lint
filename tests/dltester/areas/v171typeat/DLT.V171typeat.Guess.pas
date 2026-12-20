unit DLT.V171typeat.Guess;

/// <summary>typeat: the index's binding and the language's own names (System intrinsics, Result) are facts; a symbol found
/// by name alone is marked (`by_name_only`, text line `Guess:`), and several candidates give no answer. LSP hover says the
/// same in words.</summary>
/// <remarks>Two indexes: the library units ULibMembers / ULibUnit and the app unit UApp that uses both, indexed without
/// the library, so the refs into it are unbound. Positive controls: a routine the index bound and a member reached through
/// a typed local keep their plain answer. Category v171typeat.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>What typeat answers for names the index binds, names System supplies and names only a search finds.</summary>
  [TestFixture]
  [Category('v171typeat')]
  TDLV171TypeAtGuessTest = class
  strict private
    FFx: TC4Fx;
    FPas: string;
    FAppDb: string;
    FLibDb: string;
    function Ask(const pMarker, pToken, pFormat: string): string;
    function Field(const pMarker, pToken, pField: string): string;
    procedure Locate(const pMarker, pToken: string; out pLine, pCol: Integer);
    function Hover(const pMarker, pToken: string): string;
  public
    /// <summary>Writes and indexes both folders.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: a routine of the own unit is the index's own binding.</summary>
    [Test] procedure BoundNameKeepsItsAnswer;
    /// <summary>Control: a member reached through a typed local is that type's member, even one named like an intrinsic.</summary>
    [Test] procedure MemberOfATypedLocalKeepsItsAnswer;
    /// <summary>A bound name is not marked as a guess.</summary>
    [Test] procedure BoundNameIsNotAGuess;
    /// <summary>A bare System intrinsic answers System.X, never a same-named member of a used unit.</summary>
    /// <param name="pMarker">Line marker in the fixture.</param>
    /// <param name="pToken">The intrinsic.</param>
    [Test]
    [TestCase('Length', 'len,Length')]
    [TestCase('Exit', 'exit,Exit')]
    [TestCase('Copy', 'copy,Copy')]
    [TestCase('MaxInt', 'maxint,MaxInt')]
    procedure IntrinsicIsSystems(const pMarker, pToken: string);
    /// <summary>Result is the routine's own result with its declared type.</summary>
    [Test] procedure ResultIsTheRoutinesOwn;
    /// <summary>A unit-level routine of a used unit wins over a same-named member of a class in an earlier used unit.</summary>
    [Test] procedure UnitLevelRoutineBeatsAMember;
    /// <summary>`TBox&lt;Integer&gt;.Create` is the constructor of TBox, not of the first class that has one.</summary>
    [Test] procedure GenericReceiverKeepsItsType;
    /// <summary>A variable of a generic type is not the same-named plain class.</summary>
    [Test] procedure GenericVariableKeepsItsType;
    /// <summary>`inherited Create` is an ancestor's, not the own class's.</summary>
    [Test] procedure InheritedIsNotTheOwnMember;
    /// <summary>The one symbol of that name is answered, marked in JSON and in text.</summary>
    [Test] procedure SingleNameMatchIsMarked;
    /// <summary>Two unrelated members of that name: no answer, and the note says why.</summary>
    [Test] procedure SeveralNameMatchesAreUnresolved;
    /// <summary>Hover of a name match says that it is one; hover of a bound name does not.</summary>
    [Test] procedure HoverSaysByNameOnly;
    /// <summary>Hover of an intrinsic outside the signature table still names System.</summary>
    [Test] procedure HoverOfCopyIsSystems;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4ds5.Common,
  DLT.T4f.Common;

const
  JSON_FORMAT = 'json';
  TEXT_FORMAT = 'text';
  RESOLVED = 'resolved';
  GUESS = 'by_name_only';
  HOVER_NOTE = 'By name only';

procedure TDLV171TypeAtGuessTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v171typeat');
  TT5.Put(FFx, 'lib\ULibMembers.pas', TT5.Src([
    'unit ULibMembers;', '', 'interface', '', 'type',
    '  TAaaFirst = class', '  public', '    Length: Integer;', '    Copy: Integer;', '    MaxInt: Integer;',
    '    constructor Create;', '    procedure Exit;', '    procedure Build;', '    procedure Crowded;',
    '    procedure LonelyMember;', '    function Result(const P: Integer): Integer;', '  end;', '',
    '  TBbbSecond = class', '  public', '    procedure Crowded;', '  end;', '',
    '  TBox = class', '  public', '    procedure Put;', '  end;', '',
    '  TBox<T> = class', '  public', '    constructor Create;', '    procedure Put(const AItem: T);', '  end;', '',
    '  TBase = class', '  public', '    constructor Create;', '  end;', '',
    'implementation', '', 'end.']));
  TT5.Put(FFx, 'lib\ULibUnit.pas', TT5.Src([
    'unit ULibUnit;', '', 'interface', '', 'function Build: Integer;', '',
    'implementation', '', 'function Build: Integer;', 'begin', '  Result := 1;', 'end;', '', 'end.']));
  { not in UApp's uses; in the app index because the LSP session picks its library index itself }
  TT5.Put(FFx, 'app\UStray.pas', TT5.Src([
    'unit UStray;', '', 'interface', '', 'type',
    '  TStrayOne = class', '  public', '    procedure StrayLonely;', '    procedure StrayCrowded;', '  end;', '',
    '  TStrayTwo = class', '  public', '    procedure StrayCrowded;', '  end;', '',
    'implementation', '', 'end.']));
  TT5.Put(FFx, 'app\UApp.pas', TT5.Src([
    'unit UApp;', '', 'interface', '', 'uses', '  ULibMembers, ULibUnit;', '', 'type',
    '  TDerived = class(TBase)', '  public', '    constructor Create;', '  end;', '',
    'function Run(const S: string): string;', '',
    'implementation', '',
    'function Own: Integer;', 'begin', '  Result := 2;', 'end;', '',
    'constructor TDerived.Create;', 'begin', '  inherited Create; // inh', 'end;', '',
    'function Run(const S: string): string;', 'var', '  N: Integer;', '  First: TAaaFirst;', '  Box: TBox<Integer>;', 'begin',
    '  N := Own; // own',
    '  N := Length(S); // len',
    '  N := First.Length; // member',
    '  N := MaxInt; // maxint',
    '  N := Build; // build',
    '  Box := TBox<Integer>.Create; // generic',
    '  Box.Put; // put',
    '  LonelyMember; // lonely',
    '  Crowded; // crowd',
    '  StrayLonely; // straylonely',
    '  StrayCrowded; // straycrowd',
    '  Result := Copy(S, 1, N); // copy',
    '  Exit; // exit',
    'end;', '', 'end.']));
  FPas:= FFx.P('app\UApp.pas');
  FAppDb:= FFx.P('app.sqlite');
  FLibDb:= FFx.P('lib.sqlite');
  Assert.AreEqual(0, TT5.Code(FFx, ['index', FFx.P('lib'), '--db', FLibDb]), 'index lib');
  Assert.AreEqual(0, TT5.Code(FFx, ['index', FFx.P('app'), '--db', FAppDb]), 'index app');
end;

procedure TDLV171TypeAtGuessTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV171TypeAtGuessTest.Locate(const pMarker, pToken: string; out pLine, pCol: Integer);
begin
  pLine:= 0;
  pCol:= 0;
  var Lines: TArray<string>:= TFile.ReadAllLines(FPas);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].EndsWith('// ' + pMarker) then
    begin
      pLine:= I + 1;
      pCol:= Lines[I].IndexOf(pToken) + 1;
    end;
  Assert.IsTrue((pLine > 0) and (pCol > 0), pMarker + ': no ' + pToken);
end;

function TDLV171TypeAtGuessTest.Ask(const pMarker, pToken, pFormat: string): string;
var
  Line, Col: Integer;
begin
  Locate(pMarker, pToken, Line, Col);
  Result:= TT5.Out(FFx, ['typeat', Format('%s:%d:%d', [FPas, Line, Col]), '--db', FAppDb, '--db', FLibDb, '--format', pFormat]);
end;

function TDLV171TypeAtGuessTest.Field(const pMarker, pToken, pField: string): string;
begin
  var Text: string:= Ask(pMarker, pToken, JSON_FORMAT);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Text);
  try
    Assert.IsTrue(J is TJSONObject, Text);
    var V: TJSONValue:= TJSONObject(J).GetValue(pField);
    Result:= if V = nil then '(absent)' else V.Value;
  finally
    J.Free;
  end;
end;

function TDLV171TypeAtGuessTest.Hover(const pMarker, pToken: string): string;
var
  Line, Col: Integer;
begin
  Locate(pMarker, pToken, Line, Col);
  var Uri: string:= 'file:///' + FPas.Replace('\', '/');
  var R: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, FFx.P('app'), FAppDb,
    [TT4fLspReq.Req('textDocument/hover', TT4fRpc.PosParams(Uri, Line - 1, Col))], []);
  try
    Result:= '';
    var V: TJSONValue:= R.ResultOf(T4F_LSP_ID_FIRST);
    if V is TJSONObject then Result:= V.GetValue<string>('contents.value', '');
  finally
    R.Free;
  end;
end;

procedure TDLV171TypeAtGuessTest.BoundNameKeepsItsAnswer;
begin
  Assert.AreEqual('UApp.Own', Field('own', 'Own', RESOLVED));
end;

procedure TDLV171TypeAtGuessTest.MemberOfATypedLocalKeepsItsAnswer;
begin
  Assert.AreEqual('ULibMembers.TAaaFirst.Length', Field('member', 'Length', RESOLVED));
end;

procedure TDLV171TypeAtGuessTest.BoundNameIsNotAGuess;
begin
  Assert.AreEqual('false', Field('own', 'Own', GUESS));
  Assert.AreEqual('false', Field('member', 'Length', GUESS));
  Assert.DoesNotContain(Ask('own', 'Own', TEXT_FORMAT), 'Guess:');
end;

procedure TDLV171TypeAtGuessTest.IntrinsicIsSystems(const pMarker, pToken: string);
begin
  Assert.AreEqual('System.' + pToken, Field(pMarker, pToken, RESOLVED));
  Assert.AreEqual('false', Field(pMarker, pToken, GUESS));
end;

procedure TDLV171TypeAtGuessTest.ResultIsTheRoutinesOwn;
begin
  Assert.AreEqual('UApp.Run.Result', Field('copy', 'Result', RESOLVED));
  Assert.AreEqual('string', Field('copy', 'Result', 'signature'));
end;

procedure TDLV171TypeAtGuessTest.UnitLevelRoutineBeatsAMember;
begin
  Assert.AreEqual('ULibUnit.Build', Field('build', 'Build', RESOLVED));
end;

procedure TDLV171TypeAtGuessTest.GenericReceiverKeepsItsType;
begin
  Assert.AreEqual('ULibMembers.TBox.Create', Field('generic', 'Create', RESOLVED));
  Assert.AreEqual('false', Field('generic', 'Create', GUESS));
end;

procedure TDLV171TypeAtGuessTest.GenericVariableKeepsItsType;
begin
  { both classes are ULibMembers.TBox in the index; the parameter tells them apart }
  Assert.AreEqual('ULibMembers.TBox.Put', Field('put', 'Put', RESOLVED));
  Assert.Contains(Field('put', 'Put', 'signature'), 'AItem');
end;

procedure TDLV171TypeAtGuessTest.InheritedIsNotTheOwnMember;
begin
  Assert.AreEqual('ULibMembers.TBase.Create', Field('inh', 'Create', RESOLVED));
end;

procedure TDLV171TypeAtGuessTest.SingleNameMatchIsMarked;
begin
  Assert.AreEqual('ULibMembers.TAaaFirst.LonelyMember', Field('lonely', 'LonelyMember', RESOLVED));
  Assert.AreEqual('true', Field('lonely', 'LonelyMember', GUESS));
  Assert.Contains(Ask('lonely', 'LonelyMember', TEXT_FORMAT), 'Guess:');
end;

procedure TDLV171TypeAtGuessTest.SeveralNameMatchesAreUnresolved;
begin
  Assert.AreEqual('', Field('crowd', 'Crowded', RESOLVED));
  Assert.Contains(Field('crowd', 'Crowded', 'note'), 'by name');
end;

procedure TDLV171TypeAtGuessTest.HoverSaysByNameOnly;
begin
  Assert.Contains(Hover('own', 'Own'), 'Own', 'control: the hover answers');
  Assert.DoesNotContain(Hover('own', 'Own'), HOVER_NOTE);
  Assert.Contains(Hover('straylonely', 'StrayLonely'), HOVER_NOTE);
  Assert.Contains(Hover('straycrowd', 'StrayCrowded'), HOVER_NOTE);
end;

procedure TDLV171TypeAtGuessTest.HoverOfCopyIsSystems;
begin
  var Md: string:= Hover('copy', 'Copy');
  Assert.Contains(Md, 'System.Copy');
  Assert.DoesNotContain(Md, 'TAaaFirst');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171TypeAtGuessTest);

end.
