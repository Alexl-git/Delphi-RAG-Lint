unit DLT.V280xproj28.Callers;

/// <summary>`query find-callers --group`: one answer over the indexes of several projects.</summary>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.V280xproj28.Fixture;

type
  /// <summary>The answers of the engine.</summary>
  [TestFixture]
  [Category('v280xproj28')]
  TDLTV280Xproj28CallersTest = class
  strict private
    FFx: TGroupFx;
    FAnswer: TJSONValue;
    FExit: Integer;
    FOutput: string;
    function Ask(const pMore: array of string): TJSONValue;
    function AskText(const pMore: array of string): string;
  public
    /// <summary>Builds the programs and their indexes.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes them.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Frees the last answer.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A routine of a shared unit is one symbol; its callers of both programs stand in one list, each with its index.</summary>
    [Test] procedure Shared_OneListWithIndexes;
    /// <summary>A caller in the shared unit itself is in both indexes and counts once, with the places it has in one of them.</summary>
    [Test] procedure Shared_CallerOfBothCountsOnce;
    /// <summary>The routine of the same name in the third program is another symbol: not counted.</summary>
    [Test] procedure Shared_OtherSymbolOfTheNameStaysOut;
    /// <summary>Overloads are told apart in every index.</summary>
    [Test] procedure Shared_OverloadsAreTwoSymbols;
    /// <summary>A shared variable: who writes it.</summary>
    [Test] procedure Shared_VariableIsWritten;
    /// <summary>One full name in two source files is two symbols, each with its own callers.</summary>
    [Test] procedure SameName_TwoFilesAreTwoSymbols;
    /// <summary>A bare name means the projects' symbols of the name, never a library's as well.</summary>
    [Test] procedure BareName_IsEverySymbolOfTheProjects;
    /// <summary>A library routine: where it is declared, and every project's callers; the library's own call is no answer.</summary>
    [Test] procedure Library_DeclarationAndCallersOfAll;
    /// <summary>Library overloads are one symbol here, and the answer says how many there are.</summary>
    [Test] procedure Library_OverloadsAreSaid;
    /// <summary>An index built without the library does not know who calls it: that is said with the places that use the name, and
    /// the repair makes them callers. A question about a project's symbol is complete there.</summary>
    [Test] procedure Library_IndexWithoutItIsSaid;
    /// <summary>From the place of a call: the declaration in the library, and all callers.</summary>
    [Test] procedure Place_CallLeadsToTheLibrary;
    /// <summary>From the declaration in the library's source: the callers in the projects.</summary>
    [Test] procedure Place_LibrarySourceLeadsToTheCallers;
    /// <summary>A place no index holds is said, exit 1.</summary>
    [Test] procedure Place_UnknownFileIsSaid;
    /// <summary>A project never indexed and a name that is no section are rows of their own, with a repair, and make the answer
    /// incomplete.</summary>
    [Test] procedure Gaps_AreSaid;
    /// <summary>The text says INCOMPLETE, and does not when nothing is missing.</summary>
    [Test] procedure Gaps_TextSaysIncomplete;
    /// <summary>A source changed after the index was built makes that index stale and the answer incomplete.</summary>
    [Test] procedure Stale_IsSaid;
    /// <summary>A .groupproj is a group; `all` is every project of the manifest.</summary>
    [Test] procedure Group_FileAndAll;
    /// <summary>A group nobody wrote: exit 2 and the names of the known ones.</summary>
    [Test] procedure Group_UnknownNamesTheOthers;
    /// <summary>--db beside --group is refused: exit 2.</summary>
    [Test] procedure Group_RefusesDb;
    /// <summary>Without --group the answer has its old form.</summary>
    [Test] procedure WithoutGroup_AnswerIsAsBefore;
    /// <summary>The indexes are not written.</summary>
    [Test] procedure Indexes_AreNotWritten;
    /// <summary>--calls-only leaves out what is no call; a call stays.</summary>
    [Test] procedure CallsOnly_KeepsCalls;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  DLT.T4fs1.Common;

