unit DLT.V210f19.ExtractSuperclass;

{ 2.1 F19: the pure part of the Extract Superclass IDE command -- dialog fields, member query, member parser. }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210f19')]
  TDLV210F19ExtractSuperclassTest = class
  public
    [Test] procedure FieldsAreClassNameAndMembersInCommandLineOrder;
    [Test] procedure MembersChecklistIsRequiredAndNothingPreTicked;
    [Test] procedure PreviewLineCarriesTheTickedMembers;
    [Test] procedure DefaultBaseNameAppendsBase;
    [Test] procedure MembersSqlUsesTheBareNameAndRefusesNonIdentifiers;
    [Test] procedure ParserReadsPositionalRowsOnceEach;
    [Test] procedure ParserRejectsNonJson;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.ExtractSuperclassSpec;

procedure TDLV210F19ExtractSuperclassTest.FieldsAreClassNameAndMembersInCommandLineOrder;
begin
  var F:= ExtractSuperclassFields('U.TFoo', 'TFooBase', ['A', 'B']);
  Assert.AreEqual<Integer>(3, Length(F));
  Assert.AreEqual('--class', F[0].Flag);
  Assert.AreEqual('U.TFoo', F[0].Value);
  Assert.AreEqual('--name', F[1].Flag);
  Assert.AreEqual('TFooBase', F[1].Value);
  Assert.AreEqual('--members', F[2].Flag);
  Assert.IsTrue(F[2].Kind = rfkChecklist);
  Assert.AreEqual<Integer>(2, Length(F[2].Items));
end;

procedure TDLV210F19ExtractSuperclassTest.MembersChecklistIsRequiredAndNothingPreTicked;
begin
  var F:= ExtractSuperclassFields('TFoo', 'TFooBase', ['A']);
  Assert.IsTrue(F[0].Required and F[1].Required and F[2].Required);
  Assert.AreEqual('', F[2].Value);
end;

procedure TDLV210F19ExtractSuperclassTest.PreviewLineCarriesTheTickedMembers;
begin
  var F:= ExtractSuperclassFields('U.TFoo', 'TFooBase', ['A', 'B']);
  var Args:= RefactorArgs(F, ['U.TFoo', 'TFooBase', 'A,B']);
  Assert.AreEqual('--class U.TFoo --name TFooBase --members A,B', string.Join(' ', Args));
  Assert.AreEqual('--class U.TFoo --name TFooBase', string.Join(' ', RefactorArgs(F, ['U.TFoo', 'TFooBase', ''])),
    'unticked: no --members');
end;

procedure TDLV210F19ExtractSuperclassTest.DefaultBaseNameAppendsBase;
begin
  Assert.AreEqual('TFooBase', DefaultBaseName('Unit1.TFoo'));
  Assert.AreEqual('TFooBase', DefaultBaseName('TFoo'));
  Assert.AreEqual('', DefaultBaseName(''));
end;

procedure TDLV210F19ExtractSuperclassTest.MembersSqlUsesTheBareNameAndRefusesNonIdentifiers;
begin
  var Sql:= ClassMembersSql('Unit1.TFoo');
  Assert.IsTrue(Sql.Contains('c.name = ''TFoo'''), Sql);
  Assert.IsFalse(Sql.Contains('"'), 'no double quote: it travels in a quoted argument');
  Assert.AreEqual('', ClassMembersSql('x''; DROP TABLE symbols; --'));
  Assert.AreEqual('', ClassMembersSql(''));
end;

procedure TDLV210F19ExtractSuperclassTest.ParserReadsPositionalRowsOnceEach;
var
  M: TArray<string>;
begin
  Assert.IsTrue(ParseClassMembers('{"rows":[["FA"],["Run"],["Run"],[""],["Name"]]}', M));
  Assert.AreEqual('FA,Run,Name', string.Join(',', M));
end;

procedure TDLV210F19ExtractSuperclassTest.ParserRejectsNonJson;
var
  M: TArray<string>;
begin
  Assert.IsFalse(ParseClassMembers('boom', M));
  Assert.AreEqual<Integer>(0, Length(M));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210F19ExtractSuperclassTest);

end.