{ 'name how sites in A+B;...' of one symbol }
function RowsOf(const pAnswer: TJSONValue; pTarget: Integer = 0): string;
begin
  Result:= '';
  var Rows:= pAnswer.FindValue(Format('targets[%d].callers.rows', [pTarget]));
  if Rows = nil then
    Exit('<no list>');
  for var Row in TJSONArray(Rows) do
  begin
    var Names:= '';
    for var Name in TJSONArray(Row.FindValue('indexes')) do
      Names:= Names + (if Names = '' then '' else '+') + Name.Value;
    Result:= Result + Format('%s %s %s in %s;', [Row.GetValue<string>('name'), Row.GetValue<string>('how'), Row.GetValue<string>('sites'), Names]);
  end;
end;

function TargetCount(const pAnswer: TJSONValue): Integer;
begin
  Result:= TJSONArray(pAnswer.FindValue('targets')).Count;
end;

function IndexRow(const pAnswer: TJSONValue; const pName: string): TJSONValue;
begin
  for var Row in TJSONArray(pAnswer.FindValue('indexes')) do
    if Row.GetValue<string>('name') = pName then
      Exit(Row);
  Assert.Fail('no index row ' + pName);
  Result:= nil;
end;

function TDLTV280Xproj28CallersTest.AskText(const pMore: array of string): string;
begin
  var Args: TArray<string>:= ['query', 'find-callers', '--config', FFx.Config];
  for var Arg in pMore do
    Args:= Args + [Arg];
  var Answer:= FFx.Run(Args);
  FExit:= Answer.Code;
  FOutput:= Answer.Out;
  Result:= FOutput;
end;

function TDLTV280Xproj28CallersTest.Ask(const pMore: array of string): TJSONValue;
begin
  FreeAndNil(FAnswer);
  var Args: TArray<string>:= nil;
  for var Arg in pMore do
    Args:= Args + [Arg];
  FFx.OutOnly:= True;
  var Raw:= AskText(Args + ['--json']);
  FFx.OutOnly:= False;
  FAnswer:= TJSONObject.ParseJSONValue(Raw.Substring(Raw.IndexOf('{')));
  Assert.IsNotNull(FAnswer, 'no JSON: ' + Raw);
  Assert.IsNotNull(FAnswer.FindValue('targets'), Raw);
  Result:= FAnswer;
end;

procedure TDLTV280Xproj28CallersTest.SetupFixture;
begin
  FFx:= TGroupFx.Create;
end;

procedure TDLTV280Xproj28CallersTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLTV280Xproj28CallersTest.TearDown;
begin
  FreeAndNil(FAnswer);
end;

procedure TDLTV280Xproj28CallersTest.Shared_OneListWithIndexes;
begin
  var A:= Ask(['--qname', 'uShared.Ping', '--group', 'app']);
  Assert.AreEqual(0, FExit);
  Assert.AreEqual(1, TargetCount(A));
  Assert.EndsWith('shared\uShared.pas', A.GetValue<string>('targets[0].file'));
  Assert.AreEqual('["Client","Server"]', A.FindValue('targets[0].declaredIn').ToJSON);
  Assert.AreEqual('uMain.Run call 1 in Client;uMain.Serve call 1 in Server;uShared.Twice call 2 in Client+Server;', RowsOf(A));
  Assert.IsTrue(A.GetValue<Boolean>('complete'));
end;

procedure TDLTV280Xproj28CallersTest.Shared_CallerOfBothCountsOnce;
begin
  var A:= Ask(['--qname', 'uShared.Ping', '--group', 'two']);
  Assert.AreEqual(3, A.GetValue<Integer>('targets[0].callers.total'));
  Assert.AreEqual(2, IndexRow(A, 'Client').GetValue<Integer>('callers'));
  Assert.AreEqual(2, IndexRow(A, 'Server').GetValue<Integer>('callers'));
end;

procedure TDLTV280Xproj28CallersTest.Shared_OtherSymbolOfTheNameStaysOut;
begin
  var A:= Ask(['--qname', 'uShared.Ping', '--group', 'app']);
  Assert.AreEqual(0, IndexRow(A, 'Tool').GetValue<Integer>('callers'));
  Assert.IsFalse(IndexRow(A, 'Tool').GetValue<Boolean>('declares'));
end;

procedure TDLTV280Xproj28CallersTest.Shared_OverloadsAreTwoSymbols;
begin
  var A:= Ask(['--qname', 'uShared.Put', '--group', 'app']);
  Assert.AreEqual(2, TargetCount(A));
  Assert.Contains(A.GetValue<string>('targets[0].signature'), 'Integer');
  Assert.AreEqual('uMain.Run call 1 in Client;', RowsOf(A, 0));
  Assert.AreEqual('uMain.Serve call 1 in Server;', RowsOf(A, 1));
end;

procedure TDLTV280Xproj28CallersTest.Shared_VariableIsWritten;
begin
  Assert.AreEqual('uShared.Put write 1 in Client+Server;', RowsOf(Ask(['--qname', 'uShared.Level', '--group', 'app'])));
end;

procedure TDLTV280Xproj28CallersTest.SameName_TwoFilesAreTwoSymbols;
begin
  var A:= Ask(['--qname', 'uMain.Run', '--group', 'app']);
  Assert.AreEqual(2, TargetCount(A));
  Assert.EndsWith('client\uMain.pas', A.GetValue<string>('targets[0].file'));
  Assert.EndsWith('server\uMain.pas', A.GetValue<string>('targets[1].file'));
  Assert.AreEqual('Client call 1 in Client;', RowsOf(A, 0));
  Assert.AreEqual('uMain.Serve call 1 in Server;', RowsOf(A, 1));
end;

procedure TDLTV280Xproj28CallersTest.BareName_IsEverySymbolOfTheProjects;
begin
  var A:= Ask(['--name', 'ping', '--group', 'app']);
  Assert.AreEqual(2, TargetCount(A));
  Assert.AreEqual('uShared.Ping', A.GetValue<string>('targets[0].name'));
  Assert.AreEqual('uTool.Ping', A.GetValue<string>('targets[1].name'));
  Assert.AreEqual('uTool.Work call 1 in Tool;', RowsOf(A, 1));
end;

procedure TDLTV280Xproj28CallersTest.Library_DeclarationAndCallersOfAll;
begin
  var A:= Ask(['--qname', 'uLib.LibBeep', '--group', 'app']);
  Assert.AreEqual(1, TargetCount(A));
  Assert.EndsWith('lib\uLib.pas', A.GetValue<string>('targets[0].file'));
  Assert.AreEqual('["Library"]', A.FindValue('targets[0].declaredIn').ToJSON);
  Assert.AreEqual('uMain.Run call 1 in Client;uTool.Work call 1 in Tool;', RowsOf(A));
  Assert.IsNull(IndexRow(A, 'Library').FindValue('callers'), 'a library does not say who calls');
end;

procedure TDLTV280Xproj28CallersTest.Library_OverloadsAreSaid;
begin
  var A:= Ask(['--qname', 'uLib.LibText', '--group', 'app']);
  Assert.AreEqual(1, TargetCount(A));
  Assert.AreEqual(2, A.GetValue<Integer>('targets[0].overloads'));
  Assert.AreEqual('uMain.Run call 1 in Client;', RowsOf(A));
end;

procedure TDLTV280Xproj28CallersTest.Library_IndexWithoutItIsSaid;
begin
  Assert.IsTrue(Ask(['--qname', 'uShared.Ping', '--group', 'unbound']).GetValue<Boolean>('complete'));
  var A:= Ask(['--qname', 'uLib.LibBeep', '--group', 'unbound']);
  Assert.AreEqual('uMain.Run call 1 in Client;', RowsOf(A));
  Assert.IsFalse(A.GetValue<Boolean>('complete'));
  Assert.IsFalse(IndexRow(A, 'Client').GetValue<Boolean>('withoutLibrary'));
  Assert.IsTrue(IndexRow(A, 'Bare').GetValue<Boolean>('withoutLibrary'));
  Assert.AreEqual(1, IndexRow(A, 'Bare').GetValue<Integer>('unbound'));
  Assert.AreEqual(Format('drag-lint index --project "%s" --db "%s" --library-db "%s"', [FFx.P('bare\Bare.dpr'), FFx.P('Bare.sqlite'),
    FFx.P('library-Win64-D13.sqlite')]).ToLower, IndexRow(A, 'Bare').GetValue<string>('repair').ToLower);
  FFx.IndexProgram('Bare');
  A:= Ask(['--qname', 'uLib.LibBeep', '--group', 'unbound']);
  Assert.IsTrue(A.GetValue<Boolean>('complete'));
  Assert.AreEqual('Bare.Lonely call 1 in Bare;uMain.Run call 1 in Client;', RowsOf(A));
end;

procedure TDLTV280Xproj28CallersTest.Place_CallLeadsToTheLibrary;
begin
  var Line:= TT4s1.LineOf(FFx.Text('client\uMain.pas'), CLIENT_BEEP);
  var A:= Ask(['--in', FFx.P('client\uMain.pas'), '--line', Line.ToString, '--col', '4', '--group', 'app']);
  Assert.AreEqual('uLib.LibBeep', A.GetValue<string>('targets[0].name'));
  Assert.EndsWith('lib\uLib.pas', A.GetValue<string>('targets[0].file'));
  Assert.AreEqual(3, A.GetValue<Integer>('targets[0].line'));
  Assert.AreEqual('uMain.Run call 1 in Client;uTool.Work call 1 in Tool;', RowsOf(A));
end;

procedure TDLTV280Xproj28CallersTest.Place_LibrarySourceLeadsToTheCallers;
begin
  var A:= Ask(['--in', FFx.P('lib\uLib.pas'), '--line', '3', '--col', '12', '--group', 'app']);
  Assert.AreEqual('uLib.LibBeep', A.GetValue<string>('targets[0].name'));
  Assert.AreEqual('uMain.Run call 1 in Client;uTool.Work call 1 in Tool;', RowsOf(A));
end;

procedure TDLTV280Xproj28CallersTest.Place_UnknownFileIsSaid;
begin
  FFx.Put('other\uOther.pas', 'unit uOther;'#10'interface'#10'implementation'#10'end.'#10);
  var A:= Ask(['--in', FFx.P('other\uOther.pas'), '--line', '1', '--col', '7', '--group', 'app']);
  Assert.AreEqual(1, FExit);
  Assert.Contains(A.GetValue<string>('notice'), 'no index of the group holds this file');
end;

procedure TDLTV280Xproj28CallersTest.Gaps_AreSaid;
begin
  var A:= Ask(['--qname', 'uShared.Ping', '--group', 'gaps']);
  Assert.AreEqual(0, FExit, 'what is known is answered');
  Assert.IsFalse(A.GetValue<Boolean>('complete'));
  Assert.AreEqual('answered', IndexRow(A, 'Client').GetValue<string>('state'));
  Assert.AreEqual('not-indexed', IndexRow(A, 'Late').GetValue<string>('state'));
  Assert.Contains(IndexRow(A, 'Late').GetValue<string>('repair'), 'index --all --only Late');
  Assert.AreEqual('unknown-section', IndexRow(A, 'Ghost').GetValue<string>('state'));
end;

procedure TDLTV280Xproj28CallersTest.Gaps_TextSaysIncomplete;
begin
  Assert.Contains(AskText(['--qname', 'uShared.Ping', '--group', 'gaps']), 'INCOMPLETE');
  Assert.Contains(FOutput, 'Late [project]: NOT INDEXED');
  Assert.DoesNotContain(AskText(['--qname', 'uShared.Ping', '--group', 'app']), 'INCOMPLETE');
  Assert.Contains(FOutput, 'uShared.Twice');
  Assert.Contains(FOutput, 'in Client, Server');
end;

procedure TDLTV280Xproj28CallersTest.Stale_IsSaid;
begin
  var Before:= FFx.Text('tool\uTool.pas');
  try
    FFx.Put('tool\uTool.pas', Before + '// one more line'#10);
    var A:= Ask(['--qname', 'uShared.Ping', '--group', 'app']);
    Assert.IsFalse(A.GetValue<Boolean>('complete'));
    Assert.AreEqual(1, IndexRow(A, 'Tool').GetValue<Integer>('staleFiles'));
    Assert.AreEqual(0, IndexRow(A, 'Client').GetValue<Integer>('staleFiles'));
  finally
    FFx.Put('tool\uTool.pas', Before);
    FFx.IndexProgram('Tool');
  end;
end;

procedure TDLTV280Xproj28CallersTest.Group_FileAndAll;
begin
  Assert.AreEqual('uMain.Run call 1 in Client;uTool.Work call 1 in Tool;', RowsOf(Ask(['--qname', 'uLib.LibBeep', '--group', FFx.P('app.groupproj')])));
  var A:= Ask(['--qname', 'uShared.Ping', '--group', 'all']);
  Assert.AreEqual(3, A.GetValue<Integer>('targets[0].callers.total'));
  Assert.AreEqual('not-indexed', IndexRow(A, 'Late').GetValue<string>('state'));
end;

procedure TDLTV280Xproj28CallersTest.Group_UnknownNamesTheOthers;
begin
  AskText(['--qname', 'uShared.Ping', '--group', 'nobody']);
  Assert.AreEqual(2, FExit);
  Assert.Contains(FOutput, 'app, two, unbound, gaps');
end;

procedure TDLTV280Xproj28CallersTest.Group_RefusesDb;
begin
  AskText(['--qname', 'uShared.Ping', '--group', 'app', '--db', FFx.P('Client.sqlite')]);
  Assert.AreEqual(2, FExit);
end;

procedure TDLTV280Xproj28CallersTest.WithoutGroup_AnswerIsAsBefore;
begin
  var Raw:= FFx.Run(['query', 'find-callers', '--qname', 'uShared.Ping', '--db', FFx.P('Client.sqlite'), '--json']).Out;
  FreeAndNil(FAnswer);
  FAnswer:= TJSONObject.ParseJSONValue(Raw.Substring(Raw.IndexOf('[')));
  Assert.IsTrue(FAnswer is TJSONArray, Raw);
  Assert.AreEqual('uShared.Ping', TJSONArray(FAnswer).Items[0].GetValue<string>('target_qname'));
end;

procedure TDLTV280Xproj28CallersTest.Indexes_AreNotWritten;
begin
  var Before:= '';
  for var Name in ['Client', 'Server', 'Tool', 'library-Win64-D13'] do
    Before:= Before + THashSHA2.GetHashStringFromFile(FFx.P(Name + '.sqlite'));
  Ask(['--qname', 'uShared.Ping', '--group', 'app']);
  var After:= '';
  for var Name in ['Client', 'Server', 'Tool', 'library-Win64-D13'] do
    After:= After + THashSHA2.GetHashStringFromFile(FFx.P(Name + '.sqlite'));
  Assert.AreEqual(Before, After);
end;

procedure TDLTV280Xproj28CallersTest.CallsOnly_KeepsCalls;
begin
  Assert.AreEqual(3, Ask(['--qname', 'uShared.Ping', '--group', 'app', '--calls-only']).GetValue<Integer>('targets[0].callers.total'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280Xproj28CallersTest);

end.